# shadow-desktop-bridge

`shadow-desktop-bridge` is the long-lived Rust application boundary consumed by the Qt desktop
shell and the headless CLI. It owns coarse application services and the CXX-facing `DesktopSession`; it does not own QML
presentation, SQLite schema details, or native image algorithms.

## Responsibility index

| Change | Primary owner |
| --- | --- |
| Persistent Qt-free JSON project operations, exact existing Recipe/CAS delegation, managed original admission, precommit draft preview and headless PNG file delivery | [`src/headless_project.rs`](src/headless_project.rs), [`src/headless_project/`](src/headless_project/) |
| Headless basic/geometry and five-channel curve authoring/read projection into the canonical desktop DTO, preserving complete Recipe state and existing CAS | [`src/headless_project/edit.rs`](src/headless_project/edit.rs), [`src/headless_project/protocol.rs`](src/headless_project/protocol.rs) |
| Headless explicitly user-directed flags/ratings, exact existing decision-ledger CAS receipts, bounded history and honest provenance limits | [`src/headless_project/review.rs`](src/headless_project/review.rs), [`src/review_service/decisions.rs`](src/review_service/decisions.rs) |
| Desktop CXX structs, methods, and session composition | [`src/lib.rs`](src/lib.rs) |
| Whole-profile SQLite/attachment snapshots, verified immutable backup manifests, fresh-identity restores and runnable-work isolation | [`src/storage_profile_archive.rs`](src/storage_profile_archive.rs), [`src/storage_profile_archive/`](src/storage_profile_archive/) |
| Versioned Recipe document projection and verified bundled LUT storage | [`src/recipe_interchange.rs`](src/recipe_interchange.rs), [`src/recipe_lut_resources.rs`](src/recipe_lut_resources.rs) |
| Exact pre-curve recipe prefix, existing warm-source lookup and cancellable scalar input map | [`src/edit_preview/curve_input.rs`](src/edit_preview/curve_input.rs) |
| Frozen color-only Grade Stack projection, explicit omissions, and cancellable LUT export | [`src/lut_export.rs`](src/lut_export.rs) |
| Checkpointed smart-category classification projection and session-local batch cancellation | [`src/session_smart_classification.rs`](src/session_smart_classification.rs) |
| Library service composition | [`src/library_service.rs`](src/library_service.rs) |
| Ordered Library photo paging, facets, and signed visual presentation | [`src/library_service/browse.rs`](src/library_service/browse.rs) |
| Provider-independent Library viewport aggregation | [`src/library_service/map_browse.rs`](src/library_service/map_browse.rs) |
| Coordinate-bound reverse-geocoding candidate/result bridge | [`src/library_service/place_resolution.rs`](src/library_service/place_resolution.rs) |
| Library filter, order, facet, and typed cursor wire contract | [`src/library_service/query_contract.rs`](src/library_service/query_contract.rs) |
| Hierarchical keyword taxonomy, assignment provenance, batch mutation, and CXX projection | [`src/library_service/keywords.rs`](src/library_service/keywords.rs) |
| Non-destructive removal of logical photos from active Library projections | [`src/library_service/lifecycle.rs`](src/library_service/lifecycle.rs) |
| Albums, memberships, and photo-affinity state | [`src/library_service/organization.rs`](src/library_service/organization.rs) |
| Source inventory removal, source-health/missing-location projections, and all-location-confirmed missing-photo reconciliation | [`src/library_service/source_health.rs`](src/library_service/source_health.rs) |
| Manual capture/GPS correction state and single-photo mutation | [`src/library_service/metadata.rs`](src/library_service/metadata.rs) |
| Batch capture-time, manual-coordinate, and GPX preview/apply lifecycles | [`src/library_service/metadata/capture_time_batch.rs`](src/library_service/metadata/capture_time_batch.rs), [`src/library_service/metadata/coordinate_batch.rs`](src/library_service/metadata/coordinate_batch.rs), [`src/library_service/metadata/gpx.rs`](src/library_service/metadata/gpx.rs) |
| Read-only reference photo/video-folder capture-time/GPS anchors for explicit location completion | [`src/location_reference_service.rs`](src/location_reference_service.rs), [`src/location_reference_service/video_metadata.rs`](src/location_reference_service/video_metadata.rs), [`src/session_location_reference.rs`](src/session_location_reference.rs) |
| Desktop-session Library, relink, scan, and durable-export CXX delegation | [`src/session_library.rs`](src/session_library.rs), [`src/session_scan.rs`](src/session_scan.rs), [`src/session_export.rs`](src/session_export.rs) |
| Exact pipeline source inspection and metadata admission into a caller-isolated temporary Catalog | [`src/session_pipeline.rs`](src/session_pipeline.rs) |
| Desktop-session Review and cache-maintenance CXX delegation | [`src/session_review.rs`](src/session_review.rs), [`src/session_cache_maintenance.rs`](src/session_cache_maintenance.rs) |
| Authorized anonymous-person analysis, durable local-summary projection, merge/undo/clear delegation, and embedding/coordinate-free CXX projection; empty endpoint input delegates to the shared Infer Runtime Consumer resolver | [`src/session_people_analysis.rs`](src/session_people_analysis.rs) |
| Independently clearable local People Store keyed to Catalog photo identities, with additive occurrence reconciliation, per-occurrence portraits, and durable corrections; face embeddings are never persisted | [`src/people_library_store.rs`](src/people_library_store.rs) |
| Additive model refresh and bounded durable correction history | [`src/people_library_store/reconciliation.rs`](src/people_library_store/reconciliation.rs), [`src/people_library_store/history.rs`](src/people_library_store/history.rs) |
| Session-local people-analysis job identity, cooperative cancellation between provider calls, monotonic progress, terminal state, and bounded retirement | [`src/people_analysis_service.rs`](src/people_analysis_service.rs) |
| Desktop-session bounded SigLIP text-to-image ranking, smart-category batching, and vector-free CXX projection; explicit endpoint input remains the diagnostic override | [`src/session_semantic_search.rs`](src/session_semantic_search.rs), [`src/session_smart_classification.rs`](src/session_smart_classification.rs) |
| Desktop-session resumable Qwen image-understanding batches, rebuildable description/keyword proposals, and closed-set classification review with explicit acceptance or dismissal | [`src/session_image_understanding.rs`](src/session_image_understanding.rs) |
| Canonical wall-clock conversion and digest encoding | [`src/wall_clock.rs`](src/wall_clock.rs), [`src/digest_hex.rs`](src/digest_hex.rs) |
| Lossless crop/mask preparation and accepted repair orchestration; transient candidate order equals acceptance order | [`src/session_image_completion.rs`](src/session_image_completion.rs), [`src/image_completion_service.rs`](src/image_completion_service.rs) |
| Automatic completion source matching and quiet review of non-color changes | [`src/image_completion_source.rs`](src/image_completion_source.rs) |
| Local Infer completion admission, bounded RGB-to-linear reconstruction, and eight-entry / 8 MiB session candidate reuse with explicit refresh bypass | [`src/image_completion_runtime.rs`](src/image_completion_runtime.rs), [`src/image_completion_runtime/color_encoding.rs`](src/image_completion_runtime/color_encoding.rs), [`src/image_completion_runtime/request_cache.rs`](src/image_completion_runtime/request_cache.rs) |
| Shared default Infer Runtime credential location across RAW denoise, subject masks, and image completion | [`src/infer_runtime_credentials.rs`](src/infer_runtime_credentials.rs) |
| Folder import lifecycle, scan-fenced viewport priority for camera previews and refinements, and background technical observation | [`src/scan_service.rs`](src/scan_service.rs), [`shadow-core/decode_inspection/progressive.rs`](../shadow-core/src/decode_inspection/progressive.rs), [`priority_queue.rs`](../shadow-core/src/decode_inspection/progressive/priority_queue.rs) |
| Isolated, nonce-bound camera JPEG extraction and temporary-transfer cleanup | [`src/isolated_proxy/embedded_preview.rs`](src/isolated_proxy/embedded_preview.rs) |
| Folder-owned source relinking from scan evidence, an unavailable Library card, or a configured source: verified attachment, replacement-root adoption, unresolved counts, and safe obsolete-source retirement | [`src/relink_service.rs`](src/relink_service.rs) |
| Replacement-folder planning: old-directory sibling/source-tree discovery, exact-identity matching, bounded legacy identity bootstrapping, ambiguity rejection, and pre-scan duplicate prevention | [`src/relink_service/folder_recovery.rs`](src/relink_service/folder_recovery.rs) |
| Review presentation, decisions, and comparison evidence | [`src/review_service.rs`](src/review_service.rs) |
| Exact selected-photo EXIF and technical inspection, independent from virtualized Review pages | [`src/photo_inspection_service.rs`](src/photo_inspection_service.rs), [`src/session_photo_inspection.rs`](src/session_photo_inspection.rs) |
| Authenticated remote-Mac Library mirror, client-local curation, verified original cache residency, and local Catalog edit admission without losing remote origin | [`src/remote_library_service.rs`](src/remote_library_service.rs), [`src/session_remote_library.rs`](src/session_remote_library.rs) |
| This Mac's managed Library-server lifecycle, embedded-preview-first Provider routing, shared-root scanning, rebuildable development-schema recovery, cache reset, and CXX projection | [`src/library_server_service.rs`](src/library_server_service.rs), [`src/library_server_service/provider_host.rs`](src/library_server_service/provider_host.rs), [`src/library_server_host.rs`](src/library_server_host.rs), [`src/session_library_server.rs`](src/session_library_server.rs) |
| Photo source admission, Provider Host inventory, quarantine, optics discovery, and raster delivery | [`src/session_photo_source.rs`](src/session_photo_source.rs), [`src/photo_provider.rs`](src/photo_provider.rs), [`src/isolated_proxy.rs`](src/isolated_proxy.rs), [`src/isolated_proxy/provider_inventory.rs`](src/isolated_proxy/provider_inventory.rs) |
| Typed Infer Runtime SAM 2.1 probability-mask consumption, transient person detection and face parsing from one prepared in-memory JPEG, local-only provenance admission, and proposal staging; Shadow does not install or host the models | [`src/subject_mask_runtime.rs`](src/subject_mask_runtime.rs) |
| Transient per-photo person thumbnails, exact face-parsing ontology, multi-region label composition, and bounded session payloads | [`src/subject_mask_people.rs`](src/subject_mask_people.rs) |
| Bounded input reuse, discovered-person and parsed-label caches, proposal preview, registration, apply, and discard authority | [`src/subject_mask_service.rs`](src/subject_mask_service.rs) |
| Subject-mask input, original-space geometry, macOS Vision foreground selection, guided SAM, and proposal staging | [`src/session_subject_mask.rs`](src/session_subject_mask.rs), [`src/subject_mask_runtime.rs`](src/subject_mask_runtime.rs) |
| Measured subject emphasis and transient grade plans using a staged raster | [`src/session_subject_emphasis.rs`](src/session_subject_emphasis.rs), [`src/session_auto_start.rs`](src/session_auto_start.rs) |
| Destination-safe semantic Recipe import planning, bounded per-session item lifecycles, target-identity validation, and CXX projection | [`src/recipe_import_plan.rs`](src/recipe_import_plan.rs), [`src/recipe_import_service.rs`](src/recipe_import_service.rs), [`src/session_recipe_import.rs`](src/session_recipe_import.rs) |
| Infer Runtime RAW foundation execution through typed lease/SCM_RIGHTS handles, cache-before-runtime alias resolution, cancellation, independent `.shadowrawf` verification/publication, and unavailable-feature status without local-model fallback | [`src/raw_foundation_runtime.rs`](src/raw_foundation_runtime.rs), [`src/raw_foundation_runtime/infer_materialization.rs`](src/raw_foundation_runtime/infer_materialization.rs), [`src/raw_foundation_runtime/infer_materialization/alias_store.rs`](src/raw_foundation_runtime/infer_materialization/alias_store.rs), [`src/isolated_proxy/raw_frame_staging.rs`](src/isolated_proxy/raw_frame_staging.rs) |
| Windows current-user/SYSTEM ownership for RAW decoder staging and unpublished Infer output handles | [`src/private_staging.rs`](src/private_staging.rs), [`src/isolated_proxy/raw_frame_staging.rs`](src/isolated_proxy/raw_frame_staging.rs) |
| Shared local Infer vision-result execution admission for mask and completion promotion: exact service/Build identity, CPU/CoreML/CUDA plan recording and fallback rejection | [`src/infer_execution_plan.rs`](src/infer_execution_plan.rs) |
| Cancellable RAW foundation job progress and terminal descriptor ownership | [`src/raw_foundation_service.rs`](src/raw_foundation_service.rs) |
| Session-ready and restart-resolved `.shadowrawf` association, re-verification, exact zero-strength bypass, strength-independent verified-artifact identity, and bounded native render transfer | [`src/raw_foundation_render_source.rs`](src/raw_foundation_render_source.rs) |
| Desktop-session RAW foundation model probing and opaque job delegation | [`src/session_raw_foundation.rs`](src/session_raw_foundation.rs) |
| Bounded persistent grid-proxy identity from the complete RAW plan and optional isolated-helper graph | [`src/photo_provider/grid_proxy_identity.rs`](src/photo_provider/grid_proxy_identity.rs) |
| Preview identity, cancellation, session-local reuse, exact optional RAW-foundation source identity, bounded strength rebinding over one retained original/AI basis, and isolated-helper RawFrame staging for manual RAW white balance when the public decoder cannot open the locally materialized source | [`src/preview_cache_identity.rs`](src/preview_cache_identity.rs), [`src/preview_render_registry.rs`](src/preview_render_registry.rs), [`src/session_preview_store.rs`](src/session_preview_store.rs), [`src/edit_preview/warm_session_cache.rs`](src/edit_preview/warm_session_cache.rs) |
| 1:1 detail tile geometry and prepared-source reuse keyed by the optional RAW foundation and render strength. Provider-only RAW uses the staged sensor frame for detail, including camera and manual white balance. | [`src/detail_viewport.rs`](src/detail_viewport.rs), [`src/detail_tile_cache.rs`](src/detail_tile_cache.rs), [`src/session_edit_render.rs`](src/session_edit_render.rs), [`src/export_service.rs`](src/export_service.rs) |
| Interactive RGB8 preview transaction, settled JPEG/analysis policy, terminal linearization, durable-publication call, stable cross-language payload lifetime, and descriptor projection | [`src/edit_preview/service.rs`](src/edit_preview/service.rs), [`src/edit_preview/owned_response.rs`](src/edit_preview/owned_response.rs), [`src/edit_preview/response.rs`](src/edit_preview/response.rs) |
| Desktop-session full-detail viewport, AI RAW-foundation routing, and prepared-source lifecycle | [`src/session_edit_render.rs`](src/session_edit_render.rs) |
| One verified preview sensor frame available to the matching detail request | [`src/isolated_proxy/raw_frame_staging/edit_handoff.rs`](src/isolated_proxy/raw_frame_staging/edit_handoff.rs) |
| Settled Recipe-preview identity, blob storage, and Catalog publication | [`src/edit_preview/recipe_preview_store.rs`](src/edit_preview/recipe_preview_store.rs) |
| Before-preview composition projection: retain geometry and optics, discard grading and RAW development edits, without inheriting the working Recipe | [`src/recipe_v1/render_request.rs`](src/recipe_v1/render_request.rs) |
| Working drafts, named versions, checkout, and edit-reference publication | [`src/session_edit_history.rs`](src/session_edit_history.rs) |
| Photo Variant lifecycle, active-head projection, and stale-editor isolation | [`src/session_photo_variants.rs`](src/session_photo_variants.rs), [`src/session_edit_history.rs`](src/session_edit_history.rs) |
| Bounded per-photo Recipe history, Library-wide commit/ref paging, reference decoration, and semantic diff projection | [`src/history_service.rs`](src/history_service.rs), [`src/session_history.rs`](src/session_history.rs) |
| Recipe v1 draft model and complete Foundation/Grade Stack FFI translation, including the independent photo-local AI RAW Denoise singleton, path-free model intent, persisted denoise and per-Grade-Node strength, historical v1 wire compatibility, validation, stable identity, snapshot codec and layout, verified managed-raster resolution, one immutable source-development contract shared by preview/detail/export, render-plan compilation, and version summaries | [`src/recipe_v1.rs`](src/recipe_v1.rs), [`src/recipe_v1/draft.rs`](src/recipe_v1/draft.rs), [`src/recipe_v1/ffi_adapter.rs`](src/recipe_v1/ffi_adapter.rs), [`src/recipe_v1/validation.rs`](src/recipe_v1/validation.rs), [`src/recipe_v1/identity.rs`](src/recipe_v1/identity.rs), [`src/recipe_v1/snapshot_encode.rs`](src/recipe_v1/snapshot_encode.rs), [`src/recipe_v1/snapshot_decode.rs`](src/recipe_v1/snapshot_decode.rs), [`src/recipe_v1/snapshot_layout.rs`](src/recipe_v1/snapshot_layout.rs), [`src/recipe_v1/managed_raster_resolution.rs`](src/recipe_v1/managed_raster_resolution.rs), [`src/recipe_v1/foundation_development.rs`](src/recipe_v1/foundation_development.rs), [`src/recipe_v1/render_request.rs`](src/recipe_v1/render_request.rs), [`src/recipe_v1/compiler.rs`](src/recipe_v1/compiler.rs), [`src/edit_version_diff.rs`](src/edit_version_diff.rs) |
| Strict flat Liquify DTO decoding and bounded node construction | [`src/recipe_v1/ffi_adapter/liquify.rs`](src/recipe_v1/ffi_adapter/liquify.rs) |
| Condition-mask executability and opaque managed-raster gates between persistent Recipe values, the flat Qt DTO, verified application storage, and native render plans | [`src/recipe_v1/snapshot_decode.rs`](src/recipe_v1/snapshot_decode.rs), [`src/recipe_v1/ffi_adapter.rs`](src/recipe_v1/ffi_adapter.rs), [`src/recipe_v1/managed_raster_resolution.rs`](src/recipe_v1/managed_raster_resolution.rs), [`src/recipe_v1/compiler.rs`](src/recipe_v1/compiler.rs) |
| Shared Grade Node library, application, and desktop-session orchestration | [`src/shared_grade_library.rs`](src/shared_grade_library.rs), [`src/shared_grade_application.rs`](src/shared_grade_application.rs), [`src/session_shared_grade.rs`](src/session_shared_grade.rs) |
| Materialized shared-grade subscriptions, exact-instance conflict protection, bounded active-working discovery, and atomic source self-link publication | [`src/shared_grade_linking.rs`](src/shared_grade_linking.rs), [`shadow-catalog/recipe/shared_grade_links.rs`](../shadow-catalog/src/recipe/shared_grade_links.rs) |
| Recipe-exact raster export execution (including fail-closed AI RAW-foundation routing and provider-neutral RawFrame staging when the public decoder cannot develop the source), durable queueing, and source-stage RAW DNG publication that preserves the staged CFA mosaic and source calibration without applying the Recipe; isolated display JPEGs are never substituted for RAW export | [`src/export_service.rs`](src/export_service.rs), [`src/export_queue_service.rs`](src/export_queue_service.rs), [`src/raw_dng_export.rs`](src/raw_dng_export.rs), [`src/isolated_proxy/raw_frame_staging.rs`](src/isolated_proxy/raw_frame_staging.rs) |
| Queue-drain lifetime for Recipe-exact raster sharing and read-only lookahead of one eligible queued photo during the current file's encoding | [`src/export_queue_service/raster_run.rs`](src/export_queue_service/raster_run.rs) |
| Durable publication evidence, restart reconciliation, and retry of one frozen output | [`src/export_queue_service/publication.rs`](src/export_queue_service/publication.rs) |
| Cache ownership and explicit maintenance | [`src/cache_maintenance_service.rs`](src/cache_maintenance_service.rs) |
| Cross-responsibility facade contracts and responsibility-owned fixtures | [`src/tests/mod.rs`](src/tests/mod.rs), [`src/tests/fixtures/mod.rs`](src/tests/fixtures/mod.rs) |

