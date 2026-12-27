use crate::{
    AdvanceExportItem, Catalog, CatalogError, ExportFailure, ExportItemState, ExportPublication,
    ExportPublicationOutcome, NewExportOutputReceipt,
};

use super::queue_fixtures::{enqueue, enqueue_items, output, seeded_item};

fn stage_next(catalog: &mut Catalog, now_ms: i64) -> ExportPublication {
    use ExportItemState::{Encoding, Preparing, Rendering, WritingTemp};
    let item = catalog.claim_next_export_item(now_ms).unwrap().unwrap();
    for (expected_state, next_state) in [
        (Preparing, Rendering),
        (Rendering, Encoding),
        (Encoding, WritingTemp),
    ] {
        catalog
            .advance_export_item(&AdvanceExportItem {
                item_id: item.id,
                expected_state,
                next_state,
                failure: None,
                receipt: None,
                now_ms,
            })
            .unwrap();
    }
    ExportPublication {
        item_id: item.id,
        attempt_count: item.attempt_count,
        receipt: NewExportOutputReceipt {
            output: item.output,
            output_format: "jpeg".into(),
            byte_len: 123,
            content_digest: Some([5; 32]),
            receipt_json: r#"{"color_space":"srgb"}"#.into(),
        },
    }
}

#[test]
fn reopen_resolves_one_current_attempt_with_the_original_receipt() {
    let directory = tempfile::tempdir().unwrap();
    let path = directory.path().join("export.sqlite");
    let mut catalog = Catalog::open(&path).unwrap();
    enqueue(&mut catalog);
    let staged = stage_next(&mut catalog, 4);
    let mut stale = staged.clone();
    stale.attempt_count += 1;
    assert!(matches!(
        catalog.record_export_publication(&stale),
        Err(CatalogError::InvalidExport(_))
    ));
    catalog.record_export_publication(&staged).unwrap();
    assert!(
        catalog
            .export_output_receipt(staged.item_id)
            .unwrap()
            .is_none()
    );
    drop(catalog);

    let mut catalog = Catalog::open(&path).unwrap();
    assert_eq!(
        catalog.pending_export_publications().unwrap(),
        [staged.clone()]
    );
    let published = ExportPublicationOutcome::Published;
    assert!(
        !catalog
            .resolve_export_publication(staged.item_id, stale.attempt_count, published, 5)
            .unwrap()
    );
    assert!(
        catalog
            .resolve_export_publication(staged.item_id, staged.attempt_count, published, 6)
            .unwrap()
    );
    assert!(
        !catalog
            .resolve_export_publication(staged.item_id, staged.attempt_count, published, 7)
            .unwrap()
    );
    assert!(catalog.pending_export_publications().unwrap().is_empty());
    let receipt = catalog
        .export_output_receipt(staged.item_id)
        .unwrap()
        .unwrap();
    assert_eq!(receipt.output, staged.receipt.output);
    assert_eq!(receipt.content_digest, staged.receipt.content_digest);
    assert_eq!(receipt.byte_len, staged.receipt.byte_len);
    assert_eq!(receipt.receipt_json, staged.receipt.receipt_json);
    assert_eq!(
        catalog
            .export_item(staged.item_id)
            .unwrap()
            .unwrap()
            .attempt_count,
        1
    );
}

