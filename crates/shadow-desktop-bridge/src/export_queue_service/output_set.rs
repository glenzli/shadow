//! A job stores the ordered output recipes once, independently of the number
//! of photos. Each consecutive group of N positions belongs to one photo.
//! Catalog preserves those positions through interruption, retry and reopen.

use std::collections::BTreeSet;

use anyhow::{Context, Result, bail};
use serde_json::Value;
use shadow_core::native_path_from_location;
use shadow_domain::AssetLocation;

use super::validate_export_target;
use crate::ffi::FfiDurableExportTarget;

const SCHEMA: &str = "shadow-output-set-20261227.1";

pub(super) struct OutputSet {
    settings: Value,
}

impl OutputSet {
    pub(super) fn parse(json: &str) -> Result<Self> {
        let settings: Value =
            serde_json::from_str(json).context("parse durable export settings JSON")?;
        if !settings.is_object() {
            bail!("durable export settings must be one JSON object");
        }
        let schema = settings["schema"].as_str().unwrap_or_default();
        if settings.get("outputs").is_some() || schema.starts_with("shadow-output-set-") {
            if schema != SCHEMA {
                bail!("unsupported durable output set schema");
            }
            let Some(recipes) = settings["outputs"].as_array() else {
                bail!("an output set needs an array of recipes");
            };
            if recipes.len() < 2
                || recipes.iter().any(|recipe| {
                    recipe.get("outputs").is_some()
                        || recipe.get("schema").is_none()
                        || !matches!(
                            recipe["format"].as_str(),
                            Some("png" | "jpeg" | "tiff" | "dng")
                        )
                })
            {
                bail!("an output set needs at least two complete output recipes");
            }
        }
        Ok(Self { settings })
    }

    pub(super) fn snapshot(&self) -> String {
        self.settings.to_string()
    }

    fn recipes(&self) -> &[Value] {
        self.settings["outputs"]
            .as_array()
            .map_or_else(|| std::slice::from_ref(&self.settings), Vec::as_slice)
    }

    pub(super) fn width(&self) -> usize {
        self.recipes().len()
    }

    pub(super) fn at(&self, position: u32, output: &AssetLocation) -> Result<String> {
        let recipe = &self.recipes()[position as usize % self.width()];
        if self.width() > 1 {
            validate_extension(recipe, output)?;
        }
        Ok(recipe.to_string())
    }

    /// Validate the entire expansion before a neutral autosave can be created.
    /// Existing flat jobs can still repeat a photo at unrelated destinations.
    pub(super) fn destinations(
        &self,
        targets: &[FfiDurableExportTarget],
    ) -> Result<Vec<AssetLocation>> {
        let mut seen = BTreeSet::new();
        let mut photos = BTreeSet::new();
        let mut destinations = Vec::with_capacity(targets.len());
        for group in targets.chunks(self.width()) {
            let first = &group[0];
            if group.len() != self.width() || (self.width() > 1 && !photos.insert(&first.photo_id))
            {
                bail!("each photo requires one complete group of outputs");
            }
            for (target, recipe) in group.iter().zip(self.recipes()) {
                if target.photo_id != first.photo_id
                    || target.source_path != first.source_path
                    || target.recipe_commit_id != first.recipe_commit_id
                    || target.representation_id != first.representation_id
                {
                    bail!("all outputs of a photo require the same source and Recipe");
                }
                if !target.recipe_commit_id.is_empty() && recipe["format"] == "dng" {
                    bail!("a named version requires raster outputs");
                }
                let output = validate_export_target(target)?;
                if self.width() > 1 {
                    validate_extension(recipe, &output)?;
                }
                if !seen.insert((output.platform.as_str(), output.native_path.clone())) {
                    bail!("one export job cannot publish two items to the same destination");
                }
                destinations.push(output);
            }
        }
        Ok(destinations)
    }
}

fn validate_extension(recipe: &Value, output: &AssetLocation) -> Result<()> {
    let path = native_path_from_location(output)?;
    let extension = path
        .extension()
        .and_then(|value| value.to_str())
        .unwrap_or_default();
    if !matches!(
        (
            recipe["format"].as_str(),
            extension.to_ascii_lowercase().as_str()
        ),
        (Some("png"), "png")
            | (Some("jpeg"), "jpg" | "jpeg")
            | (Some("tiff"), "tif" | "tiff")
            | (Some("dng"), "dng")
    ) {
        bail!("export filename extension disagrees with the frozen output format");
    }
    Ok(())
}