The single-photo [external tool contract](../../docs/development/agent-edit-stdio.md) reuses
`session_edit_history` for exact transaction receipts and `export_queue_service` for explicit
immutable commit/representation selection. These paths do not infer the result from a later
movable working ref or define another Recipe format.

Add behavior to the module that owns its lifecycle and failure policy. Change `lib.rs` only when
the CXX contract, session composition, or a narrow delegation must change. A new independent
desktop workflow should begin in a responsibility-named service and be wired through the facade
after its contract is stable.

The interactive response is an ownership transaction, not a pixel-vector return. On a native
Metal warm session, `owned_response.rs` retains the opaque bridge owner and `response.rs` projects
only the validated storage kind, texture/device handles, row stride, pixel format, resource
identity, and optional paired mask view. Host materialization remains an explicit fallback method.
Settled output continues to publish encoded JPEG plus analysis; the native presentation descriptor
is transient and never enters Catalog or cache identity. The desktop's explicit
`PresentationCommit` policy uses the same settled renderer and identities, but completes the blob
and Catalog transaction before returning so the Precision-to-Library boundary cannot observe a
saved Recipe with an older visual. It remains worker-thread work and is not an interactive render
mode.

Recipe v1 keeps existing single Oklab-lightness and zero-minimum-chroma Oklch-hue masks on their
byte-stable, GPU-executable representation. The domain can also persist bounded `all`/`any`/`not`
condition expressions, chroma-qualified predicates, and a scale-explicit local-detail predicate.
The Qt condition editor preserves bounded expressions as domain JSON. Scalar expressions lower
through `shadow-bridge::adjustment::condition_mask` to a bounded postfix program shared by CPU and
resident Metal; condition thresholds always read the node input before its adjustments. The
local-detail predicate remains capability-gated until neighborhood execution is available.

