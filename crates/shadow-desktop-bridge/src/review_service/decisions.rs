//! Durable human Review decision mutations and ABI projection.

use anyhow::{Context, Result as AnyResult, anyhow, bail};
use shadow_catalog::{
    CatalogError, ReviewAlbumSnapshot, ReviewBatchReceipt, ReviewBatchUndoResult,
};
use shadow_domain::{
    MAX_PHOTO_RATING, NewPhotoDecisionEvent, PhotoDecisionEvent, PhotoDecisionOrigin,
    PhotoDecisionState, PhotoFlag, PhotoId,
};
use uuid::Uuid;

use crate::{ffi, wall_clock::current_time_ms};

use super::ReviewService;

#[derive(Debug)]
pub(super) struct SavedBatchUndo {
    id: String,
    receipt: ReviewBatchReceipt,
    album_members: Vec<PhotoId>,
}

impl ReviewService {
    pub(crate) fn photo_decision_state(
        &self,
        photo_id: &str,
    ) -> AnyResult<ffi::FfiPhotoDecisionState> {
        let photo_id: PhotoId = photo_id
            .parse()
            .with_context(|| format!("parse Review decision photo id {photo_id}"))?;
        Ok(ffi_photo_decision_state(
            photo_id,
            self.catalog.photo_decision_state(photo_id)?,
        ))
    }

    pub(crate) fn set_photo_decision(
        &self,
        photo_id: &str,
        expected_head_sequence: u64,
        flag: ffi::FfiDecisionFlag,
        rating: u8,
    ) -> AnyResult<ffi::FfiReviewDecisionMutationReceipt> {
        self.set_photo_decision_event(photo_id, expected_head_sequence, photo_flag(flag)?, rating)
            .map(ffi_photo_decision_receipt)
    }

    pub(crate) fn apply_photo_batch(
        &self,
        decisions: &[ffi::FfiReviewBatchDecision],
        album_name: &str,
        album_photo_ids: Vec<String>,
        record_undo: bool,
    ) -> AnyResult<ffi::FfiReviewBatchReceipt> {
        let now_ms = current_time_ms()?;
        let events = decisions
            .iter()
            .map(|decision| {
                Ok(NewPhotoDecisionEvent {
                    event_id: Uuid::now_v7().to_string(),
                    photo_id: decision
                        .photo_id
                        .parse()
                        .context("parse batch decision photo id")?,
                    occurred_at_unix_ms: now_ms,
                    origin: PhotoDecisionOrigin::Human,
                    expected_head_sequence: decision.expected_head_sequence,
                    before_flag: photo_flag(decision.before_flag)?,
                    before_rating: decision.before_rating,
                    after_flag: photo_flag(decision.after_flag)?,
                    after_rating: decision.after_rating,
                })
            })
            .collect::<AnyResult<Vec<_>>>()?;
        let album = if album_name.is_empty() && album_photo_ids.is_empty() {
            None
        } else {
            Some(ReviewAlbumSnapshot {
                name: album_name.to_owned(),
                photo_ids: album_photo_ids
                    .iter()
                    .map(|id| id.parse().context("parse batch album photo id"))
                    .collect::<AnyResult<Vec<_>>>()?,
            })
        };
        let mut undo_slot = if record_undo && (!events.is_empty() || album.is_some()) {
            Some(
                self.batch_undo
                    .lock()
                    .map_err(|_| anyhow!("Review batch undo state unavailable"))?,
            )
        } else {
            None
        };
        let album_members = match (&undo_slot, &album) {
            (Some(_), Some(album)) => album.photo_ids.clone(),
            _ => Vec::new(),
        };
        let receipt = self.catalog.apply_review_batch(events, album, now_ms)?;
        let undo_id = if undo_slot.is_some() {
            Uuid::now_v7().to_string()
        } else {
            String::new()
        };
        let result = ffi::FfiReviewBatchReceipt {
            decisions: receipt
                .decisions
                .iter()
                .cloned()
                .map(ffi_photo_decision_receipt)
                .collect(),
            album_id: receipt
                .album
                .as_ref()
                .map(|album| album.id.to_string())
                .unwrap_or_default(),
            undo_id: undo_id.clone(),
        };
        if let Some(slot) = undo_slot.as_mut() {
            **slot = Some(SavedBatchUndo {
                id: undo_id,
                receipt,
                album_members,
            });
        }
        Ok(result)
    }