#[test]
fn conflict_retry_claims_only_the_selected_snapshot_and_clears_its_evidence() {
    let mut catalog = Catalog::open_in_memory().unwrap();
    let first = seeded_item(&mut catalog);
    let mut second = first.clone();
    second.output = output("/exports/other.jpg");
    let job = enqueue_items(&mut catalog, vec![first, second], 3);
    let staged = stage_next(&mut catalog, 4);
    catalog.record_export_publication(&staged).unwrap();
    let conflict = ExportPublicationOutcome::Conflict;
    assert!(
        catalog
            .resolve_export_publication(staged.item_id, staged.attempt_count, conflict, 5)
            .unwrap()
    );
    let outputs = catalog.retryable_export_outputs().unwrap();
    assert_eq!(outputs[0].item_id, staged.item_id);
    assert!(outputs[0].destination_conflict);
    let retried = catalog
        .claim_retryable_export_item(staged.item_id, ExportItemState::PausedConflict, 6)
        .unwrap();
    assert_eq!(retried.job_id, job.id);
    assert_eq!(retried.state, ExportItemState::Preparing);
    assert_eq!(retried.attempt_count, 2);
    assert_eq!(retried.output, staged.receipt.output);
    assert!(catalog.retryable_export_outputs().unwrap().is_empty());
    assert!(catalog.pending_export_publications().unwrap().is_empty());
    assert_eq!(
        catalog.claim_next_export_item(7).unwrap().unwrap().position,
        1
    );
}

#[test]
fn failed_retry_preserves_completed_outputs_and_requires_recoverable_failure() {
    use ExportItemState::{Completed, Failed, PausedConflict, Preparing};

    let mut catalog = Catalog::open_in_memory().unwrap();
    let first = seeded_item(&mut catalog);
    let mut second = first.clone();
    second.output = output("/exports/temporary.jpg");
    let mut third = first.clone();
    third.output = output("/exports/permanent.jpg");
    enqueue_items(&mut catalog, vec![first, second, third], 3);

    let successful = stage_next(&mut catalog, 4);
    catalog.record_export_publication(&successful).unwrap();
    assert!(
        catalog
            .resolve_export_publication(
                successful.item_id,
                successful.attempt_count,
                ExportPublicationOutcome::Published,
                5,
            )
            .unwrap()
    );
    let receipt = catalog.export_output_receipt(successful.item_id).unwrap();
    let mut failures = Vec::new();
    for retryable in [true, false] {
        let item = catalog.claim_next_export_item(6).unwrap().unwrap();
        failures.push(
            catalog
                .advance_export_item(&AdvanceExportItem {
                    item_id: item.id,
                    expected_state: Preparing,
                    next_state: Failed,
                    failure: Some(ExportFailure {
                        code: "test_output_failure".into(),
                        message: "The output cannot be written".into(),
                        retryable,
                    }),
                    receipt: None,
                    now_ms: 7,
                })
                .unwrap(),
        );
    }
    let eligible = catalog.retryable_export_outputs().unwrap();
    assert_eq!(eligible.len(), 1);
    assert_eq!(eligible[0].item_id, failures[0].id);
    assert!(!eligible[0].destination_conflict);
    assert!(
        catalog
            .claim_retryable_export_item(successful.item_id, Completed, 8)
            .is_err()
    );
    assert!(
        catalog
            .claim_retryable_export_item(failures[1].id, Failed, 8)
            .is_err()
    );
    assert!(
        catalog
            .claim_retryable_export_item(failures[0].id, PausedConflict, 8)
            .is_err()
    );
    let attempted = catalog
        .claim_retryable_export_item(failures[0].id, Failed, 9)
        .unwrap();
    assert_eq!(attempted.state, Preparing);
    assert_eq!(attempted.attempt_count, 2);
    assert_eq!(attempted.recipe_commit_id, failures[0].recipe_commit_id);
    assert_eq!(attempted.render_plan_digest, failures[0].render_plan_digest);
    assert_eq!(
        attempted.source_identity_digest,
        failures[0].source_identity_digest
    );
    assert_eq!(attempted.output, failures[0].output);
    assert!(
        catalog
            .claim_retryable_export_item(failures[0].id, Failed, 10)
            .is_err()
    );
    assert!(catalog.retryable_export_outputs().unwrap().is_empty());
    assert_eq!(
        catalog.export_output_receipt(successful.item_id).unwrap(),
        receipt
    );
    assert_eq!(
        catalog.export_item(failures[1].id).unwrap(),
        Some(failures[1].clone())
    );
}