The Recipe draft and flat Qt DTO expose the optional, photo-private Liquify structural node as one
enabled flag plus an ordered tagged Push/Reconstruct vector. Empty plus disabled is the canonical
absent node; every non-empty vector materializes exactly one validated `PhotoLiquifyNode`, and
Reconstruct is accepted only after prior Push deformation. Points retain original-image normalized
coordinates and pressure; radius, strength, hardness, and bypass round-trip exactly. Snapshot
encoding uses that editable projection directly, so clearing Liquify removes it even when a base
Recipe contained one, while unrelated Canvas and Grade Node edits preserve the decoded value.

The persistent soft-mask math is closed in `shadow-domain`'s condition-mask `reference` owner.
`all`, `any`, and `not` mean exact minimum, maximum, and `1 - x`; scalar ranges retain the quintic
smootherstep feather. Hue retains the current relative-chroma confidence curve and relative
half-width feather, while a nonzero absolute minimum-chroma gate has its own cubic feather. Local
detail uses a complete-render, edge-clamped `(2r + 1)²` Oklab-lightness box, fixed residual
normalization, and rational full-render scale with round-half-up radius conversion; tile dimensions
do not alter its footprint.

The independent editor's self-contained `.shdw` envelope, verified ZIP publication/reopen, source relocation, and durable semantic history belong to [`src/editable_document.rs`](src/editable_document.rs). The public [document contract](../../docs/development/editable-document.md) covers consumers and version boundaries.

