use std::{path::PathBuf, sync::Arc};

use anyhow::{Context, Result, anyhow, bail};
use shadow_ai::CancellationToken;
use shadow_catalog::{
    ExportItemRecord, ExportItemState, ExportJobId, RecipeCommitRecord, ReviewItemRecord,
};
use shadow_core::fingerprint_source;
use shadow_domain::RecipeCommitId;

use super::{ExportQueueService, SOURCE_CHANGED, source_identity_json};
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
const MAX_LOOKAHEAD_SOURCE_PIXELS: u64 = 32_000_000;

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

pub(crate) struct ExportLookaheadStop(CancellationToken);

impl ExportLookaheadStop {
    pub(crate) fn cancel(&self) {
        self.0.cancel();
    }
}

pub(crate) fn new_export_lookahead_stop() -> Box<ExportLookaheadStop> {
    Box::new(ExportLookaheadStop(CancellationToken::default()))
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
        let recipe = frozen_recipe(queue, &item)?;
        let identity = raster_identity(&item, &source, bit_depth)?;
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
        let pixels = Arc::new(session.render_basic_edit_export(
            &item.photo_id.to_string(),
            &source.location.display_path,
            &frozen_raster_request(&item, &recipe, bit_depth)?,
        )?);
        if raster_bytes(&pixels) <= MAX_RETAINED_RASTER_BYTES {
            self.raster = Some(RetainedRaster {
                identity,
                pixels: Arc::clone(&pixels),
            });
        }
        Ok(Box::new(OwnedDurableExportRaster(pixels)))
    }

    /// Warms one subsequent photo while the encoder owns the current pixels.
    /// The queue head stays queued. The normal claim and prepare paths still
    /// validate both frozen identities and the physical source fingerprint.
    pub(crate) fn prepare_next_photo(
        &mut self,
        session: &DesktopSession,
        current_job_id: &str,
        current_photo_id: &str,
        stop: &ExportLookaheadStop,
    ) -> Result<bool> {
        let Some(retained) = &self.raster else {
            return Ok(false);
        };
        if stop.0.is_cancelled() || retained.identity.bit_depth != 8 {
            return Ok(false);
        }
        let budget = MAX_RETAINED_RASTER_BYTES.saturating_sub(raster_bytes(&retained.pixels));
        let queue = &session.export_queue;
        let Some(item) = queue.catalog.peek_next_export_item()? else {
            return Ok(false);
        };
        // Same-photo output specs must finish sharing the existing raster first.
        if item.job_id.to_string() != current_job_id
            || item.photo_id.to_string() == current_photo_id
        {
            return Ok(false);
        }
        let output = shadow_core::native_path_from_location(&item.output)?;
        if output.try_exists()? || !output.parent().is_some_and(std::path::Path::is_dir) {
            return Ok(false);
        }
        let settings: serde_json::Value = serde_json::from_str(&queue.settings_for(&item)?)?;
        if settings["format"] == "dng" || settings["bitDepth"].as_u64().unwrap_or(8) != 8 {
            return Ok(false);
        }
        let Some(source) = queue.catalog.photo_source(item.photo_id)? else {
            return Ok(false);
        };
        if source.representation_id != item.representation_id
            || source_identity_json(&source)? != item.source_identity_json
        {
            return Ok(false);
        }
        let Some(metadata) = &source.metadata else {
            return Ok(false);
        };
        let dimensions = metadata.raw_dimensions;
        let source_pixels = u64::from(dimensions.width) * u64::from(dimensions.height);
        if metadata.raw_count != 1
            || source_pixels == 0
            || source_pixels > MAX_LOOKAHEAD_SOURCE_PIXELS
            || source_pixels * 3 > budget as u64
        {
            return Ok(false);
        }
        let identity = raster_identity(&item, &source, 8)?;
        let recipe = frozen_recipe(queue, &item)?;
        let Some(pixels) = session.render_export_lookahead(
            &item.photo_id.to_string(),
            &source.location.display_path,
            &frozen_raster_request(&item, &recipe, 8)?,
            budget as u64,
            &stop.0,
        )?
        else {
            return Ok(false);
        };
        if stop.0.is_cancelled() || raster_bytes(&pixels) > budget {
            return Ok(false);
        }
        self.raster = Some(RetainedRaster {
            identity,
            pixels: Arc::new(pixels),
        });
        Ok(true)
    }

    pub(crate) fn clear(&mut self) {
        self.raster = None;
    }
}

fn raster_bytes(pixels: &ffi::FfiEditedExportRaster) -> usize {
    pixels.bytes.capacity() + pixels.samples16.capacity() * size_of::<u16>()
}

fn frozen_recipe(
    queue: &ExportQueueService,
    item: &ExportItemRecord,
) -> Result<RecipeCommitRecord> {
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
    Ok(recipe)
}

fn raster_identity(
    item: &ExportItemRecord,
    source: &ReviewItemRecord,
    bit_depth: u8,
) -> Result<RasterIdentity> {
    Ok(RasterIdentity {
        job_id: item.job_id,
        source_path: catalog_native_path(source)?,
        source_identity_digest: item.source_identity_digest,
        recipe_commit_id: item.recipe_commit_id,
        recipe_snapshot_digest: item.recipe_snapshot_digest,
        render_plan_digest: item.render_plan_digest,
        bit_depth,
    })
}

fn frozen_raster_request(
    item: &ExportItemRecord,
    recipe: &RecipeCommitRecord,
    bit_depth: u8,
) -> Result<ffi::FfiEditExportRequest> {
    let grade_stack = decode_grade_stack_draft_from_recipe_v1_snapshot(recipe.commit.snapshot())
        .context("decode frozen export Recipe graph")?;
    Ok(ffi::FfiEditExportRequest {
        base_commit_id: item.recipe_commit_id.to_string(),
        settings: encode_grade_stack_draft_recipe_v1(grade_stack)
            .context("project frozen export Recipe into the desktop render request")?,
        // The explicit commit supplies the Recipe template and provenance.
        use_working_recipe: true,
        bit_depth,
    })
}
