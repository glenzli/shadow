use crate::{
    AdvanceExportItem, Catalog, CatalogError, ExportItemState, ExportPublication,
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
    assert_eq!(
        catalog.paused_export_outputs().unwrap()[0].item_id,
        staged.item_id
    );
    let retried = catalog
        .claim_conflicted_export_item(staged.item_id, 6)
        .unwrap();
    assert_eq!(retried.job_id, job.id);
    assert_eq!(retried.state, ExportItemState::Preparing);
    assert_eq!(retried.attempt_count, 2);
    assert_eq!(retried.output, staged.receipt.output);
    assert!(catalog.paused_export_outputs().unwrap().is_empty());
    assert!(catalog.pending_export_publications().unwrap().is_empty());
    assert_eq!(
        catalog.claim_next_export_item(7).unwrap().unwrap().position,
        1
    );
}