## Test layout

Small private-invariant tests remain in their production service. The crate-local `src/tests/`
tree exercises contracts that need private access across the facade and is indexed by product
responsibility rather than by numbered test parts. Public behavior that does not need crate-private
access belongs in the package-level `tests/` directory. Each suite imports its production contract
and shared fixture owner directly; `src/tests/mod.rs` supplies no implicit test prelude. Grade Stack,
edit-session, feedback-evidence, and Review-comparison fixtures are indexed in
[`src/tests/fixtures/mod.rs`](src/tests/fixtures/mod.rs), with no generic support bucket.
Perceptual Color DTO validation lives in
[`src/tests/perceptual_color_contract.rs`](src/tests/perceptual_color_contract.rs), while Oklab
Color Warper DTO, persistence, and render-plan behavior lives in
[`src/tests/oklab_color_warper_contract.rs`](src/tests/oklab_color_warper_contract.rs).
[`src/tests/adjustment_contract.rs`](src/tests/adjustment_contract.rs) retains cross-family
Fine Edit round trips plus the independent basic, curve, LUT, and non-color validation contracts.

Run focused validation with build output outside the shared source worktree:

```sh
sh scripts/local_shared_workspace_guard.sh
CARGO_TARGET_DIR=/absolute/task-private/path cargo test -p shadow-desktop-bridge --lib
```

