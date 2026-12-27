use std::{path::PathBuf, sync::Arc};

use anyhow::{Context, Result, anyhow, bail};
use shadow_catalog::{ExportItemState, ExportJobId};
use shadow_core::fingerprint_source;
use shadow_domain::RecipeCommitId;

use super::SOURCE_CHANGED;
use crate::{
    DesktopSession, ffi,
    recipe_v1::{
        decode_grade_stack_draft_from_recipe_v1_snapshot, encode_grade_stack_draft_recipe_v1,
    },
    session_photo_source::catalog_native_path,
};

// Keep at most one typical full-resolution raster between output items. Large
// images can still be rendered, then their buffer is released after encoding.
const MAX_RETAINED_RASTER_BYTES: usize = 160 * 1024 * 1024;

#[derive(Debug, PartialEq, Eq)]
struct RasterIdentity {
    job_id: ExportJobId,
    source_path: PathBuf,
    source_identity_digest: [u8; 32],
    recipe_commit_id: RecipeCommitId,
    recipe_snapshot_digest: [u8; 32],
    render_plan_digest: [u8; 32],
    bit_depth: u8,
}

#[derive(Debug)]
struct RetainedRaster {
    identity: RasterIdentity,
    pixels: Arc<ffi::FfiEditedExportRaster>,
}

/// A single export worker drain owns this buffer. Every item must revalidate
/// its claim and registered source, including items that can share the pixels.
#[derive(Debug)]
pub(crate) struct DurableExportRasterRun {
    raster: Option<RetainedRaster>,
}

#[derive(Debug)]
pub(crate) struct OwnedDurableExportRaster(Arc<ffi::FfiEditedExportRaster>);

impl OwnedDurableExportRaster {
    pub(crate) fn pixels(&self) -> &ffi::FfiEditedExportRaster {
        &self.0
    }
}

pub(crate) fn new_durable_export_raster_run() -> Box<DurableExportRasterRun> {
    Box::new(DurableExportRasterRun { raster: None })
}

impl DurableExportRasterRun {
    pub(crate) fn prepare(
        &mut self,
        session: &DesktopSession,
        claimed: &ffi::FfiDurableExportItem,
        bit_depth: u8,
    ) -> Result<Box<OwnedDurableExportRaster>> {
        let queue = &session.export_queue;
        let (item, source) = queue.persisted_item(claimed)?;
        let settings: serde_json::Value = serde_json::from_str(&claimed.settings_json)?;
        if settings["format"] == "dng"
            || settings["bitDepth"].as_u64().unwrap_or(8) != u64::from(bit_depth)
        {
            bail!("raster request disagrees with the frozen output recipe");
        }
        if item.state != ExportItemState::Rendering {
            bail!(
                "durable export item {} is {}, not rendering",
                item.id,
                item.state.as_str()
            );
        }
        let recipe = queue
            .catalog
            .recipe_commit(item.photo_id, item.recipe_commit_id)?
            .ok_or_else(|| {
                anyhow!(
                    "frozen export Recipe commit {} is absent",
                    item.recipe_commit_id
                )
            })?;
        if recipe.snapshot_digest != item.recipe_snapshot_digest {
            bail!("frozen export Recipe digest no longer matches its immutable commit");
        }

        let identity = RasterIdentity {
            job_id: item.job_id,
            source_path: catalog_native_path(&source)?,
            source_identity_digest: item.source_identity_digest,
            recipe_commit_id: item.recipe_commit_id,
            recipe_snapshot_digest: item.recipe_snapshot_digest,
            render_plan_digest: item.render_plan_digest,
            bit_depth,
        };
        if let Some(retained) = self.raster.as_ref().filter(|r| r.identity == identity) {
            if fingerprint_source(&identity.source_path).context("read export source metadata")?
                != source.source
            {
                bail!(SOURCE_CHANGED);
            }
            return Ok(Box::new(OwnedDurableExportRaster(Arc::clone(
                &retained.pixels,
            ))));
        }

        // Drop the prior allocation before developing a new source.
        self.clear();
        let grade_stack =
            decode_grade_stack_draft_from_recipe_v1_snapshot(recipe.commit.snapshot())
                .context("decode frozen export Recipe graph")?;
        let pixels = Arc::new(
            session.render_basic_edit_export(
                &item.photo_id.to_string(),
                &source.location.display_path,
                &ffi::FfiEditExportRequest {
                    base_commit_id: item.recipe_commit_id.to_string(),
                    settings: encode_grade_stack_draft_recipe_v1(grade_stack)
                        .context("project frozen export Recipe into the desktop render request")?,
                    // The explicit commit supplies the Recipe template and provenance.
                    use_working_recipe: true,
                    bit_depth,
                },
            )?,
        );
        let owned_bytes = pixels.bytes.capacity() + pixels.samples16.capacity() * size_of::<u16>();
        if owned_bytes <= MAX_RETAINED_RASTER_BYTES {
            self.raster = Some(RetainedRaster {
                identity,
                pixels: Arc::clone(&pixels),
            });
        }
        Ok(Box::new(OwnedDurableExportRaster(pixels)))
    }

    pub(crate) fn clear(&mut self) {
        self.raster = None;
    }
}
