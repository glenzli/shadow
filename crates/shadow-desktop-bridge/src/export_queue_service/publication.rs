//! Reconciliation of the catalog's prepared output with the destination file.

use std::{fs, fs::File, io::Read, path::Path};

use anyhow::{Context, Result, bail};
use sha2::{Digest, Sha256};
use shadow_catalog::{
    ExportItemState, ExportPublication, ExportPublicationOutcome, NewExportOutputReceipt,
};
use shadow_core::native_path_from_location;

use crate::{ffi, native_path_ffi::location_to_ffi, wall_clock::current_time_ms};

use super::{ExportQueueService, parse_item_id};

impl ExportQueueService {
    pub(crate) fn record_publication(
        &self,
        item_id: &str,
        attempt_count: u32,
        output_format: &str,
        byte_len: u64,
        sha256: &[u8],
        receipt_json: &str,
    ) -> Result<()> {
        let item_id = parse_item_id(item_id)?;
        let item = self
            .catalog
            .export_item(item_id)?
            .context("export item is absent")?;
        let digest = sha256.try_into().context("invalid export SHA-256 length")?;
        self.catalog.record_export_publication(ExportPublication {
            item_id,
            attempt_count,
            receipt: NewExportOutputReceipt {
                output: item.output,
                output_format: output_format.to_owned(),
                byte_len,
                content_digest: Some(digest),
                receipt_json: receipt_json.to_owned(),
            },
        })?;
        Ok(())
    }

    pub(crate) fn finish_publication(&self, item_id: &str, attempt_count: u32) -> Result<()> {
        if !self.catalog.resolve_export_publication(
            parse_item_id(item_id)?,
            attempt_count,
            ExportPublicationOutcome::Published,
            current_time_ms()?,
        )? {
            bail!("export publication has no current write attempt");
        }
        Ok(())
    }

    pub(super) fn reconcile_publications(&self) -> Result<(u32, u32)> {
        let mut published = 0u32;
        let mut conflicts = 0u32;
        for publication in self.catalog.pending_export_publications()? {
            let receipt = &publication.receipt;
            let outcome = match native_path_from_location(&receipt.output)
                .ok()
                .map(|path| inspect_output(&path, receipt))
            {
                Some(Destination::Missing) => continue,
                Some(Destination::Matches) => ExportPublicationOutcome::Published,
                _ => ExportPublicationOutcome::Conflict,
            };
            if self.catalog.resolve_export_publication(
                publication.item_id,
                publication.attempt_count,
                outcome,
                current_time_ms()?,
            )? {
                match outcome {
                    ExportPublicationOutcome::Published => published = published.saturating_add(1),
                    ExportPublicationOutcome::Conflict => conflicts = conflicts.saturating_add(1),
                }
            }
        }
        Ok((published, conflicts))
    }

    pub(crate) fn retryable_outputs(&self) -> Result<Vec<ffi::FfiRetryableExportOutput>> {
        self.catalog
            .retryable_export_outputs()?
            .into_iter()
            .map(|item| {
                Ok(ffi::FfiRetryableExportOutput {
                    item_id: item.item_id.to_string(),
                    output_path: location_to_ffi(&item.output)?,
                    destination_conflict: item.destination_conflict,
                })
            })
            .collect()
    }

    pub(crate) fn retry_output(
        &self,
        item_id: &str,
        destination_conflict: bool,
    ) -> Result<Option<ffi::FfiDurableExportItem>> {
        let item_id = parse_item_id(item_id)?;
        let item = self
            .catalog
            .export_item(item_id)?
            .context("export item is absent")?;
        let expected_state = if destination_conflict {
            ExportItemState::PausedConflict
        } else {
            ExportItemState::Failed
        };
        if item.state != expected_state || !item.can_retry_output() {
            bail!("export item is no longer eligible for retry");
        }
        let destination = native_path_from_location(&item.output)?;
        match fs::symlink_metadata(&destination) {
            Ok(_) => return Ok(None),
            Err(error) if error.kind() == std::io::ErrorKind::NotFound => {}
            Err(error) => return Err(error).context("check the frozen export destination"),
        }
        let claimed = self.catalog.claim_retryable_export_item(
            item_id,
            expected_state,
            current_time_ms()?,
        )?;
        let item = self
            .claimed_item(claimed)?
            .context("the frozen export source or settings are unavailable")?;
        Ok(Some(item))
    }
}

enum Destination {
    Missing,
    Matches,
    Other,
}

fn inspect_output(path: &Path, receipt: &NewExportOutputReceipt) -> Destination {
    let initial = match fs::symlink_metadata(path) {
        Ok(metadata) => metadata,
        Err(error) if error.kind() == std::io::ErrorKind::NotFound => return Destination::Missing,
        Err(_) => return Destination::Other,
    };
    if !initial.is_file() || initial.len() != receipt.byte_len {
        return Destination::Other;
    }
    if verifies_open_output(path, &initial, receipt).unwrap_or(false) {
        Destination::Matches
    } else {
        Destination::Other
    }
}

fn verifies_open_output(
    path: &Path,
    initial: &fs::Metadata,
    receipt: &NewExportOutputReceipt,
) -> std::io::Result<bool> {
    let mut options = File::options();
    options.read(true);
    #[cfg(unix)]
    {
        use std::os::unix::fs::OpenOptionsExt as _;
        options.custom_flags(libc::O_NOFOLLOW | libc::O_NONBLOCK);
    }
    #[cfg(windows)]
    {
        use std::os::windows::fs::OpenOptionsExt as _;
        use windows_sys::Win32::Storage::FileSystem::FILE_FLAG_OPEN_REPARSE_POINT;
        options.custom_flags(FILE_FLAG_OPEN_REPARSE_POINT);
    }
    let file = options.open(path)?;
    let opened = file.metadata()?;
    if !same_output(initial, &opened)? {
        return Ok(false);
    }
    let mut remaining = file.take(receipt.byte_len.saturating_add(1));
    let mut hash = Sha256::new();
    let length = std::io::copy(&mut remaining, &mut hash)?;
    let digest: [u8; 32] = hash.finalize().into();
    Ok(length == receipt.byte_len
        && Some(digest) == receipt.content_digest
        && same_output(&opened, &fs::symlink_metadata(path)?)?)
}

fn same_output(before: &fs::Metadata, after: &fs::Metadata) -> std::io::Result<bool> {
    #[cfg(unix)]
    {
        use std::os::unix::fs::MetadataExt as _;
        if before.dev() != after.dev() || before.ino() != after.ino() {
            return Ok(false);
        }
    }
    Ok(after.is_file() && before.len() == after.len() && before.modified()? == after.modified()?)
}