### Subject emphasis

`session_subject_emphasis` owns current-crop Qwen evidence and the bounded light/color policy.
It uses the existing typed description capability; keywords are suggestions requiring user
selection, not ranked assertions of photographic intent. `session_subject_mask` retains cancellable
input sessions, semantic grounding/SAM, immutable mask staging, and checked application.

One analysis materializes a display-sized JPEG from current edits; selection separately prepares
and reuses the original-space SAM JPEG. These explicit CPU image transfers leave reusable upstream
RAW/foundation state intact. Results are tied to the captured photo, source, Recipe and generation;
cancelled or superseded jobs cannot apply. There is no cross-session analysis cache. Accepted masks
use the existing native-resolution soft-mask renderer, with the same Recipe for preview, detail,
and export. Adjusting node strength invalidates only downstream grading; it performs no AI call,
RAW re-decode, or repeated mask creation. Fine hair/transparent-edge matting is outside this preview.

Photo-local paint lives in `recipe_v1::paint` (ordered render compilation) and
`recipe_v1::ffi_adapter::paint` (strict Qt projection). `GradeStackDraft` carries the complete
validated layer/stroke state; snapshot decode/encode preserves it independently of shared Grade
Nodes and Canvas. Paint is deliberately excluded from LUT export as a spatial operation, with an
explicit exclusion reason. Persisted Recipe identity includes the strokes, while warm source
identity remains independent of paint edits. Each stroke carries tip roundness/angle, diameter-relative
spacing, deterministic texture strength, and independent size/flow pressure flags through FFI and
render compilation. Missing fields preserve the legacy round-brush defaults; tool presets and
input smoothing are desktop preferences rather than recipe-wide mutable settings.

