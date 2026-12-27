//! Durable handoff from encoded bytes to an exclusively published export.

use rusqlite::{OptionalExtension, params};
use shadow_domain::{AssetLocation, EntityId};

use crate::{
    Catalog, CatalogError,
    cache_artifact::{digest, non_negative_u64},
    row_codec::read_id,
};

use super::{
    model::{
        AdvanceExportItem, ExportItemId, ExportItemState, ExportPublication,
        ExportPublicationOutcome, NewExportOutputReceipt, RetryableExportOutput,
    },
    row_codec::parse_platform,
    validation::{normalized_json_object, validate_receipt},
    worker_lifecycle::{export_item_in_transaction, transition_export_item_in_transaction},
};

const PUBLICATIONS_SELECT: &str = "
    SELECT i.id, p.attempt_count, i.output_platform, i.output_native_path,
           i.output_display_path, p.output_format, p.byte_len, p.sha256, p.receipt_json
    FROM export_publications p JOIN export_items i ON i.id = p.item_id
    WHERE i.state = 'writing_temp' AND i.attempt_count = p.attempt_count";

impl Catalog {
    /// Records staging evidence while the same attempt owns the destination.
    /// The receipt is created only after publication.
    pub fn record_export_publication(
        &mut self,
        publication: &ExportPublication,
    ) -> Result<(), CatalogError> {
        let transaction = self.connection.transaction()?;
        let item = export_item_in_transaction(&transaction, publication.item_id)?
            .ok_or(CatalogError::ExportItemNotFound(publication.item_id))?;
        if item.state != ExportItemState::WritingTemp
            || item.attempt_count != publication.attempt_count
        {
            return Err(CatalogError::InvalidExport(
                "export publication belongs to a stale write attempt".into(),
            ));
        }
        let receipt = &publication.receipt;
        validate_receipt(receipt, &item.output)?;
        let sha256 = receipt.content_digest.ok_or_else(|| {
            CatalogError::InvalidExport("export publication requires a SHA-256 digest".into())
        })?;
        let byte_len = i64::try_from(receipt.byte_len).map_err(|_| {
            CatalogError::InvalidExport(
                "export output byte length exceeds SQLite integer range".into(),
            )
        })?;
        let receipt_json =
            normalized_json_object(&receipt.receipt_json, "export publication receipt")?;
        transaction.execute(
            "INSERT INTO export_publications(item_id, attempt_count, output_format, byte_len,
                                              sha256, receipt_json)
             VALUES (?1, ?2, ?3, ?4, ?5, ?6)",
            params![
                publication.item_id.as_bytes().as_slice(),
                publication.attempt_count,
                receipt.output_format,
                byte_len,
                sha256.as_slice(),
                receipt_json,
            ],
        )?;
        transaction.commit()?;
        Ok(())
    }

    /// Returns evidence for live writes. File inspection belongs outside the
    /// Catalog actor.
    pub fn pending_export_publications(&self) -> Result<Vec<ExportPublication>, CatalogError> {
        let mut statement = self.connection.prepare(PUBLICATIONS_SELECT)?;
        let rows = statement.query_map([], read_publication)?;
        rows.collect::<Result<_, _>>().map_err(Into::into)
    }

    /// Resolves the recorded attempt with its original evidence. A superseded
    /// or already-resolved attempt has no effect.
    pub fn resolve_export_publication(
        &mut self,
        item_id: ExportItemId,
        attempt_count: u32,
        outcome: ExportPublicationOutcome,
        now_ms: i64,
    ) -> Result<bool, CatalogError> {
        let transaction = self.connection.transaction()?;
        let publication = transaction
            .query_row(
                &format!("{PUBLICATIONS_SELECT} AND i.id = ?1 AND p.attempt_count = ?2"),
                params![item_id.as_bytes().as_slice(), attempt_count],
                read_publication,
            )
            .optional()?;
        let Some(publication) = publication else {
            return Ok(false);
        };
        let (next_state, receipt) = match outcome {
            ExportPublicationOutcome::Published => {
                (ExportItemState::Completed, Some(publication.receipt))
            }
            ExportPublicationOutcome::Conflict => (ExportItemState::PausedConflict, None),
        };
        transition_export_item_in_transaction(
            &transaction,
            &AdvanceExportItem {
                item_id,
                expected_state: ExportItemState::WritingTemp,
                next_state,
                failure: None,
                receipt,
                now_ms,
            },
        )?;
        transaction.commit()?;
        Ok(true)
    }

    /// Lists individual outputs that can be retried, newest first.
    pub fn retryable_export_outputs(&self) -> Result<Vec<RetryableExportOutput>, CatalogError> {
        let mut statement = self.connection.prepare(
            "SELECT id, output_platform, output_native_path, output_display_path,
                    state = 'paused_conflict'
             FROM export_items
             WHERE (state = 'paused_conflict' OR (state = 'failed' AND error_retryable = 1))
                 AND NOT EXISTS (SELECT 1 FROM export_publications WHERE item_id = export_items.id)
             ORDER BY updated_at_ms DESC, id",
        )?;
        let rows = statement.query_map([], |row| {
            Ok(RetryableExportOutput {
                item_id: read_id(row, 0)?,
                output: read_output(row, 1)?,
                destination_conflict: row.get(4)?,
            })
        })?;
        rows.collect::<Result<_, _>>().map_err(Into::into)
    }

    /// Admits only the requested output. The new attempt is claimed in the
    /// same transaction, with its frozen source, Recipe, settings and path.
    pub fn claim_retryable_export_item(
        &mut self,
        item_id: ExportItemId,
        expected_state: ExportItemState,
        now_ms: i64,
    ) -> Result<super::model::ExportItemRecord, CatalogError> {
        let transaction = self.connection.transaction()?;
        let item = export_item_in_transaction(&transaction, item_id)?
            .ok_or(CatalogError::ExportItemNotFound(item_id))?;
        let publication_pending: bool = transaction.query_row(
            "SELECT EXISTS(SELECT 1 FROM export_publications WHERE item_id = ?1)",
            [item_id.as_bytes().as_slice()],
            |row| row.get(0),
        )?;
        if !item.can_retry_output() || publication_pending {
            return Err(CatalogError::InvalidExport(
                "the export output is not eligible for a new attempt".into(),
            ));
        }
        transition_export_item_in_transaction(
            &transaction,
            &AdvanceExportItem {
                item_id,
                expected_state,
                next_state: ExportItemState::Queued,
                failure: None,
                receipt: None,
                now_ms,
            },
        )?;
        let claimed = transition_export_item_in_transaction(
            &transaction,
            &AdvanceExportItem {
                item_id,
                expected_state: ExportItemState::Queued,
                next_state: ExportItemState::Preparing,
                failure: None,
                receipt: None,
                now_ms,
            },
        )?;
        transaction.commit()?;
        Ok(claimed)
    }
}

fn read_publication(row: &rusqlite::Row<'_>) -> rusqlite::Result<ExportPublication> {
    Ok(ExportPublication {
        item_id: read_id(row, 0)?,
        attempt_count: row.get(1)?,
        receipt: NewExportOutputReceipt {
            output: read_output(row, 2)?,
            output_format: row.get(5)?,
            byte_len: non_negative_u64(row.get(6)?, 6)?,
            content_digest: Some(digest(row.get(7)?, 7)?),
            receipt_json: row.get(8)?,
        },
    })
}

fn read_output(row: &rusqlite::Row<'_>, offset: usize) -> rusqlite::Result<AssetLocation> {
    let platform: String = row.get(offset)?;
    Ok(AssetLocation::new(
        parse_platform(&platform, offset)?,
        row.get(offset + 1)?,
        row.get::<_, String>(offset + 2)?,
    ))
}
