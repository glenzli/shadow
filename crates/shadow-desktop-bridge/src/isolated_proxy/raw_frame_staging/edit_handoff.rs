use std::{path::Path, sync::Mutex};

use anyhow::Result;

use super::{IsolatedRawFrameStaging, open_staged_frame, stage_raw_frame};
use crate::isolated_proxy::{
    provider_inventory::inspect_provider_host_for_edit_handoff, route_identity::DecoderSafetyKey,
};

// A Z9 frame needs about 87 MiB. Retain only one owner-only scratch frame
// between preview and detail, and let larger frames use ordinary staging.
const MAX_RETAINED_SAMPLE_BYTES: u64 = 128 * 1024 * 1024;

#[derive(Debug)]
struct StagedPreviewFrame {
    key: DecoderSafetyKey,
    router_identity: String,
    frame: IsolatedRawFrameStaging,
}

/// Carries one verified sensor frame between the two consumers in a desktop
/// session. This slot never owns a render or blocks another photo's decode.
#[derive(Debug, Default)]
pub(crate) struct EditRawFrameHandoff {
    preview: Mutex<Option<StagedPreviewFrame>>,
}

impl EditRawFrameHandoff {
    pub(crate) fn prepare_preview<T>(
        &self,
        helper: &Path,
        root: &Path,
        source: &Path,
        prepare: impl FnOnce(&Path) -> Result<T>,
    ) -> Result<T> {
        let key = DecoderSafetyKey::raw_frame_staging(source, helper).ok();
        let (frame, router_identity) = stage_raw_frame(helper, root, source, true)?;
        let prepared = prepare(frame.manifest_path())?;
        if frame.descriptor().sample_bytes <= MAX_RETAINED_SAMPLE_BYTES
            && let (Some(key), Some(router_identity)) = (key, router_identity)
            && key.is_current(source, helper)
        {
            self.retain(StagedPreviewFrame {
                key,
                router_identity,
                frame,
            });
        }
        Ok(prepared)
    }

    pub(crate) fn take_for_detail(
        &self,
        helper: &Path,
        source: &Path,
    ) -> Option<IsolatedRawFrameStaging> {
        // A live child inventory also covers provider modules discovered
        // through private links, whose identity is absent from the parent env.
        let key = DecoderSafetyKey::raw_frame_staging(source, helper).ok()?;
        let candidate = self.take_matching(&key)?;
        let inventory = inspect_provider_host_for_edit_handoff(helper).ok()?;
        if inventory.router_version != candidate.router_identity {
            return None;
        }
        let (_, _, descriptor) = open_staged_frame(candidate.frame.manifest_path()).ok()?;
        if &descriptor != candidate.frame.descriptor() || !key.is_current(source, helper) {
            return None;
        }
        Some(candidate.frame)
    }

    fn retain(&self, candidate: StagedPreviewFrame) {
        let evicted = self
            .preview
            .lock()
            .ok()
            .and_then(|mut preview| preview.replace(candidate));
        drop(evicted);
    }

    fn take_matching(&self, key: &DecoderSafetyKey) -> Option<StagedPreviewFrame> {
        let mut preview = self.preview.lock().ok()?;
        if preview.as_ref().is_some_and(|entry| entry.key == *key) {
            return preview.take();
        }
        None
    }
}