`src/recipe_v1/rgb_tone_curves.rs` owns the optional four-channel RGB curve contract shared by
snapshot decoding and render compilation. Absent curves preserve the legacy graph; populated
curves retain one deterministic Grade-local slot and independent point sets.

`session_auto_start` owns exact transient candidate-mask rendering and strict-CAS starting-point
publication. Temporary render plans resolve staged raster bytes without promoting them or writing
Recipe/cache state; apply promotes every selected mask and publishes all nodes in one working-head
transaction. Stale proposals fail against the exact expected working head. Its adjacent tests compare
transient and durable native plans at different strengths and verify atomic/stale-head behavior.

`session_edit_history` uses exact working-head CAS for ordinary autosave and internal
full-draft publication. The desktop entry also carries the caller’s expected active Variant;
internal callers without an explicit Variant bind it at invocation. A stale head returns a conflict
without publishing a commit or replacing another editor's adjustments. Ordinary desktop autosave
keeps the unsaved draft and surfaces its existing save-failure recovery; the caller must reconcile before retrying
against a newly observed head. A checked-out named Version remains the content parent, separately
from the expected movable working ref. Merely assigning a newer parent is not a content merge.
AI mask/completion apply carries the Variant captured by the UI and validates the existing
lease-bound Photo target before consuming the proposal. An empty expected Variant is rejected;
publication repeats the Variant/head CAS in the Catalog transaction. These checks do not prove
freshness of replaced source bytes or another representation of the same Photo.
AI mask/completion publication may already have consumed its proposal before the final CAS; a
stale proposal must be prepared again after reconciliation rather than replaying that token.