    pub(crate) fn undo_photo_batch(
        &self,
        undo_id: &str,
    ) -> AnyResult<ffi::FfiReviewBatchUndoReceipt> {
        use ffi::FfiReviewBatchUndoStatus as Status;

        let mut slot = self
            .batch_undo
            .lock()
            .map_err(|_| anyhow!("Review batch undo state unavailable"))?;
        let Some(batch) = slot.as_ref().filter(|batch| batch.id == undo_id) else {
            return Ok(ffi::FfiReviewBatchUndoReceipt {
                status: Status::Unavailable,
                decisions: Vec::new(),
                album_removed: false,
            });
        };
        let reversed = self.catalog.undo_review_batch(
            batch.receipt.clone(),
            batch.album_members.clone(),
            current_time_ms()?,
        )?;
        let (status, decisions, album_removed) = match reversed {
            ReviewBatchUndoResult::Undone(events) => {
                (Status::Undone, events, batch.receipt.album.is_some())
            }
            ReviewBatchUndoResult::DecisionsChanged => {
                (Status::DecisionsChanged, Vec::new(), false)
            }
            ReviewBatchUndoResult::AlbumChanged => (Status::AlbumChanged, Vec::new(), false),
        };
        *slot = None;
        Ok(ffi::FfiReviewBatchUndoReceipt {
            status,
            decisions: decisions
                .into_iter()
                .map(ffi_photo_decision_receipt)
                .collect(),
            album_removed,
        })
    }

    /// The same authoritative user-directed mutation for non-CXX consumers.
    /// Return the transaction's exact event, never a later mutable state read.
    pub(crate) fn set_photo_decision_event(
        &self,
        photo_id: &str,
        expected_head_sequence: u64,
        flag: PhotoFlag,
        rating: u8,
    ) -> AnyResult<PhotoDecisionEvent> {
        let photo_id: PhotoId = photo_id
            .parse()
            .with_context(|| format!("parse Review decision photo id {photo_id}"))?;
        if rating > MAX_PHOTO_RATING {
            return Err(CatalogError::InvalidPhotoDecision(format!(
                "Review decision rating must be in 0 through {MAX_PHOTO_RATING}"
            ))
            .into());
        }
        let before = self.catalog.photo_decision_state(photo_id)?;
        if before.head_sequence != expected_head_sequence {
            return Err(CatalogError::PhotoDecisionHeadMismatch {
                photo_id,
                expected: expected_head_sequence,
                actual: before.head_sequence,
            }
            .into());
        }
        let event = self
            .catalog
            .append_photo_decision_event(&NewPhotoDecisionEvent {
                event_id: Uuid::now_v7().to_string(),
                photo_id,
                occurred_at_unix_ms: current_time_ms()?,
                origin: PhotoDecisionOrigin::Human,
                expected_head_sequence,
                before_flag: before.flag,
                before_rating: before.rating,
                after_flag: flag,
                after_rating: rating,
            })?;
        Ok(event)
    }
}

fn photo_flag(flag: ffi::FfiDecisionFlag) -> AnyResult<PhotoFlag> {
    match flag {
        ffi::FfiDecisionFlag::Unflagged => Ok(PhotoFlag::Unflagged),
        ffi::FfiDecisionFlag::Picked => Ok(PhotoFlag::Picked),
        ffi::FfiDecisionFlag::Rejected => Ok(PhotoFlag::Rejected),
        _ => bail!("unsupported Review decision flag"),
    }
}

pub(crate) const fn ffi_decision_flag(flag: PhotoFlag) -> ffi::FfiDecisionFlag {
    match flag {
        PhotoFlag::Unflagged => ffi::FfiDecisionFlag::Unflagged,
        PhotoFlag::Picked => ffi::FfiDecisionFlag::Picked,
        PhotoFlag::Rejected => ffi::FfiDecisionFlag::Rejected,
    }
}

fn ffi_photo_decision_state(
    photo_id: PhotoId,
    state: PhotoDecisionState,
) -> ffi::FfiPhotoDecisionState {
    ffi::FfiPhotoDecisionState {
        photo_id: photo_id.to_string(),
        head_sequence: state.head_sequence,
        flag: ffi_decision_flag(state.flag),
        rating: state.rating,
    }
}

fn ffi_photo_decision_receipt(event: PhotoDecisionEvent) -> ffi::FfiReviewDecisionMutationReceipt {
    ffi::FfiReviewDecisionMutationReceipt {
        event_id: event.event_id,
        sequence: event.sequence,
        photo_id: event.photo_id.to_string(),
        occurred_at_unix_ms: event.occurred_at_unix_ms,
        before_head_sequence: event.before_head_sequence,
        before_flag: ffi_decision_flag(event.before_flag),
        before_rating: event.before_rating,
        after_flag: ffi_decision_flag(event.after_flag),
        after_rating: event.after_rating,
    }
}