[`src/people_library_store/scan.rs`](src/people_library_store/scan.rs) stores completed input
identities for incremental analysis. It keeps no biometric vectors. Each completed batch is
published atomically with its people snapshot; cancellation keeps prior batches.
Analysis and visible people follow the same enabled-source boundary as the Library.
Hidden source memberships and authored names remain stored for a later relink.
Face-mask cancellation reuses the existing node-bound input and parsed-person cache. It only
changes request lifetime: no image render, extra host/device transfer, mask identity or
preview/detail/export semantics change. Late results remain rejected by the mask session.

[`people_library_store/portraits.rs`](src/people_library_store/portraits.rs) selects the clearest
remaining face after source filtering or corrections. Quality-rejected automatic discoveries remain
recoverable in storage; named and manually organized people remain visible. The core
[`people_analysis/quality.rs`](../shadow-core/src/people_analysis/quality.rs) screens tiny or
clearly detail-poor faces before identity inference. Its revision participates in incremental scan
identity so older results are reevaluated without clearing user organization.

## AI completion reconstruction boundary

New accepted repairs retain little-endian linear RGBA32F, with an explicit Recipe encoding flag;
legacy RGBA8 recipes preserve their original rendering. This recovers the known neutral display
transform approximately, not sensor RAW or clipped colour. Unmasked context bounds the ambiguous
white inverse; removed-object brightness is never copied into its replacement.

An explicit generation reuses the prepared RAW source, renders the neutral upstream repair prefix,
materializes display RGB once for the model consumer, and encodes only the selected crop as PNG.
There is no JPEG intermediate, analysis, or durable gallery-preview write at this boundary.
Candidates retain exact input/source and original provider provenance in a bounded session cache;
Refresh bypasses reuse. Accepted content-addressed bytes are independent durable Recipe resources.
Ordinary grading reuses the accepted patch and existing warm source: the recomputation frontier is
the changed grade suffix, with no model call. Patch admission/upload is a side-resource boundary;
new source development changes the generation input but never automatically regenerates accepted
content. New repairs persist their generation-time camera colour basis and Foundation settings.
For matrix-only RAW colour routes, the bridge binds `current_basis * inverse(accepted_basis)` as
nine render-only scalars; neither accepted bytes nor model output are rewritten. Returning to the
same source basis is exact identity. CFA white balance, DCP and Foundation source preparation keep
their existing algorithms and reuse/cancellation rules. This is approximate transport of generated
RGB, not sensor highlight/texture reconstruction. Nonlinear DCP has no admitted matrix basis;
changes to that source or to effective denoise/optics surface a quiet region review message.

The recomputation frontier remains RAW rebinding and its suffix; ordinary Grade edits reuse the
same source and accepted side resources. No extra source render, decoder open, inference or
GPU-to-host readback is added. Native CPU/Metal sampling applies the same 3x3 response; the GPU
adds 36 bytes per patch within the existing 64 MiB side-resource limit (a changed shared buffer
still follows the existing upload policy). Preview, full-resolution detail, export and curve input
sampling use the immutable source receipt for the binding. Pending work retains existing
latest-revision publication and cancellation. Legacy repairs preserve their original rendering and
can opt into automatic matching by explicitly regenerating once. Latest-generation cancellation still owns publication. CPU, Metal, detail and export share
the same linear patch, premultiplied interpolation and strict erased-texel gate.
