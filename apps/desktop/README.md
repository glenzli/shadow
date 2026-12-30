# Shadow desktop

`src/secure_secret_store.*` owns local credential persistence;
`src/secure_secret_store_windows.*` applies exact Windows file ownership and protected ACLs.

`src/desktop_smoke/ai_library.*` owns opt-in real Runtime acceptance through the packaged People,
semantic-search, classification and image-understanding controllers. Its portrait input, private
profile and CTest registration are owned by `tests/ai_library_runtime_integration.py` and
`cmake/ShadowDesktopAiRuntimeTests.cmake`; models and credentials remain externally managed.
`src/ai_runtime_smoke/` owns the corresponding real-model editor acceptance: subject/refined,
semantic and face masks, Completion, and RAW Foundation. Its shared session boundary verifies
real-window input, exact undo/redo, and export; model workflows stay in their named sources.
`tests/ai_editor_runtime_integration.py` owns isolated inputs, source digests and export receipts.
The Windows Cargo boundary in `cmake/build_windows_rust_bridge.cmake` records the current
build-script artifact for `cmake/sync_cxxbridge_headers.cmake`, preserving the exact ABI headers
when several SDK or feature configurations coexist in the task's private build directory.
`src/pipeline_run_controller.*` keeps independent-editor photo navigation locked during AI
authoring while the current canvas and inspector remain interactive for points, Apply and Cancel.
This admission distinction reuses the current preview and proposal; it adds no render invalidation,
host/device transfer, cache identity, or export behavior.

## Storage profiles

[`src/storage_profile.*`](src/storage_profile.hpp) owns startup selection, immutable profile identity,
per-process-owner locking and one-time legacy preference preservation. The existing application-data
directory is the Daily Library; Debug builds default to its separate `-debug` sibling. `--profile
daily` opens existing daily data, `--profile debug` selects the debug library, and `--profile-root
/absolute/path` opens a separate custom library. The existing `SHADOW_DESKTOP_DATA_ROOT` override
remains supported, but ambiguous selections and overlapping daily/profile directories fail closed.

Each process owns one profile until exit. Catalog, derived rasters, people, remote mirrors,
cache, preferences, brush presets, and resumable jobs all use its resolved root. Daily enrollment
preserves existing Catalog and attachment bytes in place and copies legacy preferences and brush
presets without deleting their originals; existing profile-local settings win. Debug/custom profiles
never import daily settings. Only the read-only Infer Runtime service identity is shared; all
request state, checkpoints and generated artifacts remain local to the selected profile.

The independent Shadow Server uses the same profile selection and defaults. Desktop and Server
can coexist in one profile because they own separate Catalogs, preference files and lifetime locks;
profile enrollment is serialized. Daily Server preferences are preserved once from their legacy
native store into `server-manager.ini`, independently of desktop preference preservation.

`storage_profile_registry.*` owns bounded recent locations and separate normal/Debug launch choices;
the bootstrap registry lives outside the libraries and contains no Catalog, edit, settings or job data.
`storage_profile_controller.*` projects names, locations and management actions into
`StorageProfilesDialog.qml`, reachable from the title bar or Settings → Libraries. Display-name
changes preserve the profile UUID and directory. New libraries start empty; opening an existing
library checks its marker, identity and writer lock. A missing or replaced remembered library opens
the explicit recovery chooser in `storage_profile_startup.*`, without recreating it or falling back.
Debug remembers only independent libraries; an intentional Daily open does not replace that choice.

`storage_profile_switch.*` owns the two-process restart handshake. The management controller freezes
background admission, checkpoints resumable classification/export work, waits for other current
operations and uses the existing editor close-save contract. The target must load its services and
packaged window, then acknowledge activation before the old process releases its lock. Save or target
startup failure retains the old session. Export pause stops between atomic photo publications and
leaves queued items for that library's next recovery drain. Original bytes, Recipe meaning and render
cache identities are unchanged; existing close-time preview cancellation is the only render boundary,
with no new host/device transfers or recomputation path.

Changing profiles requires a new process. Close older Shadow builds before first opening Daily
with the profile-aware build, since older executables do not participate in the profile lock.

`storage_profile_archive.*` owns the cancellable native worker for **Back Up**, **Verify Backup**,
**Restore Backup**, and **Test Copy** in the Libraries dialog. Its Qt-free storage contract lives in
[`storage_profile_archive`](../../crates/shadow-desktop-bridge/src/storage_profile_archive.rs).
Backup first pauses background admission, waits for current operations, saves edits and flushes
preferences. Library sharing must be stopped; the independent Server writer and enrollment are
locked during the consistency cut. Each SQLite database is snapshotted including committed WAL,
then checked for integrity; every retained file has a bounded streaming SHA-256 verification.
File modification times are recorded and restored, preserving source fingerprints for owned
materialized originals even if a backup's filesystem timestamps change. Nested directories are
synchronized before the completion marker. An immutable `Shadow-Backup-*` directory contains
`shadow-library-backup.json` and `payload/`.
Existing destinations are never replaced, and incomplete private directories are removed on failure
or cancellation. Interrupted processes may leave an incomplete directory, which has no valid
completion marker and cannot be opened as a library or accepted as a backup.

Backups retain Catalogs, immutable edit history, derived masks/rasters, LUTs, local people data,
preferences and cache resources (including authored AI Foundation artifacts), excluding process
locks and SQLite sidecars. They reference external original photos without copying them; those
photos need a separate backup. Backups can contain saved local credentials and should be stored
with the same access restrictions as the source library. No encryption or automatic schedule is
implied. Symlinks and unsupported/newer archive or Catalog formats fail before restoration.

Restore verifies the entire archive and creates a new custom library with a fresh UUID. Test Copy
uses the same verified snapshot and restore path. Both preserve the old library, immutable Recipes
and completed history, relocate profile-owned materialized-original locations, retire unfinished
export/import work, turn off automatic AI and sharing admission, and omit inherited sharing/remote
credentials. Cache and attachments are physically independent. Creating them adds a recent location
without switching the current library or either launch choice; select the result to open it. The
startup recovery chooser also offers Restore Backup when the remembered library is unavailable.
The archive format currently restores on the original operating-system path platform.

Managed LUT execution and editable projection resolve the active library's `lut-store/<SHA-256>.cube`
and verify its bytes rather than reopening a historical profile path. Saved Recipe bytes and digests
stay unchanged. This is resource-location persistence policy: existing warm CFA/Foundation/input,
grade recomputation frontier, CPU/device transfers and revision cancellation remain unchanged, and
preview/detail/export consume the same verified LUT document under their existing quality policies.

The first macOS Review slice is a native Qt Quick application backed by the existing Rust and C++ core:

```text
startup Catalog page / Add Folder / QML Review grid
  → ReviewController (Qt facade + cross-workflow admission)
  → ReviewImportCoordinator / ReviewLibraryQueryCoordinator
  → shadow-desktop-bridge (long-lived CXX session)
  → shadow-core controlled scan / cancellable decode workers
  → shadow-catalog single writer
  → embedded preview or generated proxy cache
  → live keyset paging while import continues
  → bounded display-luma observation worker → dated Catalog summary

two signed exact-artifact handles / explicit outcome
  → compare-only request tickets → verified cache bytes
  → Qt decoded RGBA frame receipt → ReviewComparisonCoordinator evidence write
  → dated Catalog append-only Global feedback / forget fact

Pick / Reject / 0–5 rating command
  → full-state expected-head CAS → immutable human decision event
  → forward-only current projection → append-only inverse-event undo

remote Mac manifest / client-local proxy cache
  → ReviewRemoteLibraryCoordinator offline projection + background sync
  → remote curation mirror / verified resumable RAW materialization
  → normal local Catalog identity → Precision + local RecipePreview precedence
```

QML never opens SQLite, calls LibRaw, or interprets blob paths. The global local Library loads its existing first page at startup; Add Folder starts a separate import job and no longer clears already visible photos. The first page owns startup priority on the serialized Catalog boundary: aggregate count, facets, albums, keywords, source health, and shared Grade Nodes begin only after that page has been projected, so secondary navigation cannot delay visible photos. The Rust bridge returns bounded Review metadata pages using a stable path/representation cursor and exposes a generation-bound progress snapshot for Qt to poll. During import, each live refresh covers the loaded window: matching rows move or update, new rows insert, and already loaded identities remain available. Paging retains a continuation and coalesces overlapping keyset results while source metadata changes. The terminal refresh reconciles the same loaded window before accepting its final continuation. A `QQuickAsyncImageProvider` obtains the verified compressed visual and decodes to the requested display size when Qt needs it. [`src/review_visual_request.hpp`](src/review_visual_request.hpp) owns the image-URL protocol: signed immutable grid requests use a stable URL across Library generations, allowing Qt to reuse decoded images and textures when the ticket is unchanged; comparison requests retain their generation identity. Grid requests may finish while the Library advances generations, whereas decoded-frame-receipt comparison requests remain strictly current-generation-bound.

During import, [`JustifiedReviewLayoutModel`](src/justified_review_layout_model.hpp) keeps the
geometry of existing rows in the ungrouped gallery as previews fill their cards. New photos can
extend the grid, and the cards fit each complete image inside its provisional slot. A local card
with an available original shows a pending state while the scan prepares its first preview. The
same card keeps its displayed raster as a newer preview loads and clears it if the source
becomes unavailable. At completion, the gallery applies the final aspect ratios and restores
the current scroll anchor.
When newly catalogued photos push an on-screen row outside the ordered prefix, the same
streaming refresh looks up its missing preview by photo identity. This bounded lookup uses the
active Library filter and preserves the retained row order and the pagination cursor.
The empty Gallery and its secondary actions offer the same folder picker used in Library Management.
Gallery card lifetime follows the row's ordered photo and representation identities. Preview and
decision updates change card properties within the existing delegates and preserve pending image work.
[`ReviewModel`](src/review_model.hpp) publishes a first page in one insertion. A reconciliation
that would require many individual row moves uses one layout notification, remaps persistent
indexes by photo identity, then publishes exact role updates at their new rows.

[`ThumbnailProvider`](src/thumbnail_provider.hpp) owns the decoded browsing cache, with separate
workers for visible requests, bounded lookahead, and larger previews. The gallery supplies local
identities for the current window and up to two neighboring screens on each side. The filmstrip
supplies neighbors of the exact selection. The grid, filmstrip, and single-photo preview request
the same local compact size, a 128-logical-pixel long edge scaled for the display. The grid and
single-photo view upgrade to a larger raster after a pause. Qt uploads the visible display raster.
Precision, comparison receipts, and export use their dedicated source routes.

[`CullingBurst`](src/desktop_smoke/culling_burst.cpp) times compact readiness and keyboard input
during import. With `SHADOW_DESKTOP_EXISTING_LIBRARY_CULLING_SMOKE` it also samples first visits
and returns in an already populated test Catalog, with the embedded and generated preview counts
reported separately.
The [bulk-import smoke](src/desktop_smoke/bulk_import.cpp) records import progress, visible card
sources, compact readiness, and the next synchronized frame queued for presentation. Opt in to
`SHADOW_DESKTOP_IMPORT_PHASE_TIMING` to correlate a bounded set of compact requests with
their provider read and decode timings.

## Keyboard shortcuts

Settings → Keyboard shortcuts shows the Review, comparison, and Precision commands that can
be reassigned. In Review and comparison, L toggles Like on the current photo. Pick, reject, unflag,
and ratings keep their original default keys. Conflicts are checked in overlapping workspaces.
Text entry and modal settings take focus before photo commands.

[`src/shortcut_preferences.*`](src/shortcut_preferences.hpp) owns the command defaults,
scope checks, and per-profile overrides. [`qml/ReviewDecisionShortcuts.qml`](qml/ReviewDecisionShortcuts.qml)
keeps the binding and repeat policy common to Library selection and comparison; each view decides
which ready photo to update.

## Copying adjustments between photos

[`adjustment_transfer_controller.*`](src/adjustment_transfer_controller.hpp) owns the profile-local
clipboard, frozen destination queue, visible-photo priority, cancellation, failed-photo retry and
one-batch undo receipts. [`adjustment_transfer_operations.*`](src/adjustment_transfer_operations.hpp)
validates the complete copied nodes and prepares each target on a worker. Semantic masks use the
existing Recipe import inference lifecycle; each target is committed only after every mask succeeds.
Spatial masks require explicit normalized-position copying. Cropping, RAW development and Foundation
remain specific to the target. Repeated application of the same clipboard uses acknowledged heads
to avoid duplicates, and changed targets retain their newer edits.
The style selection starts with portable unmasked adjustments. **Match exposure and white balance
to this photo** also freezes the reference lighting for the clipboard, with or without style nodes.
[`adjustment_reference_light.*`](src/adjustment_reference_light.hpp) measures display midtones with
global exposure and compares the reference's effective RAW white balance to its own sampled neutral.
Each target uses its own retained CFA neutral to interpret the reference's relative color offset.
The results show whether a correction was applied, unnecessary, or limited by the available
midtone, neutral, or highlight evidence. These bounded estimates are best suited to related scenes.

[`edit_adjustment_transfer.cpp`](src/edit_adjustment_transfer.cpp) reserves the editor only during
the final metadata transaction, then accepts the committed stack through the existing grade-history
and preview path. Warm RAW/Foundation input remains reusable; copied grades invalidate from the
first appended node. Unopened destinations publish a 1024-pixel Gallery preview through the existing
warm renderer and durable cache boundary after the metadata reservation is released. Only one
background preview runs at a time; foreground rendering preempts it, and cancellation preserves
acknowledged edits. Existing inference and rendering own their bounded input/output transfers; this
controller introduces no separate pixel pipeline. Preview, detail and export consume the same
persisted nodes and target-specific masks through their existing quality policies.
Reference analysis renders transient 1024-pixel display JPEGs for host metering. It reuses the
retained CFA and source development for each photo. A white-balance trial changes only the exact
RAW rebind and downstream preview suffix. Exposure trials reuse that rebound input. Each preview
has a cancellable token. The commit validates the working head and active Variant, and a style
append also verifies the destination representation's registered fingerprint.
The measurement JPEGs have no durable cache identity. Committed results use the normal Recipe
identity and the same RAW balance and exposure values for preview, detail, and export.

[`adjustment_transfer_selection.*`](src/adjustment_transfer_selection.hpp) owns the frozen-source
inventory of modified settings and the exact selected-field projection. `ReviewPhotoContextMenu.qml`
provides the same independent style-copy/paste entry for grid and filmstrip photos;
`AdjustmentTransferDialog.qml` owns node/item choices and the nonmodal result list.
`AdjustmentTransferBar.qml` presents clipboard actions and transfer activity in relevant workspaces.
`grade_node_display_label.hpp` shares the localized projection of product-generated node names
between the node list and copy choices without rewriting stored or user-authored labels.

The opt-in [reference delivery smoke](src/desktop_smoke/reference_delivery.cpp) uses the packaged
window, Review decisions, Precision editor, reference clipboard, and Export preset controls.
Set `SHADOW_DESKTOP_SMOKE_TEST=1` and `SHADOW_DESKTOP_REFERENCE_DELIVERY_DIR` to an existing,
empty output directory. Open an isolated profile with `SHADOW_DESKTOP_SCAN_FOLDER` containing a
`00-` reference, a `90-` rejected photo, and two or more targets. The receipt reports committed
decisions, lighting outcomes, JPEG/PNG dimensions, and wall-clock phase timings.
`SHADOW_DESKTOP_REFERENCE_LIGHT_ONLY=1` exercises an unedited reference, light-only apply, batch
undo and reapplication before delivery.

## Reference looks

[Reference Look](qml/ReferenceLookDialog.qml) uses the Precision footer and owns a disposable
before/after audition. [Look estimation](src/reference_look.cpp) normalizes tagged reference
images, meters relative color across supported neutral tonal samples, and produces an
ordinary global Grade Node. The [editor owner](src/edit_reference_look_controller.cpp) binds
the audition to the target and applies one working-history transition. Strength changes
reuse the warm input via the existing transient renderer. The
[style library](src/reference_look_library.cpp) stores portable adjustments in the open
StorageProfile and gives each application a fresh node identity.

## Shared node links

[`shared_grade_link_controller.*`](src/shared_grade_link_controller.hpp) and
[`shared_grade_link_operations.*`](src/shared_grade_link_operations.hpp) own explicit shared
publication, bounded destination updates, cancellation and recovery. The Rust
[`shared_grade_linking`](../../crates/shadow-desktop-bridge/src/shared_grade_linking.rs) owner
publishes the source link and shared revision together and checks each destination's working
head, active Variant, source and exact node instances before updating it.

Following is persistent scheduling intent. Each Recipe still pins and materializes its exact
shared graph, so history and export reproduce that snapshot. Strength, enabled state, masks and
unrelated edits remain specific to each photo. A locally changed shared graph needs explicit
publication or unlinking; background propagation preserves it. Inactive Variants retain their
snapshot and link intent until they are active and explicitly synchronized. Unlinking keeps the
current graph as an independent node. Ordinary adjustment copying remains independent.
The local-change hint compares the node with its own pinned revision, including after the shared
head advances. It is read-only presentation data and does not invalidate the edit or render identity.

Linked grade updates reuse the existing warm source and recompute from the affected grade onwards.
The existing renderer owns side-resource transfers and the final Gallery preview publication;
the link queue adds no pixel transport or alternate preview/detail/export algorithm.

## AI conversation

Open the **AI conversation** icon in the title bar. Prepare a virtual photo set from a selection, the current
filtered library, an imported folder, or the current album. A new set saves as a Library
album. Authorize its current local photos separately. Shadow uses the signed-in Codex CLI
and shares small previews with metadata removed. The grant keeps the same membership as you
browse. It expires after 15 minutes, when you close the conversation, or when you withdraw access.

In chat you can ask the AI to compare previews, propose flags and star ratings, or gather a
shortlist into a result album. The review dialog shows the result album, other marks, and the
full draft. Applying the batch saves the flags, ratings, and album together and offers a direct
link to the result album in Review. If you change a flag or rating after the AI drafts a mark,
the review shows your current decision and the outdated proposal. Remove the outdated marks,
then confirm any remaining changes and the result album. The draft's album membership stays
available for review. While the photo set is still authorized, **Undo last AI batch** opens a
confirmation for the most recently saved batch. Undo restores its previous flags and ratings
and removes its result album in one transaction. If a decision or the album has changed since
saving, Shadow keeps the batch and explains the conflict. The composer counts unviewed photos
and unavailable previews separately. **Review remaining** and **Retry previews** continue the same chat with just the
corresponding photos from its grant. Photo aliases stay stable, and earlier proposed marks and
album members remain in the combined draft for review. You can also try an exposure, contrast,
and saturation adjustment layer. An accepted grade saves a named Recipe version.

[`PhotoConversation.qml`](qml/PhotoConversation.qml) owns the transcript and composer. Its
scope and review dialogs own their respective confirmation steps.
[`codex_photo_workset.*`](src/codex_photo_workset.hpp) owns local set preparation and contact
sheets. [`codex_photo_coverage.hpp`](src/codex_photo_coverage.hpp) owns grant coverage and frozen
follow-up pagination. [`codex_photo_session.*`](src/codex_photo_session.hpp) owns process and protocol
isolation. [`codex_photo_assistant.*`](src/codex_photo_assistant.hpp) coordinates consent,
preview delivery, and confirmation. Shadow verifies session isolation before sharing previews.

## Single-photo external edit tools

[`edit_tool_protocol.*`](src/edit_tool_protocol.hpp), [`edit_tool_stdio.*`](src/edit_tool_stdio.hpp),
and [`edit_tool_controller.*`](src/edit_tool_controller.hpp) own the bounded process protocol,
transport, and same-owner snapshot/proposal lifecycle. Optional `render_current` observes the captured
saved stack through the same bounded render/cancel/publication owner without consuming a reviewed
proposal or adding history. Its artifact is separate from external-stage completion; all tool output
paths respect the stage return/result reservation. Bounded exposure/contrast/saturation
compositions share one preview, CAS publication and Undo entry, with activity projected through the
existing editor status owner. Terminal failures remain visible through ordinary status refreshes;
unchanged snapshot observation and failed/cancelled replacement preserve the reviewed proposal under
the same identity guards. The [wire contract and invocation](../../docs/development/agent-edit-stdio.md)
define its explicit independent-session scope. Existing Recipe CAS, Undo, transient preview and
durable export remain with their original owners; opt-in UI acceptance is in
[`edit_tool_ui_smoke.*`](src/edit_tool_ui_smoke.hpp), separately from the formal entry.

## External material edit stage

[`external_edit_contract.*`](src/external_edit_contract.hpp) owns the strict single-material
request, bounded SHA-256 input snapshot and terminal receipt projection. The existing
`PipelineRunController` owns admission/save/export/return; `EditController` remains the shared human
and AI draft owner. `complete` joins this lifecycle, with result publication before stdio drain.
The durable export owner supplies frozen Recipe/representation identities and hashes the same
staging artifact before exclusive publication. The [wire contract](../../docs/development/external-edit-stage.md)
defines the supported PNG materialization and the caller-owned Candidate/Accept boundary.

## HDR and panorama composition

Select 2–12 photos in Review, then use **Merge → HDR merge / Panorama merge**. Remote originals
use the existing verified download preparation before opening the composition dialog. The selected
2048/4096-pixel long edge applies to each input; this first implementation does not claim native
full-resolution composition. Originals and their existing recipes are read-only inputs; recipes
are not baked into the composite.

- HDR accepts RAW exposure brackets from one camera, with matching dimensions, aperture, ISO and
  white balance. It uses the existing owned RAW developer and sensor-clipping evidence, without
  optional creative DCP tables/curves. Translation alignment, exposure normalization, shared RGB
  fusion weights and reference-based ghost rejection preserve scene-linear headroom. Rotation,
  optical-flow deghosting and JPEG response-curve calibration are not implemented.
- Panorama accepts supported RAW and raster sources. OpenCV estimates camera rotations, followed
  by spherical projection of linear RGB, scalar overlap exposure compensation, feather blending
  and a largest fully covered rectangular crop. Every selected image must join. Close foreground
  parallax, moving subjects and large exposure differences can still leave seams; there is no
  graph-cut/multiband or content-aware border fill.
- Review the preview, then **Save and import** to create a separate 32-bit float linear-sRGB TIFF
  with ICC profile and embedded source hashes/development provenance. Saving never replaces an
  existing file. Only the saved file is scanned through normal Library import; the composite can be
  opened in Precision without clipping its float headroom at the decoder boundary.

[`src/composition_controller.*`](src/composition_controller.hpp) owns process lifecycle, progress,
cancellation and atomic no-replace publication. [`src/composition/`](src/composition/) owns the
isolated decoder/fusion worker and algorithms; Qt never runs registration in its event loop. The
worker bounds retained input and output pixels to 64 Mi each and rejects excess before fusion.
Cancellation terminates the worker and discards private staging; save cancellation is honored
until the atomic destination creation. A completed save remains a completed save.

The desktop build needs OpenCV (4 or 5, core/imgproc/photo/stitching) and libtiff. The packaged
`shadow-photo-composition-worker` is a required canonical-debug input with its own verified digest.
`shadow-desktop-photo-composition` covers linear HDR color/headroom, translated alignment,
rotational panorama, float TIFF edit rebinding, worker errors/cancellation and non-overwriting save.
Direct raster inspection and isolated RAW inspection publish the same outer inspector identity,
including the configured helper graph, so raster thumbnails pass the worker identity guard.
Initial preparation may use the existing RAW Metal route, but registration/fusion are CPU work.
After import, interactive adjustments reuse the normal warm editor source; only a new composition
reruns multi-photo registration. No new host/device transfer is added to ordinary RAW editing.

Shared confirmation surfaces use [`qml/ShadowDialog.qml`](qml/ShadowDialog.qml) for theme-aware
titles, spacing and standard action buttons; acceptance policy remains with each feature.

## Desktop source index

Bulk import uses the core's separate quick-preview and refinement pool. The current-source camera
JPEG is stored as a browsing preview when its long edge is at least 768 pixels, its short edge is
at least 320 pixels, and its encoded size is at most 8 MiB. The camera artifact has a separate
variant and sits behind Recipe previews and generated proxies. Smaller previews can remain
session-local until refinement provides a generated proxy. Opening Precision or exporting still
uses the authored Recipe and the selected source development pipeline.
The Library query coordinator refreshes the loaded window and retains its continuation during
import, while gallery and filmstrip paging remain available. Gallery layout updates retain the
visible photo anchor rather than restarting browsing at the first page.

Application startup is split from environment-driven automation:

- [`CMakeLists.txt`](CMakeLists.txt) owns desktop application assembly, packaged resources,
  and the final executable contract. AI model executors and model assets are not packaged here;
  the desktop is an Infer Runtime consumer.
  [`cmake/ShadowDesktopPlatformSources.cmake`](cmake/ShadowDesktopPlatformSources.cmake)
  is the single platform-source selector: the shared Qt application and QML tree remain common,
  while [`src/platform/macos/`](src/platform/macos/) owns AppKit/Metal presentation and
  [`src/platform/portable/`](src/platform/portable/) owns the host-materialization fallback.
  Future Windows presentation belongs in `src/platform/windows/`, selected through that same
  CMake owner rather than a second desktop application.
  [`assets/app-icon-source.png`](assets/app-icon-source.png) is the selected full-bleed application
  artwork, while [`assets/app-icon.icns`](assets/app-icon.icns) is its macOS resource generated by
  the local `icon-forge` pipeline with background removal disabled.
  Windows uses GUI application targets and
  [`cmake/ShadowDesktopWindowsResources.cmake`](cmake/ShadowDesktopWindowsResources.cmake) to
  generate a multi-size ICO in the build tree through [`tools/windows_icon.cpp`](tools/windows_icon.cpp)
  and embed the same artwork in the executable, window, and taskbar resources of both applications.
  [`cmake/ShadowDesktopTests.cmake`](cmake/ShadowDesktopTests.cmake) is the `BUILD_TESTING` index;
  it routes application/backend, settings/location, Precision, and Review registrations to their
  responsibility-named sibling modules. Adding or moving a focused native/QML test therefore
  changes its semantic test owner without deepening application composition. Every runnable
  source still maps to one target and one CTest registration; test properties stay beside that
  registration.
- [`src/main.cpp`](src/main.cpp) owns process startup, isolated RAW-helper policy, local Catalog
  recovery, service composition, QML loading, and the application run loop.
- [`src/pipeline_launch.*`](src/pipeline_launch.hpp) owns isolated-editor admission: direct
  `--isolate` file arguments and compatible versioned `--pipeline-edit` requests. It rejects
  duplicate outputs, result/output collisions and replacement of existing files, and publishes
  versioned results without overwriting a competing result.
  [`src/pipeline_runtime.cpp`](src/pipeline_runtime.cpp) composes the task-private Catalog,
  settings, cache, Precision and interchange controllers, without normal Library/Review/People
  controllers. [`src/pipeline_run_controller.*`](src/pipeline_run_controller.hpp) owns asynchronous
  input admission, per-photo selection, persistence before batch export, progress, cancellation,
  partial results and terminal publication. [`qml/PipelineEditor.qml`](qml/PipelineEditor.qml)
  owns the independent window; [`qml/PipelineExportDialog.qml`](qml/PipelineExportDialog.qml)
  owns interactive output choices. [`src/pipeline_smoke_harness.*`](src/pipeline_smoke_harness.hpp)
  drives opt-in packaged session acceptance, registered in `ShadowDesktopPipelineTests.cmake`.
  [`src/auto_start_smoke_harness.*`](src/auto_start_smoke_harness.hpp) owns disposable Auto
  preview, apply and undo/redo acceptance. The `shadow-desktop-pipeline-auto-start-identity`
  registration uses a synthetic ramp and `SHADOW_AUTO_START_SMOKE_MEASURED_ONLY=1` to disable
  inference only in its temporary session; `SHADOW_AUTO_START_SMOKE_VARIANT=1` additionally
  checks same-head Variant retirement, including its pending preview timer, before applying a fresh
  suggestion. These are acceptance
  hooks, not the external agent editing protocol. With `BUILD_TESTING=ON`, adding
  `SHADOW_AUTO_START_SMOKE_UI=1` exercises the actual packaged Auto, compare, apply and undo/redo controls through QtTest window pointer
  events and verifies that each press reaches its target. [`src/auto_start_ui_smoke.*`](src/auto_start_ui_smoke.hpp) captures only that app
  window in an existing `SHADOW_AUTO_START_EVIDENCE_DIR`; it requests no OS accessibility
  permission and is inert in ordinary launches. The `shadow-desktop-pipeline-auto-start-ui`
  registration runs those controls offscreen with its own disposable capture directory;
  visible-window acceptance additionally uses the same hooks with the normal platform backend.
  [`src/rgb_curve_smoke_harness.*`](src/rgb_curve_smoke_harness.hpp) owns five-channel curve
  history, photo isolation, persisted checkout and export acceptance.
  [`src/direct_edit_smoke_harness.*`](src/direct_edit_smoke_harness.hpp) owns sampled curve gestures
  and dedicated Dodge/Burn history, cancellation, photo isolation and export acceptance.
  [`src/paint_smoke_harness.*`](src/paint_smoke_harness.hpp) owns the paint-specific
  undo, cancellation, photo isolation, persistence and export acceptance sequence.
  [`src/paint_interaction_smoke_harness.*`](src/paint_interaction_smoke_harness.hpp) exercises
  continuous input and preview cadence while a preceding autosave completes. Paint publishes
  inspector state at gesture boundaries; its one in-flight preview consumes the latest accumulated
  points without cancelling every frame. Release/cancel supersedes that preview immediately.
- [`src/people_analysis_controller.*`](src/people_analysis_controller.hpp) owns the explicit,
  authorization-gated anonymous-people analysis lifecycle: persisted local-summary loading, worker
  admission, safe failure presentation, conflict-safe group selection, durable merge delegation,
  stable local naming, durable correction undo, incremental scan continuation, localization, and explicit clear. It delegates model execution and
  the independently clearable People Store through `DesktopBackend`; only logical photo ids needed
  to browse and split a person or reject co-occurring-face merges enter Qt, while embeddings and face geometry remain in Rust.
- [`src/people_scope_controller.*`](src/people_scope_controller.hpp) projects global People groups
  into the current Review album and filters. It counts all matching Catalog photos on a worker,
  invalidates stale counts, and keeps person identity independent of the browsing scope.
- [`src/semantic_search_controller.*`](src/semantic_search_controller.hpp) owns manual,
  session-only natural-language search admission, safe failure presentation, and the bounded
  relative similarity projection. It also owns the selected-photo comparison request.
  [`src/review_filter_model.*`](src/review_filter_model.hpp) composes that ranking with existing
  Review filters and restores source order when it is cleared; vectors, prompts, paths, and model
  provenance never enter the Qt model.
- [`src/review_clustering_controller.*`](src/review_clustering_controller.hpp) owns the bounded
  scope snapshot, background candidate grouping, progress, pause/resume, cancellation, and
  session-only group projection.
- [`src/smart_category_controller.*`](src/smart_category_controller.hpp) owns configurable,
  overlapping smart-category definitions, checkpointed background classification, atomic
  membership publication, and category selection. It consumes the rebuildable SigLIP sidecar
  through `DesktopBackend`; vectors never enter Qt or the Catalog. Each bounded batch has a session-local cancellation token; pause, profile switch and shutdown cancel provider requests before waiting, leaving an incomplete page resumable.
- [`src/image_understanding_controller.*`](src/image_understanding_controller.hpp) owns the
  policy-gated Qwen background queue, resumable checkpoints, description and keyword proposal
  projection, and explicit closed-set classification review. It keeps model output as assistant
  evidence until automatic keyword policy or a user action accepts it; accepted classification
  suggestions re-enter the existing smart-category feedback and adaptation contract.
- [`src/justified_review_layout_model.*`](src/justified_review_layout_model.hpp) owns virtualized
  aspect-preserving photo rows plus ordered presentation sections. Section descriptors contain
  display labels and exact photo-representation membership only; filter and grouping-rule
  compilation stay upstream, and unassigned filtered photos are never silently discarded. Recomputed rows with unchanged ordered membership publish only changed roles, preserving delegates and decoded visuals during proxy upgrades; changed membership still takes the safe reset path.
  [`src/review_gallery_grouping_controller.*`](src/review_gallery_grouping_controller.hpp) is that
  upstream grouping owner. It composes an optional semantic-relevance outer section with selected
  stable dimensions, currently mutually exclusive year/month/week and an independent resolved
  locality label with country/display-name fallback. The dimension registry is
  presentation-generic so separate country/locality choices and People can be added as providers
  without moving grouping policy into layout or QML.
- [`src/review_diagnostics.hpp`](src/review_diagnostics.hpp) owns bounded Review timing and failure
  summaries across Library paging, layout, and thumbnail loading. Set
  `SHADOW_REVIEW_DIAGNOSTICS=1` before launch to collect phase counts, p95 bucket bounds, maxima,
  cache hits, stale pages, and failures. The existing `SHADOW_INTERACTIVE_TIMING` setting also
  enables these bounded Review summaries. It emits after the first 16 events, then at most once per
  2,048 events or 30 seconds of observed work, plus an orderly-exit remainder. Without the setting,
  timing collection is disabled while failures still receive rate-limited warnings. Summaries contain
  no photo identity, path, ticket, exception text, or image bytes. The first completed Library page
  is checkpointed so its measurements survive a later abnormal exit.
  [`src/review_diagnostic_log.hpp`](src/review_diagnostic_log.hpp) writes completed summaries and a
  session marker to `diagnostics/review.log` inside the application data directory. The prior file
  is retained as `review.previous.log`; each is capped at 256 KiB. Writes are flushed before the
  summary returns. Failure to write leaves console diagnostics available.
  [`tests/review_large_library_scale_test.cpp`](tests/review_large_library_scale_test.cpp)
  exercises model projection, ungrouped page append, month/place grouping, and grouped page append
  with synthetic metadata. CTest uses 10,000 rows; set `SHADOW_REVIEW_SCALE_PHOTOS=100000` for the
  explicit scale run. It reports elapsed phases and peak process RSS without photo payloads.
- [`qml/Main.qml`](qml/Main.qml) owns application-window composition, named workspace routing,
  theme projection, and the stable application-shell entry points used by child workspaces. Map
  is an application-level workspace beside Review, Precision, and People; Library Management
  remains a secondary route rather than consuming a top-level tab.
- [`qml/PeopleWorkspace.qml`](qml/PeopleWorkspace.qml) owns first-use consent, the manually
  triggered People workflow, local-only disclosure, analysis summary, bounded representative face
  crops, locally named selectable cards, reversible durable merge, and confirmed clear interaction. It
  does not imply naming or automatic background analysis.
- [`qml/ReviewGalleryToolbar.qml`](qml/ReviewGalleryToolbar.qml) owns the compact grid/filmstrip
  modes and batch controls inside Review. It does not route to Map; the application title bar owns
  that workspace transition.
  [`qml/SemanticSearchControl.qml`](qml/SemanticSearchControl.qml) owns the integrated
  natural-language field, its asynchronous waiting/error state, and the responsive handoff from a
  wide toolbar field to an anchored compact popup.
  [`qml/ReviewClusteringControl.qml`](qml/ReviewClusteringControl.qml) owns the selected/view/Manual
  Album grouping entry and its visible task controls.
  [`qml/ReviewGalleryGroupingControl.qml`](qml/ReviewGalleryGroupingControl.qml) renders the
  grouping controller's open dimension registry as one anchored menu and communicates active
  composite grouping without owning any photo-membership rules.
  [`qml/ReviewGallerySectionNavigator.qml`](qml/ReviewGallerySectionNavigator.qml) owns the
  transient scroll reveal, sampled index labels, drag preview, and concrete section jump gesture;
  it consumes layout row anchors and never reconstructs date, place, or future People semantics.
- [`qml/ShadowTitleBar.qml`](qml/ShadowTitleBar.qml) owns shared title-bar geometry, native-control
  spacing and window dragging for both Library and independent-editor windows. Both use expanded
  client-area chrome and the same macOS traffic-light alignment.
  [`qml/MainTitleBar.qml`](qml/MainTitleBar.qml) composes workspace navigation, edit save/undo state,
  settings entry, and the History Drawer trigger. It
  preserves the `Main` translation context; [`qml/HistoryDrawer.qml`](qml/HistoryDrawer.qml) owns
  the per-photo durable Recipe timeline, named-version creation and non-destructive checkout, plus
  the read-only Library commit/ref timeline.
- [`qml/MainStatusBar.qml`](qml/MainStatusBar.qml) composes the responsive bottom status surface
  and workspace status projection. [`qml/MainLibraryFilterBar.qml`](qml/MainLibraryFilterBar.qml)
  owns Library filter mutations and status-row alignment, while
  [`qml/LibraryAdvancedFilterPopup.qml`](qml/LibraryAdvancedFilterPopup.qml) owns the complete
  predicate editor. Gregorian capture-month and recurring Chinese lunar month/day/leap-month
  conditions remain explicit, composable calendar contracts; the desktop does not expose a
  generic regional-calendar abstraction.
  [`qml/MainLibrarySortMenu.qml`](qml/MainLibrarySortMenu.qml) owns the anchored Shadow-styled
  capture-date/file-name order menu,
  [`qml/MainPrecisionProxyStatus.qml`](qml/MainPrecisionProxyStatus.qml) owns read-only proxy
  state presentation. Every child uses the stable `Main` translation context explicitly.
- [`qml/ApplicationSettingsDialog.qml`](qml/ApplicationSettingsDialog.qml) is the single modal
  settings shell and section router. Its General, Library, AI, Storage, and Map panes remain
  separate QML owners so the shell does not accumulate domain behavior. The former compact menu
  and standalone cache-maintenance window no longer form alternate settings paths.
  [`qml/ShadowCheckBox.qml`](qml/ShadowCheckBox.qml) and
  [`qml/ShadowSwitch.qml`](qml/ShadowSwitch.qml) own the compact checkbox and toggle presentation
  used throughout the packaged desktop module; feature panes retain only their domain semantics.
  [`qml/ShadowTextField.qml`](qml/ShadowTextField.qml),
  [`qml/ShadowComboBox.qml`](qml/ShadowComboBox.qml), and the `ShadowMenu` / `ShadowMenuItem`
  pair own form and menu typography, focus, disabled and light/dark presentation. Inline numeric
  editors and composite search fields retain their own geometry. `Theme.qml` defines the shared
  type scale; micro text is reserved for plot coordinates and thumbnail badges. Monochrome SVG
  icons use white RGB with alpha coverage so `ShadowIcon` can tint them in both appearances.
  [`qml/ShadowAdjustmentSection.qml`](qml/ShadowAdjustmentSection.qml) owns collapsible inspector
  sections and their optional header-action slot; supplied actions keep behavior in the feature pane.
  [`qml/ReviewGalleryActionsMenu.qml`](qml/ReviewGalleryActionsMenu.qml) owns secondary gallery
  commands, while the toolbar prioritizes search, browsing, comparison, editing and export.
  Together with `Theme.qml` and the remaining `Shadow*` primitives they form the desktop's internal
  control library inside the packaged `Shadow.App` QML module. Keep feature-specific state and
  workflows outside these controls. A separate `Shadow.Controls` module is deferred until its
  packaging benefit outweighs the import and focused-test migration across existing consumers.
  [`qml/MetadataFieldSelectorRow.qml`](qml/MetadataFieldSelectorRow.qml) owns one metadata field's
  row interaction and consumes `ShadowCheckBox`; [`qml/MetadataWindow.qml`](qml/MetadataWindow.qml)
  owns field grouping and preference orchestration and creates field rows when the window is visible.
- [`src/ui_preferences.*`](src/ui_preferences.hpp) owns appearance, language, Library thumbnail,
  and EXIF-field presentation preferences. [`src/ai_preferences.*`](src/ai_preferences.hpp) owns
  admission policy for new Infer Runtime AI work, background image-understanding eligibility and keyword
  acceptance policy, plus the default strength of newly authored RAW-denoise nodes; model discovery,
  queue checkpoints, proposals, and verification remain with their model/workflow owners.
  [`src/personal_profile.*`](src/personal_profile.hpp) is deliberately separate from application
  settings: it owns the device-local nickname, normalized avatar, and a bounded set of
  provider-independent living-place rules with optional inclusive month ranges.
  [`qml/PersonalProfileDialog.qml`](qml/PersonalProfileDialog.qml) edits that context from the
  title-bar avatar without adding an account or upload path;
  [`qml/PersonalLivingPlacesEditor.qml`](qml/PersonalLivingPlacesEditor.qml) owns the multi-place
  period interaction rather than growing the dialog into another state-machine hub.
  [`src/personal_location_search.*`](src/personal_location_search.hpp) independently owns bounded,
  asynchronous search over the packaged offline city index, including rapid-query coalescing and
  stale-result rejection. [`qml/PersonalLocationSearchField.qml`](qml/PersonalLocationSearchField.qml)
  combines that manual search with optional Library-derived shortcuts; only an explicitly selected
  canonical locality identity reaches the profile owner.
  [`src/cache_preferences.*`](src/cache_preferences.hpp) owns the persistent soft disk-cache target
  and permission for automatic safe reclamation. [`src/cache_maintenance_controller.*`](src/cache_maintenance_controller.hpp)
  may enforce that target only through the Catalog-proven unused-preview sweep: live, unknown,
  recently protected, and AI RAW foundation data may keep actual use above the requested target.
- [`src/map_provider_preferences.*`](src/map_provider_preferences.hpp) owns optional external
  map-service permissions, the persisted `auto`/Google/AMap/`none` Library basemap policy,
  the shared road/satellite style, and the native-only Google/AMap credential lifecycle. `auto` is not
  an effective provider identity: it delegates one sticky map-context choice to the Web map
  controller. With no eligible credential the controller publishes no effective provider; a
  transient credential-store failure does not erase the user's persisted policy.
  [`src/secure_secret_store.*`](src/secure_secret_store.hpp) is the narrow local credential
  boundary: production stores each credential family in a user-private Shadow file and isolated
  smoke sessions use volatile memory. It never calls a platform credential prompt.
  [`qml/MapProviderSettingsPane.qml`](qml/MapProviderSettingsPane.qml) may save or remove
  a key and edit non-secret permissions inside the application settings shell, but it has no
  key-read property. [`qml/MapProviderSettingsDialog.qml`](qml/MapProviderSettingsDialog.qml) is a
  thin compatibility wrapper for focused component loading rather than a second policy owner.
- [`src/review_remote_library_coordinator.*`](src/review_remote_library_coordinator.hpp) owns the
  complete desktop remote-Library lifecycle: multi-mirror loading, per-connection local-token routing,
  local-first startup projection followed by a live progressive reachability/synchronization check,
  page-wise background manifest synchronization with independent preview progress, remote curation
  persistence, and verified on-demand
  original materialization for editing or export. Materialization refreshes provider-neutral
  metadata from the verified local source when inspection is available; inspection failure keeps
  the verified original usable and retains manifest metadata with a diagnostic. Connection
  presentation distinguishes mirrored thumbnails, resident originals, configuration, and current
  reachability. Precision receives an edit-scoped metadata snapshot keyed to the materialized local
  representation, so later Review selection changes cannot replace the active photo's capture data.
  [`src/remote_library_connection_store.*`](src/remote_library_connection_store.hpp)
  owns ordered stable connection identities and migration from the former singleton setting;
  secrets never enter that registry. [`src/review_controller_remote_library.cpp`](src/review_controller_remote_library.cpp)
  is the thin QML facade routing owner. [`qml/LibraryRemoteConnectionsPane.qml`](qml/LibraryRemoteConnectionsPane.qml)
  presents only configured remote Libraries inside Library Management; local folders remain
  individually visible under source health instead of being duplicated as a synthetic local card. While
  [`qml/SettingsLibraryPane.qml`](qml/SettingsLibraryPane.qml) is limited to thumbnail, metadata,
  and photographic-resource preferences. Review cards display only client-local proxy paths.
  A verified downloaded original remains a remote-origin card with explicit cached residency and
  can reopen offline from that cache; materialization never silently reclassifies it as a local
  folder asset.
  Remote rows participate in locally mirrored curation filters. Albums, keywords, shared-node
  application, and metadata facets remain local-only; export resolves each remote target to an
  independently tracked local backing identity, materializing it first when necessary without
  changing the remote presentation identity.
- [`src/library_server_controller.*`](src/library_server_controller.hpp) owns the independent
  lifecycle for sharing this Mac's folders: durable configuration, user-private local authorization,
  asynchronous start/stop/rescan/cache-reset admission, and bounded
  status projection. [`src/library_server_controller_backend.cpp`](src/library_server_controller_backend.cpp)
  retains the full-session adapter contract without giving the normal photo application listener
  ownership; [`src/library_server_host.*`](src/library_server_host.hpp) and
  [`src/backend/library_server_projection.*`](src/backend/library_server_projection.hpp) form the
  lightweight shared boundary used by the dedicated process. [`src/server_manager/main.cpp`](src/server_manager/main.cpp)
  and [`qml/ServerManagerMain.qml`](qml/ServerManagerMain.qml) own standalone **Shadow Server.app**
  startup and window lifecycle. That shell alone presents
  [`qml/SettingsLibraryServerPane.qml`](qml/SettingsLibraryServerPane.qml) and owns the graphical
  listener lifetime, so launching the normal Shadow photo application cannot auto-start a competing
  server. Provider discovery, scanning, listener threads, and root/original-download enforcement
  stay in `shadow-desktop-bridge`; the server process does not initialize the photo-editing backend.
- [`src/map/library_web_map_controller.*`](src/map/library_web_map_controller.hpp) owns the unified
  Google/AMap interactive map document, provider credential injection, WGS84/GCJ-02 boundary,
  marker state, viewport events, placement events, sticky effective-provider selection, and
  WebView failure lifecycle. In automatic mode a new or explicitly navigated mainland-China
  context selects AMap when configured and an overseas
  context selects Google when configured;
  ordinary pan/zoom never changes providers. A manually selected provider never silently falls
  back, and unsupported mainland-only providers remain an explicit setup state. Credentials are
  injected directly into the private document and have no QML-readable property. The official
  provider SDK owns basemap attribution and networking; Shadow has no parallel Google Tile session,
  native tile cache, or raster-layer implementation. On macOS the WebView is a native child view,
  so [`qml/LibraryWebMapSurface.qml`](qml/LibraryWebMapSurface.qml) materializes it only while an
  eligible provider is visible and no application modal owns the foreground; leaving Map or
  opening a modal destroys the native view before it can cover another QML surface. This
  responsibility was extracted rather than
  added to `LibraryMapView.qml` because provider document/runtime policy is a native cross-language
  boundary, while the view remains a product interaction composer.
- [`src/geonames_city_index.*`](src/geonames_city_index.hpp) owns the bounded, latitude-sorted
  offline country/administrative-area/city data contract, nearest-city query, and bounded
  token-based name search ranked by fit and population. The compact index
  is reproducibly derived by [`scripts/prepare_geonames_city_index.py`](../../scripts/prepare_geonames_city_index.py)
  from GeoNames `cities500`, country, and first-level administrative exports; it is loaded on first
  use off the UI thread and retained for later coordinates. [`src/geonames_library_reverse_geocoder.*`](src/geonames_library_reverse_geocoder.hpp)
  projects those matches into the provider-neutral place result, while
  [`src/library_reverse_geocoder_router.*`](src/library_reverse_geocoder_router.hpp) owns ordered,
  candidate-aware provider routing. Production admits AMap for supported mainland-China
  coordinates and Google elsewhere only after the corresponding explicit authorization, and keeps
  the local city index as the terminal fallback; an online failure continues to the next eligible
  provider. [`src/amap_library_reverse_geocoder.*`](src/amap_library_reverse_geocoder.hpp) owns the
  authorized AMap request, [`src/amap_web_service_protocol.*`](src/amap_web_service_protocol.hpp)
  owns its bounded response contract, and
  [`src/amap_coordinate_transform.*`](src/amap_coordinate_transform.hpp) isolates WGS84/GCJ-02
  conversion at that provider boundary so Catalog coordinates remain WGS84.
  [`src/default_library_reverse_geocoder.*`](src/default_library_reverse_geocoder.hpp)
  is the narrow production composition boundary. [`src/google_library_reverse_geocoder.*`](src/google_library_reverse_geocoder.hpp)
  separately owns the authorized Google Geocoding API request, bounded response parsing,
  cancellation, and safe diagnostics. It reuses the Shadow-local Maps Platform key and never
  starts merely because a key exists. No Google user sign-in is involved; the key's Cloud project
  must enable billing and the Geocoding API.
  [`src/review_library_place_resolution_coordinator.*`](src/review_library_place_resolution_coordinator.hpp)
  starts only after the first Library page is visible, keeps Catalog work off the UI thread,
  serializes provider calls, publishes retryable progress/failure state, and records only
  coordinate-still-current results. Structured places feed country/city facets and the selected
  photo's Location presentation without overwriting camera or user-authored metadata.
- [`qml/AutosaveFailureRecovery.qml`](qml/AutosaveFailureRecovery.qml) owns native-close
  interception plus the complete failed-save choice: retry, keep editing, discard only the
  in-memory draft and continue a queued photo open, or explicitly quit without saving.
- [`src/folder_scan_backend.cpp`](src/folder_scan_backend.cpp) owns folder-import admission,
  begin/scan/progress/cancel projection, cooperative cancellation, and terminal reporting while
  `DesktopBackend` preserves the stable compatibility methods. Its focused
  [`folder_scan_backend_contract_test.cpp`](tests/folder_scan_backend_contract_test.cpp) exercises
  cancellation and completion through the real desktop session.
- [`src/backend/edit_settings_projection.cpp`](src/backend/edit_settings_projection.cpp) owns the
  complete bidirectional Qt/CXX Grade Stack and edit-history wire mapping: optics, Grade Node
  identities and controls, masks, repair spots and strokes, geometry, versions, and all bounded
  vector-shape checks. `DesktopBackend` workflows consume this single projection instead of
  carrying their own field interpretation. Its
  [`backend_edit_settings_projection_test.cpp`](tests/backend_edit_settings_projection_test.cpp)
  verifies full-stack lossless round trips plus malformed vector rejection.
- [`src/desktop_smoke_harness.cpp`](src/desktop_smoke_harness.cpp) owns documented
  `SHADOW_DESKTOP_*` flag selection and shared scenario dispatch.
- [`src/desktop_smoke/bulk_import.cpp`](src/desktop_smoke/bulk_import.cpp) owns native import
  observations and the fixed four-page/four-photo workload. The external-profile runner and
  comparable-input checks live in [`benchmark_bulk_import.py`](../../scripts/benchmark_bulk_import.py).
- [`src/desktop_smoke/scenario_setup.cpp`](src/desktop_smoke/scenario_setup.cpp) owns first-photo,
  first-comparison, and first-decision readiness wiring.
- [`src/desktop_smoke/application_lifecycle.cpp`](src/desktop_smoke/application_lifecycle.cpp)
  owns normal close, dirty autosave close, and live language-switch acceptance.
- [`src/desktop_smoke/library_lifecycle.cpp`](src/desktop_smoke/library_lifecycle.cpp) owns import
  cancellation, progressive-grid visibility, persisted-Library reopen, and remote collection
  count/restoration acceptance, while
  [`src/desktop_smoke/review_mutations.cpp`](src/desktop_smoke/review_mutations.cpp) owns Review
  decision/comparison completion and undo/forget outcomes.
- [`src/desktop_smoke/edit_preview_session.cpp`](src/desktop_smoke/edit_preview_session.cpp)
  owns the first-photo Precision acceptance lifecycle: Review-row readiness, current preview and
  analysis, optional Before, optional complete level-zero viewport readback, deadline,
  diagnostics, and the unique process terminal.
- [`src/desktop_smoke/grade_stack_persistence.cpp`](src/desktop_smoke/grade_stack_persistence.cpp)
  owns the Grade Stack acceptance lifecycle from preview readiness through durable save,
  close/reopen verification, deadline, diagnostics, and process exit.

`desktop_backend.hpp` is the stable Qt/backend facade index. Its DTO contracts are owned by
[`src/backend/review_types.hpp`](src/backend/review_types.hpp),
[`src/backend/library_types.hpp`](src/backend/library_types.hpp),
[`src/backend/edit_types.hpp`](src/backend/edit_types.hpp), and
[`src/backend/cache_types.hpp`](src/backend/cache_types.hpp). Qwen queue, proposal, and review DTOs
live in [`src/backend/image_understanding_types.hpp`](src/backend/image_understanding_types.hpp),
while remote sharing DTOs live in
[`src/backend/remote_library_types.hpp`](src/backend/remote_library_types.hpp); follow the domain header before
changing a wire shape.

Its implementation follows the same navigation:

- [`src/desktop_backend.cpp`](src/desktop_backend.cpp) owns session composition, folder scan, and
  exact selected-photo inspection.
- [`src/desktop_backend_library.cpp`](src/desktop_backend_library.cpp) owns Library queries,
  facets, albums, source-health evidence, relinking, mutable Library organization, non-destructive
  capture/GPS corrections, batch capture-time and manual-coordinate preview/apply, GPX
  preview/apply projection, and the narrow read-only location-reference-folder projection.
  [`src/review_location_reference_coordinator.*`](src/review_location_reference_coordinator.hpp)
  owns asynchronous reference-folder indexing, refresh, removal, and its QML-facing state. It
  stores only capture-time/GPS anchor evidence; reference photos never become Library photos.
  [`src/review_location_completion_coordinator.*`](src/review_location_completion_coordinator.hpp)
  separately groups missing-location photos by time and combines only time-local, spatially
  consistent anchors into an explicit suggestion. It delegates every actual coordinate write to
  the existing preview/accept workflow.
- [`src/desktop_backend_review.cpp`](src/desktop_backend_review.cpp) owns Review visuals,
  comparison receipts, feedback, and explicit decision mutation.
- [`src/desktop_backend_edit.cpp`](src/desktop_backend_edit.cpp) owns Precision state, shared
  Grade Nodes, preview/detail rendering, and durable edit transitions.
  [`src/desktop_backend_ai_completion.cpp`](src/desktop_backend_ai_completion.cpp) is the narrow
  Qt/CXX projection for AI-completion source rendering, cancellable generation, proposal
  consumption, and accepted-patch mutation.
- [`src/desktop_backend_cache.cpp`](src/desktop_backend_cache.cpp) owns export-service access and
  conservative cache inventory/maintenance.
- [`src/desktop_backend_remote_library.cpp`](src/desktop_backend_remote_library.cpp) owns the
  bounded Qt/CXX projection for cached remote snapshots, synchronization, review-state mutation,
  verified local original materialization, and its bounded metadata/diagnostic result.
- [`src/desktop_backend_history.cpp`](src/desktop_backend_history.cpp) and
  [`src/backend/history_projection.*`](src/backend/history_projection.hpp) own the bounded CXX/Qt
  projection for per-photo Recipe history, Library-wide commits, refs, keyset cursors, and semantic
  diff counts. [`src/history_coordinator.*`](src/history_coordinator.hpp) owns lazy asynchronous
  loading, pagination, stale-photo rejection, and worker lifetime; [`src/history_model.*`](src/history_model.hpp)
  owns only the two read-only QML list projections.

`EditController` is the stable QObject/QML facade, with implementation grouped by responsibility:

- [`src/edit_controller.cpp`](src/edit_controller.cpp) owns the stable facade, session
  composition, property projection, and localization.
- [`src/edit_variant_controller.cpp`](src/edit_variant_controller.cpp) owns photo Variant
  projection and create/rename/switch/remove actions. The active Variant identity accompanies
  every save so a stale editor cannot publish into a newly selected Variant; all Variants share
  the photo's sources while retaining independent Recipe heads.
- [`src/edit_history_controller.cpp`](src/edit_history_controller.cpp) owns gesture coalescing,
  undo/redo, reset/revert, Grade Stack synchronization, and dirty/autosave transitions for the
  current editing session. [`src/edit_history_restore_projection.*`](src/edit_history_restore_projection.hpp)
  classifies restored node-list and local-mask changes and resolves selection after an inserted
  node is undone, keeping those UI notification invariants independently testable.
- [`src/edit_adjustment_controller.cpp`](src/edit_adjustment_controller.cpp) owns Grade Node
  adjustment presentation and mutation, LUT, Color Mixer/Warper, grading, and Selective Color.
- [`src/edit_adjustment_reset_controller.cpp`](src/edit_adjustment_reset_controller.cpp) owns
  atomic section-level neutralization so every panel-header reset is one undoable history entry.
- [`src/edit_fine_parameter_registry.*`](src/edit_fine_parameter_registry.hpp) is the single
  inventory for scalar fine-adjustment keys, backend fields, writable bounds, and validation
  labels. Paired defringe endpoints remain read-only here and Point Color ranges remain owned by
  their selected-range model.
- [`src/edit_point_color_controller.cpp`](src/edit_point_color_controller.cpp) owns the complete
  preview color-sampling lifecycle: Point Color selection/scope/picker state, bounded sample
  creation, white-balance picker projection, localized failures, and the selected-range model.
- [`src/edit_point_color_model.hpp`](src/edit_point_color_model.hpp) owns the canonical
  primary-plus-additional Point Color representation shared by adjustment and stack synchronization.
- [`src/edit_geometry_controller.cpp`](src/edit_geometry_controller.cpp) owns crop-tool state,
  crop bounds and aspect ratios, straighten, bounded vertical/horizontal perspective, rotation,
  flips, and geometry reset.
- [`src/edit_auto_geometry_controller.*`](src/edit_auto_geometry_controller.hpp) owns bounded
  asynchronous line analysis over the settled display preview, stale-result rejection, and the
  transient proposal-render/accept/cancel lifecycle. It never mutates the authoritative Grade
  Stack before a rendered proposal is explicitly accepted. Auto Geometry v1 requires an uncropped
  photo with neutral fine geometry so its preview and the crop-before-perspective renderer share
  one projective center; authored rotation and flips remain valid inputs.
- [`src/edit_grade_node_controller.cpp`](src/edit_grade_node_controller.cpp) owns Grade Node list
  presentation, selection, visibility/bypass state, collection actions, sharing, and node-level
  resets. Foundation, Grade, and fixed photo-node rows use the same eye affordance for this
  non-destructive visibility meaning; the AI panel's result-generation checkbox remains separate.
- [`src/edit_processing_stack_controller.cpp`](src/edit_processing_stack_controller.cpp) owns
  explicit add/remove and bypass transitions for optional fixed-order photo nodes. AI RAW Denoise
  and Canvas are absent from a new stack until added; they remain single-use, photo-private, and
  non-reorderable. Model execution stays in the RAW Foundation controller and authored framing
  stays in the geometry controller.
- [`src/edit_source_admission.*`](src/edit_source_admission.hpp) owns the final filesystem-only
  guard before a local original enters Precision. A disappeared path returns to the Library
  recovery flow and never becomes a misleading decoder failure.
- [`src/edit_mask_assignment_controller.cpp`](src/edit_mask_assignment_controller.cpp) owns the
  atomic choice between adding a typed component to the selected node mask and creating, masking,
  inserting, and selecting one new node. QML never chains those state mutations.
- [`src/edit_ai_mask_controller.*`](src/edit_ai_mask_controller.hpp) owns the complete subject-mask
  lifecycle: one node-bound input session, point refinement, transient current-photo people,
  composable visible-detail selection, provider-job cancellation, candidate presentation, and the
  separate apply transaction. One identity-checked rendered input is reused across refinements;
  face detection is reused for the session, and each parsed person is recomposed locally after its
  first analysis. Input, person thumbnails, and parsed labels are retired on apply, cancellation,
  or edit-context change. [`qml/PrecisionPeopleMaskSelector.qml`](qml/PrecisionPeopleMaskSelector.qml)
  owns the temporary person cards and multi-select detail list without creating another mask system.
- [`src/edit_ai_completion_controller.*`](src/edit_ai_completion_controller.hpp) owns the
  photo-local completion brush, local-execution authorization, cancellable proposal lifecycle,
  stale-context rejection, apply/retry transitions, and accepted-region presentation. Accepted
  rasters remain parameters of the fixed AI Completion node; QML does not create a parallel
  retouch or asset subsystem. [`qml/PrecisionAiCompletionTools.qml`](qml/PrecisionAiCompletionTools.qml)
  owns its bounded inspector actions; the packaged
  [`completion panel contract`](tests/precision_ai_completion_tools_contract_test.cpp) checks
  localized narrow layouts and pointer actions across authoring and candidate states.
- [`src/edit_local_mask_controller.cpp`](src/edit_local_mask_controller.cpp) owns local-mask
  component selection and presentation, in-session clipboard semantics, the enumerable
  scalar-parameter contract, geometry/condition validation, and brush strokes.
  [`src/edit_mask_component_mutation.hpp`](src/edit_mask_component_mutation.hpp) owns the bounded
  topology change for component removal; the controller surrounds it with one history/autosave
  transaction. Ordinary photo-local masks are not named or persisted as a separate reusable asset
  library.
- [`src/edit_mask_coverage_controller.cpp`](src/edit_mask_coverage_controller.cpp) owns the
  selected-node coverage request lifecycle: tool, photo, node, component/final-mask target, and
  mask invalidation; monotonic selection identity; exact preview pairing; and transient provider
  publication. Renderer-owned coverage samples and their generation contract live in
  [`src/edit_mask_coverage_contract.hpp`](src/edit_mask_coverage_contract.hpp).
- [`src/edit_foundation_controller.cpp`](src/edit_foundation_controller.cpp) owns the singleton,
  photo-local RAW Foundation white-balance authoring lifecycle, exact camera-neutral validation,
  history keys, and coalesced prepared-source preview scheduling. RAW temperature/tint changes the
  camera-domain development plan, so a drag is debounced instead of queueing repeated
  decode/demosaic work. It does not reuse the selected Grade Node's fast relative RGB
  white-balance controls.
- [`src/edit_raw_foundation_controller.*`](src/edit_raw_foundation_controller.hpp) owns the
  non-blocking AI RAW Denoise model probe, job polling, cancellation, stale-photo rejection,
  terminal retirement, source-noise advisory projection, and the fixed photo-local node's
  undoable bypass/strength transitions. The pure staged-Bayer estimator lives in
  `crates/shadow-desktop-bridge/src/raw_foundation_noise_assessment.rs`; it cancels planar scene
  gradients, reports confidence, and never admits or executes the model.
  [`src/edit_raw_foundation_state.*`](src/edit_raw_foundation_state.hpp) is its Qt-free generation
  state machine. Materialized artifacts remain rebuildable Rust-owned cache state: bypassing the
  node never deletes or serializes an artifact path, and strength changes never rerun the model.
  Infer Runtime owns RawNIND model installation and execution. An unavailable Infer Runtime
  capability is an explicit feature-unavailable state and never selects a fallback pixel route.
- [`src/edit_optics_controller.cpp`](src/edit_optics_controller.cpp) owns optical-correction state,
  automatic and manual profiles, residual controls, validation, history, and preview scheduling.
- [`src/edit_retouch_controller.cpp`](src/edit_retouch_controller.cpp) owns photo-level repair and
  clone picker state, continuous strokes, legacy spots, and source-offset editing for both Heal
  and Clone. [`src/edit_retouch_donor_selection.*`](src/edit_retouch_donor_selection.hpp) owns the
  deterministic, generation-matched preview analysis used to author an in-bounds donor into new
  Heal and Clone regions; later renders consume that stored offset without re-running analysis.
  [`src/edit_retouch_donor_preview.*`](src/edit_retouch_donor_preview.hpp) reads one matching
  displayed frame, including encoded settled previews. [`src/edit_retouch_sources.*`](src/edit_retouch_sources.hpp)
  owns cached candidate positions and three temporary source anchors for the current photo and
  framing. [`qml/PrecisionRetouchSourcePreview.qml`](qml/PrecisionRetouchSourcePreview.qml)
  samples the displayed texture for the pre-stroke donor overlay without per-pointer readback.
  [`src/edit_retouch_coordinates.*`](src/edit_retouch_coordinates.hpp) caches the renderer's
  integer Canvas crop/homography and prepared Liquify map. Authoring and source sampling map
  back to original coordinates; [`src/edit_retouch_projection.cpp`](src/edit_retouch_projection.cpp)
  maps persisted regions into the current viewport. Transformed handles use projected centrelines
  and local brush ellipses in `PrecisionRetouchProjectedHandle.qml`; only the selected region
  expands its whole path. Failed inversions hide the handle instead of inventing a location.
  This changes no existing Recipe coordinates or pixel execution. Pointer movement transfers no
  image data; structural changes invalidate this coordinate cache, and normal retouch edits retain it.
  Tone-only and texture-only repair keep their separation scale in each persisted region, with
  ordinary per-region opacity, source transforms, and atomic history; these are photographic
  retouch modes, not a general-purpose layer document.
- [`src/edit_paint_controller.*`](src/edit_paint_controller.hpp) owns photo-local finishing layers,
  bounded live paths, explicit preview color sampling, and one-stroke history/autosave checkpoints.
  [`src/paint_brush_presets.*`](src/paint_brush_presets.hpp) owns six photographic presets,
  twelve named custom brushes, and persistent A/B tool slots in `paint-brushes.ini`. These contain
  tool settings only; applying a preset never rewrites existing strokes. A different blend starts
  a new layer on the next stroke. [`src/paint_stroke_input.*`](src/paint_stroke_input.hpp) captures
  mouse and tablet input, consumes tablet events before synthesized mouse delivery, retains real
  pressure/eraser identity, and cancels on window deactivation or disabled input.
  [`qml/PrecisionPaintTools.qml`](qml/PrecisionPaintTools.qml) keeps presets, size, flow, hardness
  and opacity visible; [`qml/PrecisionPaintBrushSettings.qml`](qml/PrecisionPaintBrushSettings.qml)
  holds optional tip/dynamics controls. [`qml/PrecisionPaintOverlay.qml`](qml/PrecisionPaintOverlay.qml)
  composes pointer input and the bounded elliptical cursor into Precision and the independent editor.
  Paint follows Repair/AI Completion and precedes Liquify/Canvas; authoring reverses Canvas and the
  cached native Liquify sampler into original-image coordinates. Cursor axes use the local inverse
  differential; very strong nonlinear deformation may bend the footprint beyond an ellipse.
  Eight layers support Normal, perceptual Color, and lightness Soft Light, with destination-out
  erasing and reversible layer visibility, opacity and order. Each stroke snapshots roundness,
  angle, diameter-relative spacing, deterministic grayscale tip/strength, and size/flow pressure
  mapping. Size pressure spans 10–100%; mouse input authors unit pressure. Input smoothing affects
  new path samples and completes at the release point. X switches A/B; [ and ] resize the brush.
  Built-in procedural tips are solid, fine grain and soft speckle; external tip/ABR import, text
  and shapes are outside this tool's scope.
- [`src/edit_liquify_controller.cpp`](src/edit_liquify_controller.cpp) owns the photo-private
  singleton Liquify projection, node bypass, Push/Reconstruct brush mode, and one-gesture/one-
  history boundary. Push prefers the local display mesh, then falls back to the same provisional
  authoritative lifecycle as Reconstruct when a live texture is unavailable or the prior Push is
  still awaiting replacement. Provisional Recipe state becomes durable only on release.
  [`src/edit_liquify_coordinates.cpp`](src/edit_liquify_coordinates.cpp) owns the exact post-
  Canvas-to-original coordinate inversion, including the Canvas projective transform.
  `EditController` remains only their stable QObject/QML facade rather than absorbing the gesture
  semantics.
- [`src/edit_tone_curve_controller.cpp`](src/edit_tone_curve_controller.cpp) owns Tone Curve
  presentation, point normalization and editing, gesture integration, history, and preview timing.
- [`src/edit_targeted_curve_controller.*`](src/edit_targeted_curve_controller.hpp) owns asynchronous,
  cancellable pre-curve input sampling and one photo-space vertical drag per history gesture.
  [`qml/PrecisionTargetedCurveOverlay.qml`](qml/PrecisionTargetedCurveOverlay.qml) owns the pointer
  surface; the curve editor displays its cached sample marker. Master RGB samples the mean of
  encoded channels; individual channels sample after the master curve.
- [`src/edit_dodge_burn_controller.cpp`](src/edit_dodge_burn_controller.cpp) owns the dedicated
  low-flow light-sculpting brush state over the existing Oklab-lightness soft-light paint recipe.
  It preserves ordinary brush preferences and reuses stroke pressure, cancellation and persistence;
  Alt reverses one stroke and X switches direction.
- [`src/edit_persistence_coordinator.cpp`](src/edit_persistence_coordinator.cpp) owns photo
  open/close, autosave, version operations, and durable state transitions. A named Version
  requested during a non-blocking autosave is queued behind that exact snapshot and keeps explicit
  state interaction locked; it must never be accepted by the UI and then silently discarded.
  [`src/edit_persistence_task_coordinator.*`](src/edit_persistence_task_coordinator.hpp) owns the
  single asynchronous Catalog task slot beneath that lifecycle: admission, task identity, future
  completion, result consumption, and shutdown waiting. `EditController` projects its busy state
  but no longer stores or operates the watcher directly.
  [`src/edit_persistence_state.*`](src/edit_persistence_state.hpp) owns autosave debounce,
  requested/snapshot/failure state, newest-photo selection, deferred named-version and checkout
  intent, and photo/application close waits. The facade emits the stable QML notifications while
  this owner keeps every queued intent alive until its explicit consume or recovery boundary.
  Reopening the active photo withdraws its pending exit. Another selection waits for the closing
  photo's durable presentation before opening its own session.
- [`src/edit_render_coordinator.cpp`](src/edit_render_coordinator.cpp) owns current and neutral
  preview scheduling, cancellation, diagnostics, and presentation. During interaction it
  lets one sample from the active gesture complete while keeping the latest draft for the next
  render. Gesture identity limits the lifetime of transient frames. The presentation still uses the
  bridge's shared immutable frame owner; settled and neutral frames retain their encoded proxy
  contract for analysis and durable publication. Returning from Precision adds one
  explicit presentation-commit render after the working Recipe is durable: it completes the exact
  source-checked Recipe preview transaction off the UI thread before `activeChanged` lets `Main`
  refresh Library. Ordinary settled frames keep their non-blocking rebuildable-cache behavior.
- [`src/edit_before_preview_state.hpp`](src/edit_before_preview_state.hpp) projects the current
  crop, rotation, perspective, and optical correction into a colour-neutral comparison baseline.
  Its independent revision rejects stale composition results while reusing the baseline across
  ordinary grading gestures. Active cropping compares the full oriented source on both sides.
- [`src/backend/edit_preview_frame.hpp`](src/backend/edit_preview_frame.hpp) is the small read-only
  RGB8/paired-R8 owner contract. [`src/backend/rust_owned_edit_preview_frame.cpp`](src/backend/rust_owned_edit_preview_frame.cpp)
  is its only Rust-Box adapter, so presentation tests do not depend on generated bridge types.
- [`src/edit_preview_store.cpp`](src/edit_preview_store.cpp) owns generation-guarded immutable
  preview snapshots. [`src/edit_preview_presentation_context.*`](src/edit_preview_presentation_context.hpp)
  atomically publishes the root scene graph's window, graphics API, device, and epoch from render-
  thread lifecycle signals. [`src/edit_preview_presentation_registry.*`](src/edit_preview_presentation_registry.hpp)
  is the explicit application-composition owner for those two services: `Main` passes it through
  required QML properties to every live preview item. It has no process-global lookup, can be
  cleared or reconfigured, and existing items fail closed when its composition disappears. Each
  configuration has a monotonic runtime revision so a same-generation replacement cannot reuse a
  texture created for the prior composition.
- [`src/edit_preview_texture_item.*`](src/edit_preview_texture_item.hpp) owns only live interactive
  RGB presentation. Its custom QSG texture node resolves an immutable frame on the GUI thread,
  validates the scene-graph epoch/window/API/device and imports the owned Metal texture on the
  render thread without calling `QQuickTextureFactory::image()`, materializing RGB, or uploading
  through the CPU. The texture's child guard retains the native frame after the temporary factory
  is destroyed. Host storage, software rendering, stale epochs, and invalid native descriptors use
  the named materialize/upload fallback. A QSG node cache hit requires the same source, frame
  owner, presentation binding, and registry revision; a changed identity destroys the stale
  texture before publishing readiness for its replacement. A monotonic source-binding revision
  also prevents a hidden node from being reused after a suspend/resume roundtrip. Item resource
  release and window scene-graph invalidation synchronously or atomically invalidate that identity,
  revoke presented readiness, and retain the live owner plus settled fallback for reconstruction.
  The queued readiness receipt carries that complete identity as well, so a same-generation
  replacement or destroyed node cannot be acknowledged by an older render callback. Both
  comparison items track the current source, but explicit live
  admission is mutually exclusive: entering dual comparison suspends the main item without
  discarding its last settled fallback, and leaving dual comparison waits for a fresh main-item
  import above that fallback. This dedicated item is
  necessary because Qt Quick
  `Image` may inspect a texture factory through `image()` while resolving color space, which would
  force a full-frame readback before native import.
  [`src/edit_preview_liquify_mesh.*`](src/edit_preview_liquify_mesh.hpp) owns the bounded
  display-only Scene Graph grid for one active Push gesture. Pointer samples deform vertex
  positions while reusing the settled texture; the outer ring stays pinned, cancellation restores
  the quad, and the next authoritative preview generation retires a committed transient mesh.
  Reconstruct deliberately does not use this push-only approximation. A pending local mesh never
  blocks a following gesture or a Push/Reconstruct mode switch.
- [`src/edit_preview_provider.*`](src/edit_preview_provider.hpp) retains settled JPEG, scope/R8,
  full-detail, and explicit image-readback responsibilities. The last settled `Image` remains
  underneath the live item during interaction, so fallback and generation transitions do not
  expose an empty canvas. [`src/edit_mask_coverage_store.cpp`](src/edit_mask_coverage_store.cpp)
  publishes paired Alpha8
  coverage from that exact same owner only when preview, recipe, node, and selection generations
  agree.
- [`src/edit_detail_render_controller.cpp`](src/edit_detail_render_controller.cpp) owns
  full-resolution viewport admission, cancellation, tile validation and publication, idle warmup,
  memory/readiness state, and Recipe-change invalidation.
- [`src/edit_analysis_controller.cpp`](src/edit_analysis_controller.cpp) owns histogram and
  display-scope validation/projection, Point Color reference freezing, analysis refresh,
  publication, failure, and clearing. Status changes keep the last analysis payload in place
  so the scope can show that it is updating without rebuilding the plot.
  [`src/edit_display_scope_task.*`](src/edit_display_scope_task.hpp)
  decodes settled JPEG and computes display scopes off the GUI thread, with generation-checked
  publication by the controller.
- [`src/edit_performance_diagnostics.*`](src/edit_performance_diagnostics.hpp) emits bounded,
  opt-in edit-phase memory checkpoints and revision-correlated preview timing without photo
  identities or image data.
- [`src/edit_work_scheduler.*`](src/edit_work_scheduler.hpp) admits display-scope analysis after
  foreground preview and detail work, runs it on one low-priority thread, and defers idle detail
  warmup until pending scope work finishes. The controller retains generation and cancellation
  authority.
- [`src/edit_neighbor_preheater.*`](src/edit_neighbor_preheater.hpp) reads the adjacent identities
  from the filtered Review layout while Precision is open. Further navigation follows the
  pending photo identity owned by edit persistence while a switch is in progress.
  At the loaded-page boundary it requests
  the next filtered Catalog page. Its pending target defers the current photo's idle full-detail
  warmup; explicit zoom/detail work remains foreground. After the current preview and save
  work settle, one low-priority worker loads the next local photo's edit state and runs an
  invisible interactive preview through the existing exact-source cache. The two-entry warm
  session cache can retain the current and next sources; a previously opened source remains
  available until normal cache eviction. Foreground work or navigation cancels the worker's
  preview token, and no prefetched frame is published. Decode preparation still has the native
  cancellation boundary of the ordinary preview path, so an in-flight decode can finish before
  the worker releases its slot. `SHADOW_EDIT_PREFETCH_DIAGNOSTICS=1` records one terminal timing
  line per attempt without photo IDs or paths.

Set `SHADOW_INTERACTIVE_TIMING=1` to include `shadow.edit-checkpoint` records for photo open,
state loading, settled preview, display scopes, and detail. Each record carries only the stage,
photo/Recipe generations, retained detail-source bytes, and macOS physical footprint (or
`unavailable` on other platforms). These checkpoints are emitted at phase boundaries, not per
pixel or per frame; compare adjacent stages to locate a memory rise before profiling that owner.
- [`src/edit_stroke_input.*`](src/edit_stroke_input.hpp) validates the bounded normalized-point
  transport shared by direct brush gestures. QML owns transient sampling, while Local Mask and
  Retouch controllers each commit one complete gesture to their own recipe domain.

Add a new edit workflow to its semantic owner and wire only its stable QML contract through
`edit_controller.hpp`; do not rebuild a monolithic controller implementation.

Precision presentation follows the same responsibility tree:

- [`qml/EditHistogram.qml`](qml/EditHistogram.qml) is the analysis presentation index and owns
  stable public analysis aliases plus data/canvas/summary composition.
- [`qml/EditScopeData.qml`](qml/EditScopeData.qml) projects analysis data and status.
  [`qml/EditScopeCanvas.qml`](qml/EditScopeCanvas.qml) owns histogram,
  waveform, RGB-parade, vectorscope, and skin-reference drawing algorithm.
- [`qml/EditScopeToolbar.qml`](qml/EditScopeToolbar.qml) owns analysis mode, vectorscope filter,
  freshness, and proxy-identity controls; [`qml/EditScopeClipSummary.qml`](qml/EditScopeClipSummary.qml)
  owns the complete pre-clamp shadow/highlight summary and tooltip formatting.
- [`qml/PrecisionCaptureMetadata.qml`](qml/PrecisionCaptureMetadata.qml) owns capture identity and
  setting formatting instead of making the Inspector composition root interpret camera fields.
- [`qml/PrecisionCanvas.qml`](qml/PrecisionCanvas.qml) owns the preview viewport, zoom/detail
  transport, tool/comparison surface composition, and their stable workspace-facing state.
- [`qml/PrecisionViewportState.qml`](qml/PrecisionViewportState.qml) owns synchronous pan/zoom
  transforms, shared comparison anchors, and framing continuity across source geometry upgrades.
  [`qml/PrecisionDetailSurface.qml`](qml/PrecisionDetailSurface.qml)
  swaps full-detail pixels together with their source-coordinate rectangle after image readiness.
- [`qml/PrecisionDetailLoupe.qml`](qml/PrecisionDetailLoupe.qml) presents one non-persistent
  focus/manual picture-in-picture viewport from the existing full-detail tile transport; camera
  AF metadata selects its initial center. [`qml/PrecisionDetailLoupeState.qml`](qml/PrecisionDetailLoupeState.qml)
  owns crop/orientation mapping, pointer follow/pin state, bounded detail requests, and the
  image-center fallback while the Canvas remains the composition boundary.
- [`qml/PrecisionCanvasStatusOverlays.qml`](qml/PrecisionCanvasStatusOverlays.qml) owns only
  comparison/detail/loading/error HUD presentation above that viewport. It preserves the last
  usable frame during work, reveals explanatory preview/detail status only after a short delay,
  and deliberately retains the `PrecisionWorkspace` translation context. The detail loupe uses
  the same delayed-status rule without creating another render or task-state owner.
- [`qml/PrecisionRetouchOverlay.qml`](qml/PrecisionRetouchOverlay.qml) is the retouch-overlay
  composition index. Continuous swept-disc painting lives in
  [`qml/PrecisionRetouchStrokeCoverage.qml`](qml/PrecisionRetouchStrokeCoverage.qml), its
  clone-source gesture in
  [`qml/PrecisionRetouchStrokeHandle.qml`](qml/PrecisionRetouchStrokeHandle.qml), and legacy
  point-repair target/source interaction in
  [`qml/PrecisionRetouchSpotHandle.qml`](qml/PrecisionRetouchSpotHandle.qml). The overlay and
  [`qml/PrecisionRetouchTools.qml`](qml/PrecisionRetouchTools.qml) share one transient
  stroke-or-spot selection through the workspace composition boundary.
  [`qml/PrecisionRetouchRegionPicker.qml`](qml/PrecisionRetouchRegionPicker.qml) owns compact
  collection navigation, while
  [`qml/PrecisionRetouchRegionInspector.qml`](qml/PrecisionRetouchRegionInspector.qml) owns the
  selected region's size, feather, mode, and removal gestures. Any number of authored regions
  therefore feeds one inspector rather than one repeated control tree per region.
  The [detail surface](qml/PrecisionDetailSurface.qml) can show a dust diagnostic over the exact
  active tile at 100% or higher. The [detail contrast view](src/edit_detail_dust_view.hpp) uses
  the existing display RGB tile and is independent of the authored repair.
- [`qml/PrecisionActiveStrokeCoverage.qml`](qml/PrecisionActiveStrokeCoverage.qml) owns only the
  incremental swept-area feedback for the pointer gesture currently in flight. Mask and Retouch
  input keep that feedback independent of preview generation churn, then perform one history and
  preview mutation when the pointer is released. Persistent coverage remains with the feature-
  specific overlays.
- [`qml/PrecisionAiCompletionOverlay.qml`](qml/PrecisionAiCompletionOverlay.qml) owns transient
  paint/erase coverage and the generated candidate overlay.
  [`qml/PrecisionAiCompletionTools.qml`](qml/PrecisionAiCompletionTools.qml) owns first-use local
  authorization, brush controls, generation/cancellation, apply/retry, and the accepted-region
  list; the controller remains the only Recipe mutation authority.
- [`qml/PrecisionLiquifyOverlay.qml`](qml/PrecisionLiquifyOverlay.qml) owns Liquify pointer
  sampling, admission, and a high-contrast radius/hardness brush cursor. The live deformation is
  the gesture feedback, so Liquify never paints a coverage trail over the photograph. Preview
  readiness admits a new gesture but a brief readiness transition cannot cancel an already
  captured gesture. Push uses the local mesh when possible and otherwise streams through the same
  authoritative interactive rendering path as Reconstruct; release remains the single history/
  persistence boundary.
  [`qml/PrecisionLiquifyTools.qml`](qml/PrecisionLiquifyTools.qml) owns Push/Reconstruct selection,
  next-gesture radius, strength, hardness, undo, and whole-node removal controls.
- [`qml/PrecisionCropOverlay.qml`](qml/PrecisionCropOverlay.qml) retains its direct manipulation
  and explicit full-surface cursor while a replacement preview frame is rendering; the last
  presented frame remains the valid geometry surface during that transition.
- [`qml/PrecisionCanvasToolbar.qml`](qml/PrecisionCanvasToolbar.qml) presents the current-photo,
  clipping, comparison, and zoom commands while emitting intent back to the viewport owner.
  [`qml/PrecisionVariantSelector.qml`](qml/PrecisionVariantSelector.qml) owns the compact active-
  Variant menu and naming popup without turning the canvas toolbar into a persistence controller.
- [`qml/PrecisionGradeNodePane.qml`](qml/PrecisionGradeNodePane.qml) owns Grade Node navigation,
  ordering, enablement, and collection actions; [`qml/PrecisionGradeNodeMenus.qml`](qml/PrecisionGradeNodeMenus.qml)
  owns sharing and node collection popup lifecycles.
- [`qml/PrecisionMaskCreateMenu.qml`](qml/PrecisionMaskCreateMenu.qml) owns mask-kind and
  current-node/new-node destination choice. The global tool defaults to a new node, a node-row
  entry defaults to that node, and an existing mask receives an explicit Add, Subtract, or
  Intersect component rather than being replaced. Geometry, condition, subject, people-detail,
  and semantic masks use the same destination contract.
- [`qml/PrecisionLocalMaskTools.qml`](qml/PrecisionLocalMaskTools.qml) owns only the selected
  node mask's ordered component list, selected-leaf parameters and inversion, final inversion, removal,
  selected/final coverage target, and in-session copy/paste controls; QML never evaluates mask
  algebra or interprets the compact condition-mask transport slots.
- [`qml/PrecisionMaskCoverageOverlay.qml`](qml/PrecisionMaskCoverageOverlay.qml) presents the
  renderer's exact selected-node R8 coverage with the theme mask tint and rejects a texture whose
  paired preview identity is no longer visible. Its view-only `O` toggle hides the tint without
  discarding that exact coverage or changing the mask. [`qml/PrecisionLocalMaskOverlay.qml`](qml/PrecisionLocalMaskOverlay.qml)
  retains direct-manipulation handles plus only a temporary continuous brush capsule while exact
  native coverage is unavailable.
- [`qml/PrecisionComparisonSurface.qml`](qml/PrecisionComparisonSurface.qml) owns the complete
  visual comparison transaction inside that viewport: original-frame receipt, whole/wipe/dual
  layouts, divider input, and BEFORE/AFTER labels.
- [`qml/PrecisionInspector.qml`](qml/PrecisionInspector.qml) owns inspector composition, tool
  routing, analysis presentation, the icon-only keep-and-exit action, and the stable Adjust/Looks
  surface.
- [`qml/PrecisionResetAllDialog.qml`](qml/PrecisionResetAllDialog.qml) owns the explicit
  destructive reset confirmation; the Inspector requests it and the editor remains the sole
  Recipe mutation and undo-history authority.
- [`qml/PrecisionLutSection.qml`](qml/PrecisionLutSection.qml) owns the complete managed-LUT
  browser: recursive directory projection, preview-provider identities, browser expansion,
  selection and clear actions, and the LUT-intensity gesture. An empty library contributes no
  synthetic explanation row; management remains an explicit adjacent action.
- [`qml/PrecisionPointColorSection.qml`](qml/PrecisionPointColorSection.qml) owns Skin Check
  pending/locked scope transitions, tone-coherence admission, the bounded undoable hue nudge, and
  all six Point Color parameter gestures.
  [`qml/PrecisionPointColorSampleBar.qml`](qml/PrecisionPointColorSampleBar.qml) owns the sampled
  range collection, picker admission action, selection, removal, and visible sampling guidance.
  The Inspector supplies the analysis surface but does not reopen either interaction lifecycle.
- [`qml/PrecisionCanvasPickerInput.qml`](qml/PrecisionCanvasPickerInput.qml) owns point-color and
  white-balance sampling plus repair spot/stroke gesture lifecycles without expanding the canvas
  composition surface.
- [`qml/PrecisionRawDenoiseAdjustments.qml`](qml/PrecisionRawDenoiseAdjustments.qml) presents the
  optional fixed AI RAW Denoise node: one concise source-noise recommendation, explicit Generate,
  materialize/retry/cancel state, and the cached-result strength gesture. The node-row eye and
  panel-header reset are reversible bypasses; the recommendation never auto-generates or applies
  the model, and the component contains no Foundation or JPEG terminology.
- [`qml/PrecisionFoundationAdjustments.qml`](qml/PrecisionFoundationAdjustments.qml) presents
  photo-local RAW white balance separately from the selected Grade Node's relative RGB white
  balance, then owns Light, Presence, foundational Color and Color Balance, plus the perceptual
  lightness Curve. These sections share one editor, parameter-gesture contract, and uniform
  panel-header reset affordance.
  `src/edit_foundation_controller.cpp` projects the retained RAW camera calibration when no
  local DCP is installed. `src/raw_white_balance_smoke_harness.*` exercises the packaged sliders
  and camera reset through actual pointer input before export.
- [`qml/PrecisionColorMixer.qml`](qml/PrecisionColorMixer.qml) owns Color Mixer modes, hue-band
  controls, and their curve editors while keeping the inspector as a composition boundary.
- [`qml/PrecisionSelectiveColor.qml`](qml/PrecisionSelectiveColor.qml) owns selective-color
  target selection and CMYK adjustment presentation.
- [`qml/PrecisionTechnicalTools.qml`](qml/PrecisionTechnicalTools.qml) is the ordered composition
  index for technical adjustments. [`qml/PrecisionDetailSection.qml`](qml/PrecisionDetailSection.qml)
  owns sharpening and noise reduction,
  [`qml/PrecisionOpticsSection.qml`](qml/PrecisionOpticsSection.qml) owns profile matching and
  residual optical correction, and
  [`qml/PrecisionEffectsSection.qml`](qml/PrecisionEffectsSection.qml) owns finishing grain and
  post-crop vignette.

Review presentation keeps the workspace focused on selection and orchestration:

- [`qml/ReviewGallerySurface.qml`](qml/ReviewGallerySurface.qml) owns grouped grid and single-photo
  presentation, incremental paging, comparison, empty/busy states, and the sole selected-photo
  decision-toolbar placement. Its generic ordered section descriptors partition the already
  filtered gallery without owning filter criteria. Semantic relevance is an optional outer group;
  user-selected date/place dimensions can subdivide it into combined groups through the separate
  grouping controller.
  [`qml/ReviewDecisionToolbar.qml`](qml/ReviewDecisionToolbar.qml)
  owns that floating pick/reject/rating/Like/color interaction contract across grid and single-photo
  presentation, including returning pointer actions to gallery keyboard focus; the application
  status bar does not duplicate it.
- [`qml/ReviewGalleryToolbar.qml`](qml/ReviewGalleryToolbar.qml) owns gallery layout, responsive
  semantic search, and batch command presentation while emitting external popup/navigation intents.
- [`qml/ReviewLibrarySidebar.qml`](qml/ReviewLibrarySidebar.qml) is the Library-side navigation
  index. [`qml/ReviewSystemCollections.qml`](qml/ReviewSystemCollections.qml) owns built-in
  collection selection, [`qml/ReviewAlbumList.qml`](qml/ReviewAlbumList.qml) owns album loading
  and commands, [`qml/ReviewImportProgressCard.qml`](qml/ReviewImportProgressCard.qml) owns one
  import/refresh receipt, and
  [`qml/ReviewComparisonEvidence.qml`](qml/ReviewComparisonEvidence.qml) owns session evidence
  summary and undo.
- [`qml/ReviewPhotoCard.qml`](qml/ReviewPhotoCard.qml) and
  [`qml/ReviewSinglePreview.qml`](qml/ReviewSinglePreview.qml) own grid-card and filmstrip
  geometry. Filmstrip selection resolves against `ReviewFilterModel` identities, independently of
  delegate residency, and restores visibility after view, filter, or ordering changes while keeping
  pointer-selected cards stationary. Returning from the filmstrip reveals the current photo in the
  grid. [`ReviewSelectionState.qml`](qml/ReviewSelectionState.qml) reconciles primary, range, and
  batch targets with the settled filter during background import. The Library query coordinator
  preserves unloaded local selections through a same-scope reorder until the projection is complete.
  A passive refresh, including the return from Precision, rereads the loaded window in Catalog
  pages and reconciles it by photo identity. Rating and flag shortcuts use loaded rows. The
  filmstrip keeps one screen in reserve by requesting another Catalog page near the loaded end.
  Forward arrows at the boundary accumulate until photos arrive, then
  resolve to the last reachable photo in one layout lookup. Reversing cancels pending steps.
  Changing scope or selecting another photo clears that intent. The filmstrip keeps its keyboard
  focus within its own presentation when switching between the photo canvas and its controls.
  [`qml/ReviewPreviewViewport.qml`](qml/ReviewPreviewViewport.qml) owns the filmstrip
  and ordinary comparison's zoom, pan, and selection reset, reusing the Precision view transform
  and gesture components. Filmstrip preview upgrades keep the same framing. A settled zoom on a
  local original requests the visible level-zero region, and 100% uses physical display pixels.
  Comparison optionally links magnification and normalized image centers using bounded previews.
  The filmstrip and comparison share [`qml/ReviewPhotoAffinity.qml`](qml/ReviewPhotoAffinity.qml) for Like/star
  evidence and [`qml/ShadowRoundedImage.qml`](qml/ShadowRoundedImage.qml) for true rounded image
  clipping, so both browsing modes use edge-to-edge cropped thumbnails without sharing interaction
  state. [`qml/ReviewRemoteSourceIndicator.qml`](qml/ReviewRemoteSourceIndicator.qml) owns the
  network-origin glyph and its additive verified-local-cache badge; filmstrip thumbnails leave
  origin presentation to the inspector instead of duplicating that badge.
  [`src/remote_photo_aggregation.cpp`](src/remote_photo_aggregation.cpp) is the pure desktop policy
  for collapsing exact-content matches from several remote Libraries into one logical card while
  retaining each independently addressable source. The card receives representation/source counts
  from both local and remote rows, marks RAW+JPEG companions, and shows a compact source-count
  indicator only when more than one physical location is known.
  A grid card whose original is currently unreachable keeps a dimmed cached visual and presents
  one compact broken-link indicator; [`qml/LibraryMissingPhotoDialogs.qml`](qml/LibraryMissingPhotoDialogs.qml)
  owns the stable relink picker, folder-adoption confirmation, and non-destructive Library-removal
  confirmation after the virtualized card has released its context menu. Existing exact identities
  remain path-independent; older catalogs can bootstrap an identity only from one uniquely named,
  same-size candidate inside the explicitly selected folder. The selected photo establishes the
  old-directory to replacement-directory mapping; Shadow verifies and reattaches every recoverable
  sibling before the ordinary scan can create duplicate logical photos. A recovered candidate is
  never retained as a standalone source: Shadow reuses an enabled containing source when present,
  otherwise adds the selected folder and immediately scans it in full. An untouched standalone
  duplicate created by an earlier scan is conservatively consolidated; any user-authored state makes
  that repair fail closed.
- [`qml/ReviewPhotoInspector.qml`](qml/ReviewPhotoInspector.qml) is the selected-photo scrolling
  index. [`qml/ReviewPhotoSummary.qml`](qml/ReviewPhotoSummary.qml) owns visual identity,
  [`qml/ReviewExifSection.qml`](qml/ReviewExifSection.qml) owns source provenance, configurable
  metadata, and retry,
  and [`qml/ReviewSelectionInspectionPane.qml`](qml/ReviewSelectionInspectionPane.qml) owns the
  single-photo inspection rail: an immediate proxy crop, an asynchronously replacing level-zero
  focus region, camera AF evidence, and inexpensive exposure/detail references. It never assigns a
  quality verdict. [`qml/ReviewComparisonSlots.qml`](qml/ReviewComparisonSlots.qml) owns the ordinary
  two-photo comparison entry in single-photo Review; Gallery and Map do not present duplicate
  comparison slots.

Library management uses the same page-composition boundary:

- [`qml/LibrarySourceHealthPane.qml`](qml/LibrarySourceHealthPane.qml) owns source-scan evidence,
  folder-availability presentation, non-destructive scan-root removal, missing-location paging,
  source-level identity-first relocation, and confirmed removal of photos still unavailable at
  every known original path. An unavailable folder is a danger-state card with an explicit
  relocate/remove choice; a partially missing folder is a warning-state card with locate, check,
  review, and confirmed-remove actions. Removing a root hides photos available only through that
  root while preserving their photo, edit, Catalog-location, and source-file records; adding the
  root again restores them.
- [`qml/LibraryImportPane.qml`](qml/LibraryImportPane.qml) owns catalog count, folder admission,
  and observable import activity.

`ExportController` remains the stable QObject/QML facade, while the durable workflow is split by
admission, background execution, preset persistence, and backend publication:

- [`src/export_target_plan.hpp`](src/export_target_plan.hpp) owns target identities and output
  names, including the immutable Recipe and source selected by a named History version.
- [`qml/ExportDialog.qml`](qml/ExportDialog.qml) owns modal export lifecycle, the two-pane preset
  library/output-settings composition, destination admission, progress, failures, and completion.
- [`qml/ExportPresetSidebar.qml`](qml/ExportPresetSidebar.qml) owns Lightroom-style preset
  selection plus create/edit/remove entry points. Preset rows open the editor. In multi-preset mode,
  the checked presets control output membership, including when a single preset remains checked.
  [`qml/ExportPresetMenus.qml`](qml/ExportPresetMenus.qml)
  owns the naming, identity-preserving edit, and removal transactions; built-in presets remain
  immutable.
- [`qml/ExportSettingsPane.qml`](qml/ExportSettingsPane.qml) owns the editable Output Recipe draft:
  JPEG/PNG/TIFF raster formats, selectable 8/16-bit TIFF, non-upscaling long edge, quality, tagged
  sRGB or Display P3 conversion, print-resolution metadata, explicit strip-or-copyright metadata
  policy, and filename suffix. Its RAW DNG mode is a distinct source-stage interchange export: it preserves the original
  CFA mosaic and source calibration while deliberately ignoring edits, resizing, color-space
  conversion, raster metadata policy, and watermarks.
  [`qml/ExportWatermarkPane.qml`](qml/ExportWatermarkPane.qml) owns the independent watermark
  management section and current watermark snapshot: reusable named PNG definitions, placement,
  opacity, scale, and inset.

- [`src/export_controller.cpp`](src/export_controller.cpp) owns submission of the selected photos and presets,
  task-center presentation, cancellation requests, and the stable QML facade. Its localized status
  projection retranslates in place when the application language changes.
- [`src/export_task_runner.cpp`](src/export_task_runner.cpp) plans destination filenames on the
  worker before queue admission and owns recovery, queue claims, cancellation, execution, and receipts.
  [`qml/ExportActivityButton.qml`](qml/ExportActivityButton.qml) keeps progress and the terminal
  result reachable from every workspace. Closing [`qml/ExportDialog.qml`](qml/ExportDialog.qml)
  returns to editing without cancelling the job; reopening a running job preserves its targets
  and settings. Cancellation remains an explicit action in the dialog.
  Pending destinations remain visible after reopening the library. Moving or renaming an
  occupying file lets the Retry button resume that one frozen output at its original destination.
- [`src/export_preset_store.cpp`](src/export_preset_store.cpp) owns preset identity, normalization,
  settings persistence, identity-preserving custom edits, and runtime retranslation of built-in
  names while preserving user names. [`src/export_watermark_store.cpp`](src/export_watermark_store.cpp)
  owns the local reusable watermark-definition library. An Output Recipe still freezes the exact
  selected watermark rendering values, so a later library edit cannot mutate a queued export.
- [`src/backend/export_settings_codec.cpp`](src/backend/export_settings_codec.cpp) owns the output
  field names, defaults, clamps, validation, preset projection, and immutable dated Output Recipe
  JSON shared by the controller and executor. It reads legacy numeric schema 1 queue items, rejects
  unknown dated schemas, and never advertises a bit depth that the renderer did not produce.
- [`src/backend/export_backend.cpp`](src/backend/export_backend.cpp) owns queue recovery and claims,
  destination-folder admission, dispatch between source-stage RAW DNG publication and exact Recipe
  raster rendering, color
  conversion, resolution/copyright tagging, watermarking, write-conflict handling, atomic
  publication, terminal completion, cancellation, and progress on the application's single Rust
  session. The Rust bridge stages the original CFA through the packaged isolated helper, verifies
  its source identity, encodes an uncompressed calibration-bearing DNG, and publishes it without
  overwriting an existing destination. [`src/backend/export_raster_encoder.cpp`](src/backend/export_raster_encoder.cpp)
  owns the final JPEG/PNG encoding and a plugin-independent, lossless-Deflate TIFF writer backed by
  libtiff. JPEG/PNG and 8-bit TIFF use the display RGB8 boundary. A 16-bit TIFF accepts only the
  renderer's RGB16 boundary and rejects an expanded RGB8 input; it retains lossless Deflate,
  output-profile, resolution, and explicit metadata behavior. The DNG route instead preserves the
  original up-to-16-bit CFA samples and is not a rendered RGB image.
- [`src/backend/export_output_file.*`](src/backend/export_output_file.hpp) owns raster-output
  staging, file synchronization, and exclusive publication. A destination created while encoding,
  including a dangling symbolic link, remains untouched and becomes a queue conflict. Abandoned
  writers remove their staging files. Unsupported exclusive publication fails without an overwrite
  fallback. Encoded length and SHA-256 are recorded before publication. Reopening the library
  verifies an already published output before restoring its receipt.
  The export activity dialog offers a Retry action per recoverable output and a batch action for
  failed outputs. The retry worker claims those item identities with their frozen Recipe and
  preset. Completed items and their output receipts stay published while the requested items run.
  [`src/export_controller.cpp`](src/export_controller.cpp) coalesces worker progress pending
  delivery to the UI. The worker's finished report still publishes the final counts and receipts.

`DesktopBackend` composes that export component with the shared session but does not forward its
workflow operations. [`tests/backend_export_contract_test.cpp`](tests/backend_export_contract_test.cpp)
links the production component and verifies its settings schema plus an empty real durable queue;
[`tests/export_preset_store_test.cpp`](tests/export_preset_store_test.cpp) verifies preset
normalization, persistence, stable built-in identities, runtime retranslation, and preservation of
user-authored names; [`tests/export_raster_encoder_contract_test.cpp`](tests/export_raster_encoder_contract_test.cpp)
reopens generated 8-bit and 16-bit TIFF files and verifies their sample depth, high-bit values,
profile, lossless compression, resolution, and explicit copyright fields.
[`tests/export_output_file_contract_test.cpp`](tests/export_output_file_contract_test.cpp) verifies
publication races, complete-output visibility, and failed-encoder cleanup.

Review presentation keeps the workspace as the composition and compatibility surface:

- [`qml/ReviewWorkspace.qml`](qml/ReviewWorkspace.qml) owns Review composition, the authoritative
  selection and Library-scope projection shared with Map, gallery presentation, and the stable
  triggers consumed by its toolbars and delegates.
- [`qml/ReviewLibrarySidebar.qml`](qml/ReviewLibrarySidebar.qml) owns the complete left Library
  navigation surface: system collections, album selection/management entry, import progress, and
  session comparison evidence. It receives only the workspace contract and album-dialog owner;
  explicit `ReviewWorkspace` translation context preserves the existing localized catalog while
  the component gains independent layout ownership.
- [`qml/ReviewSharedGradePicker.qml`](qml/ReviewSharedGradePicker.qml) owns the shared Grade Node
  selection popup, including refresh, bounded Overlay placement, application, and closure. Toolbar
  and context-menu callers supply only the requested presentation point.
- [`qml/ReviewMetadataPresentation.qml`](qml/ReviewMetadataPresentation.qml) owns locale-aware
  EXIF/RAW value formatting and the grouped metadata-field projection consumed by the metadata
  window. [`qml/LibraryMetadataEditor.qml`](qml/LibraryMetadataEditor.qml) edits effective capture
  time and coordinates without writing the source file, while
  [`qml/LibraryCaptureTimeBatchDialog.qml`](qml/LibraryCaptureTimeBatchDialog.qml) previews and
  explicitly applies a shared clock shift or restoration to the current camera times, and
  [`qml/LibraryLocationBatchDialog.qml`](qml/LibraryLocationBatchDialog.qml) owns map/search/manual
  coordinate selection plus missing-only versus explicit replacement policy for the current
  selection. Its explicit close/Escape path and Review-owned native-WebView handoff ensure that
  the dialog exclusively owns the interactive map while open. The base map responds to that
  eligibility change by releasing the controller, then restoring itself only when its presentation
  is still eligible; [`qml/LibraryLocationBatchState.qml`](qml/LibraryLocationBatchState.qml) owns its
  opaque preview/apply lifecycle, and
  [`qml/LibraryGpxImportDialog.qml`](qml/LibraryGpxImportDialog.qml) owns GPX selection,
  clock-offset settings, match summary, and explicit confirmation. Selection ownership remains in
  `ReviewSelectionState`.
- [`src/review_controller.cpp`](src/review_controller.cpp) is the stable QML-facing composition,
  property projection, and localization index. Request admission and routing are partitioned into
  [`src/review_controller_inspection.cpp`](src/review_controller_inspection.cpp),
  [`src/review_controller_comparison.cpp`](src/review_controller_comparison.cpp),
  [`src/review_controller_decisions.cpp`](src/review_controller_decisions.cpp),
  [`src/review_controller_library_query.cpp`](src/review_controller_library_query.cpp), and
  [`src/review_controller_library_management.cpp`](src/review_controller_library_management.cpp).
  [`src/review_controller_library_metadata.cpp`](src/review_controller_library_metadata.cpp)
  routes only manual metadata, batch capture-time, batch coordinate, and GPX commands.
  [`src/review_controller_backend_operations.*`](src/review_controller_backend_operations.hpp)
  owns every backend-to-coordinator operation adapter, while
  [`src/review_controller_connections.cpp`](src/review_controller_connections.cpp) owns the
  complete coordinator signal, invalidation, and status-routing topology.
- [`src/review_import_coordinator.cpp`](src/review_import_coordinator.cpp) owns one complete folder
  import after cross-workflow admission: scan identity, blocking worker lifetime, monotonic progress
  polling, coalesced gallery/filmstrip refinement hints fenced to that scan, cooperative
  cancellation, live-Library refresh pacing, terminal outcome, localized
  status, and destruction wait. `ReviewController` decides only whether another workflow permits
  the import and performs the requested page/source-health refreshes. Its
  [`tests/review_import_coordinator/`](tests/review_import_coordinator/) contracts cover progress
  projection, refresh pacing, cancellation, terminal failure, diagnostics, and lifetime.
- [`qml/ReviewSelectionState.qml`](qml/ReviewSelectionState.qml) owns identity-keyed multi-selection,
  the off-screen-safe Shift anchor, immutable visual snapshots for an exact two-photo comparison,
  and the primary presentation snapshot. Detailed EXIF and
  technical facts come from an independent exact `{photo, representation}` request, so delegate
  recycling and Library pagination cannot replace the selected representation.
- [`qml/ReviewDecisionFlow.qml`](qml/ReviewDecisionFlow.qml) owns optional next-photo navigation
  after a confirmed rating or flag. It freezes an adjacent target before the write and cancels
  on selection, scope, ordering, or workspace changes. Failure refreshes and undo never advance.
  A keyboard flag or rating in the filmstrip waits for its photo's preview. Navigating away
  before that preview arrives discards the waiting shortcut.
  Review exposes causal decision undo independently of whether a photo remains selected.
- [`qml/ReviewComparisonState.qml`](qml/ReviewComparisonState.qml) and
  [`qml/ReviewComparisonView.qml`](qml/ReviewComparisonView.qml) own the group contact sheet,
  two-pane navigation and linked zoom. Multiselection and similar groups capture exact member
  identities. The overview requests only the current page of small previews, and the pair uses
  the shared progressive viewport. A flag or rating applies to the active visible photo after its
  preview has arrived. Accepted flags drive album membership actions through the existing Library
  decision and album owners. Unavailable members remain represented in the group while their
  previews are pending.
- [`qml/ReviewCullingState.qml`](qml/ReviewCullingState.qml) owns the temporary candidate draft,
  guided pairwise schedule, equal-preference top tier, direct runner-up pool, unresolved skips,
  same-session resumption and exact one-step undo. The backup round preserves the top tier and
  outstanding skips. An all-skip round leaves every candidate undecided.
  [`qml/ReviewCullingArena.qml`](qml/ReviewCullingArena.qml) uses the same viewport as group
  comparison. The keyboard and buttons share a gate that requires both current previews. Start from
  a grouped shortlist or the Gallery candidate menu. Exiting keeps the active pair, and the result
  can be opened in the Library or added directly to a manual album.
- [`src/review_comparison_coordinator.cpp`](src/review_comparison_coordinator.cpp) owns the complete
  Compare lifecycle after cross-workflow admission: exact presentation preparation, decoded-frame
  verification, cancellation, serialized record/forget workers, receipt validation, session-local
  undoability, terminal status, and destruction wait. `ReviewController` preserves the public Qt
  properties, methods, and signals while routing only the stable boundary. Its
  [`tests/review_comparison_coordinator/`](tests/review_comparison_coordinator/) suite keeps
  presentation, evidence, receipt-validation, and failure/lifetime contracts independently
  navigable behind one registered runner.
- [`src/review_decision_coordinator.cpp`](src/review_decision_coordinator.cpp) owns the complete
  append-only flag/rating mutation lifecycle after cross-workflow admission: current-state
  resolution, serialized backend writes, authoritative refresh after failure, receipt validation,
  causal session-local undo, localized status, and destruction wait. `ReviewController` projects
  accepted states into the Library model and arbitrates its shared decision/status channel. The
  responsibility-named
  [`tests/review_decision_coordinator/`](tests/review_decision_coordinator/) suite keeps admission
  and projection, failure and undo, and lifetime contracts independently navigable.
- [`src/review_photo_inspection_coordinator.cpp`](src/review_photo_inspection_coordinator.cpp) owns
  the complete asynchronous selected-photo lifecycle: exact request coalescing, terminal failure,
  explicit retry, and presentation. Its
  [`review_photo_inspection_session.hpp`](src/review_photo_inspection_session.hpp) child owns only
  independent request generation and stale-completion rejection; neither contract observes the
  Library page generation. Focused coordinator and session tests cover rapid reselection, clear,
  failure/retry, and same-identity refresh.
- [`src/review_focus_detail_coordinator.*`](src/review_focus_detail_coordinator.hpp) owns the
  cancellable Review detail request. An explicit filmstrip viewport takes priority over the
  sidebar's 384-pixel camera focus crop. Both consume the current photo Recipe through
  [`src/edit_task_runner.cpp`](src/edit_task_runner.cpp) and its level-zero geometry.
  [`src/review_focus_detail_provider.*`](src/review_focus_detail_provider.hpp) retains the
  current bounded region for asynchronous QML image delivery.
- [`src/review_library_metadata_coordinator.cpp`](src/review_library_metadata_coordinator.cpp)
  keeps metadata reads, manual corrections, batch capture-time and coordinate preview/apply, GPX
  parsing/preview, and confirmed batch application off the GUI thread. Decoder EXIF remains the immutable
  observation; the Catalog materializes an indexed effective projection, so rescans preserve user
  corrections and Library sort/facets use the corrected time and location. The Catalog also
  derives the Chinese lunar month, day, and leap-month identity only when that effective capture
  day changes; Library interaction compares those compact indexes instead of converting the photo
  set on demand.
- [`src/review_source_health_coordinator.cpp`](src/review_source_health_coordinator.cpp) owns the
  complete Library source-health review lifecycle: serialized health refreshes, scan-scoped
  missing-location paging, stale-page rejection, asynchronous source removal, identity-first
  user-selected relink workers from scan evidence, a current unavailable grid location, or a whole
  configured source, all-location confirmation before batch photo removal, localized status, and
  destruction wait. Each refresh also consumes
  [`src/library_source_quick_probe.*`](src/library_source_quick_probe.hpp), a decode-free recursive
  supported-file count that marks folders whose live inventory differs from the Catalog and lets
  the user admit a full scan only where needed. A successful proof emits the
  adopted containing source root to the ordinary import coordinator, which scans the complete
  folder only after every safely matched photo has been attached. A wholly unavailable source is
  retired only when all of its missing originals match the selected replacement tree; a partial
  recovery leaves the old source active and reports the unresolved count. Those proof transactions
  are deliberately not published as completed-scan evidence.
  Folder scanning otherwise only requests a health refresh at its terminal boundary and does not
  share this state machine. The responsibility-named
  [`tests/review_source_health_coordinator/`](tests/review_source_health_coordinator/) suite covers
  refresh coalescing and projection, review switching/closing and keyset continuation, plus relink
  admission, receipts, errors, and lifetime.
  [`review_source_health_backend_contract_test.cpp`](tests/review_source_health_backend_contract_test.cpp)
  additionally runs two completed scans through the real desktop session, pages the resulting
  missing-location evidence, rejects a wrong candidate, then proves that an older identity-less
  import recovers both the selected photo and its same-directory sibling before scanning the
  explicitly selected replacement folder. It also proves whole-source replacement retires the
  unavailable root without duplicate photos, and completed-scan reconciliation archives only the
  originals that remain unavailable.
- [`src/review_source_availability_monitor.*`](src/review_source_availability_monitor.hpp) owns
  transient runtime checks for originals represented by the currently loaded local Library rows.
  It snapshots exact photo/location/path tuples, probes only filesystem metadata off the UI
  thread, and updates the existing card/selection availability role when a file is deleted, moved,
  restored, or the application becomes active again. Periodic checks pause while Shadow is
  inactive. The same owner provides the explicit synchronous path confirmation used immediately
  before Precision admission. It never rescans a folder, decodes a RAW,
  changes Catalog evidence, or applies a late observation after relink. The separate source-health
  coordinator remains the owner of durable completed-scan evidence and verified relocation.
  Explicit Precision opening additionally performs one synchronous exact-path confirmation through
  `review_controller_library_management.cpp`, closing the race between a user double-click and an
  in-flight monitor result while keeping ordinary heartbeats asynchronous.
- [`src/review_library_query_coordinator.cpp`](src/review_library_query_coordinator.cpp) carries
  Library order with the filter generation and validates an order-typed continuation cursor.
  Future Group By is a separate query dimension: capture month, camera, and lens headers must be
  produced by the indexed Catalog query with a stable group cursor and an explicit within-group
  order, never by regrouping only the currently loaded page in QML.
- [`src/review_library_album_coordinator.cpp`](src/review_library_album_coordinator.cpp) owns the
  complete Library album lifecycle: authoritative album snapshots and selection, serialized
  refresh/CRUD/membership workers, refresh coalescing, deleted-selection invalidation, localized
  terminal status, and destruction wait. `ReviewController` supplies the current smart-album
  filter and reacts only to selection or selected-membership query invalidation. Its
  [`tests/review_library_album_coordinator/`](tests/review_library_album_coordinator/) contracts
  cover projection, smart-query freezing, deduplicated membership, coalescing, failure, and
  lifetime.
- [`src/review_library_facet_coordinator.cpp`](src/review_library_facet_coordinator.cpp) owns the
  generation-bound Capture Month, Camera, and Lens facet projection. It fetches all three bounded
  dimensions from one immutable filter snapshot, rejects stale generations, coalesces refreshes
  onto the latest input, publishes localized failures, and waits for its worker at destruction.
  Its [`tests/review_library_facet_coordinator/`](tests/review_library_facet_coordinator/)
  contracts cover the shared filter/bound, projection, stale replacement, failure, and lifetime.
- [`src/review_travel_collection_coordinator.*`](src/review_travel_collection_coordinator.hpp)
  independently derives the private Daily and Travel navigation projection from all configured
  living-place periods. A photo in one of those cities is ordinary life only when its capture
  month falls in that rule; unknown dates are treated as ordinary life so the two generated
  collections remain complementary. Other resolved places are grouped by country then destination.
  It does not mutate photo metadata. [`qml/ReviewDailyCollection.qml`](qml/ReviewDailyCollection.qml)
  applies the exact ordinary-life predicate, while
  [`qml/ReviewTravelCollections.qml`](qml/ReviewTravelCollections.qml) applies its complementary
  Travel hierarchy.
- [`src/review_library_keyword_coordinator.*`](src/review_library_keyword_coordinator.hpp) owns
  hierarchical taxonomy refresh, selected-photo assignment projection, serialized batch
  mutations, stale-selection rejection, localized outcomes, and destruction wait.
  [`qml/LibraryKeywordPanel.qml`](qml/LibraryKeywordPanel.qml) owns the shared hierarchy,
  assignment, and include-all/exclude-any filter interaction;
  [`qml/LibraryKeywordDialogs.qml`](qml/LibraryKeywordDialogs.qml) owns taxonomy mutation
  confirmation; and [`qml/LibraryKeywordPopup.qml`](qml/LibraryKeywordPopup.qml) is the bounded
  Review entry surface. The Library management view composes the same panel so organization and
  retrieval cannot drift into separate keyword semantics.
- [`qml/LibraryMapWorkspace.qml`](qml/LibraryMapWorkspace.qml) owns the top-level Map presentation,
  its default-collapsed Library-scope navigation, and map-local metadata/album/keyword transient
  surfaces. It consumes Review's authoritative album/filter and photo-selection context, so a
  scope chosen in either workspace is immediately visible in the other. Map pan/zoom remains a
  viewport operation and never mutates that Library scope.
  [`qml/LibraryMapView.qml`](qml/LibraryMapView.qml) owns the map canvas, external search/placement
  controls, and photo-selection routing.
  [`qml/LibraryWebMapSurface.qml`](qml/LibraryWebMapSurface.qml) is the thin Qt WebView host; the
  WebView exclusively owns the visible map rectangle, including basemap, markers, clustering,
  attribution, gestures, and map clicks, so native WebKit content is never overlapped by QML.
  [`src/amap_place_search_service.*`](src/amap_place_search_service.hpp) and
  [`qml/LibraryMapPlaceSearch.qml`](qml/LibraryMapPlaceSearch.qml) separately own authorized AMap
  Web Service search, cancellation, coordinate-boundary conversion, and map recentering; they do
  not own map rendering. While search results, work, or provider diagnostics are visible, the
  search component asks its parent to release the macOS native WebView rectangle; selecting a
  result restores the map in the newly resolved provider context.
  [`qml/LibraryMapProviderOverlay.qml`](qml/LibraryMapProviderOverlay.qml) separately owns provider
  setup guidance and is visible only when the WebView is hidden. The local Catalog, not a provider,
  applies the current Library filter and aggregates effective GPS coordinates through
  [`src/review_library_map_coordinator.cpp`](src/review_library_map_coordinator.cpp); viewport
  requests are bounded, coalesced, stale-safe, and never perform geocoding. Shadow intentionally
  embeds no provider API key. A user-supplied Google Maps JavaScript API or AMap JS
  API key plus security code activates only the explicitly selected provider while the Library map
  is visible.
  On macOS Qt WebView uses the system WebKit implementation; Windows may use WebView2 behind the
  same QML/controller contract. Country,
  administrative-area, and nearest-city enrichment is local by default and never depends on map
  loading. Google precision lookup and place search remain separate opt-in contracts; provider
  results do not alter the basemap.
  [`qml/LibraryMapLocationPlacementState.qml`](qml/LibraryMapLocationPlacementState.qml) separately
  owns one selected photo's placement identity, pending coordinate, explicit confirmation, and
  retryable failure lifecycle. It delegates persistence to the existing metadata coordinator, so
  clicking the map never mutates Catalog state until the user confirms.
  [`src/review_location_completion_coordinator.cpp`](src/review_location_completion_coordinator.cpp)
  separately reads bounded capture-time pages and groups timestamped photos without effective GPS
  into conservative two-hour events. Existing coordinates only become a suggestion when their
  event-local spread is small; the coordinator neither guesses locations nor persists changes.
  [`qml/LibraryLocationCompletionGallery.qml`](qml/LibraryLocationCompletionGallery.qml) owns the
  Gallery-native event review: it presents each conservative time group with its photo previews,
  optional capture range, and reference-folder evidence. It delegates one explicit event to
  [`qml/LibraryLocationBatchDialog.qml`](qml/LibraryLocationBatchDialog.qml), preserving the
  existing preview-then-accept non-destructive write boundary.
- [`src/review_library_organization_coordinator.cpp`](src/review_library_organization_coordinator.cpp)
  owns complete per-photo Like and color-label mutation: cross-workflow admission, current-state
  synthesis, serialized persistence, receipt identity validation, authoritative model projection,
  localized status, and destruction wait. The controller only routes the stable QML calls and
  reacts to a successful projection by updating public signals and any active server filter. Its
  [`tests/review_library_organization_coordinator/`](tests/review_library_organization_coordinator/)
  contracts cover normalization, coupled-state preservation, no-op admission, projection,
  diagnostics, invalid receipts, and lifetime.
- [`src/review_library_query_coordinator.cpp`](src/review_library_query_coordinator.cpp) owns the
  generation-bound Library page and count projection: one immutable active filter, keyset cursor,
  reset debounce/coalescing, page/count workers, stale-result rejection, cursor validation,
  snapshot/prefix/append reconciliation, query status, and destruction wait. `ReviewController`
  supplies filter snapshots and cross-workflow state. Person navigation bypasses typing debounce,
  projects exact photo membership over retained rows immediately, and discards superseded pages
  before they can reach the grid. The coordinator emits only facet,
  decision, status, and work-state boundaries. Its
  [`tests/review_library_query_coordinator/`](tests/review_library_query_coordinator/) contracts
  cover projection, pagination, reset coalescing, stale completion, failures, and lifetime.
- [`src/review_model.cpp`](src/review_model.cpp) owns the photo-keyed Qt row projection, stable QML
  roles, exact-location source-availability application, immutable grid and generation-bound comparison URLs, merged
  local/remote presentation ordering, and reset/prefix/append reconciliation. Its single test runner
  routes to responsibility-named contracts under
  [`tests/review_model/`](tests/review_model/) for roles, mutable Library/decision state, visual
  generations, item-field identity, remote cache residency, cross-source ordering, and snapshot
  membership; executable test bodies do not live
  in the runner or production model.
- [`src/review_shared_grade_coordinator.cpp`](src/review_shared_grade_coordinator.cpp) owns the
  authoritative shared Grade Node snapshot and batch-link boundary: QML target normalization,
  duplicate-photo rejection, complete mutation receipts, localized status, and visible-Library
  invalidation only after an actual update. `ReviewController` retains only the stable public Qt
  routing. Its
  [`tests/review_shared_grade_coordinator/`](tests/review_shared_grade_coordinator/) contracts
  cover snapshot projection, normalized apply calls, partial receipts, admission, and failures.
- [`src/photo_inspection_projection.cpp`](src/photo_inspection_projection.cpp) is the sole
  production mapping from the complete Rust FFI inspection DTO to the desktop DTO.
  [`tests/backend_photo_inspection_contract_test.cpp`](tests/backend_photo_inspection_contract_test.cpp)
  exercises that mapping with distinct sentinel values for every identity, presence flag, unit,
  metadata field, and technical metric, then retains an absent exact-pair test through the real
  Catalog/FFI/backend path.
- [`qml/LibraryAlbumDialogs.qml`](qml/LibraryAlbumDialogs.qml) is the stable album-dialog router.
  [`qml/LibraryAlbumCreateDialog.qml`](qml/LibraryAlbumCreateDialog.qml) owns manual/condition
  creation and form state; [`qml/LibraryAlbumMembershipDialog.qml`](qml/LibraryAlbumMembershipDialog.qml)
  owns selected-photo admission and Manual Album choice;
  [`qml/LibraryAlbumManageDialog.qml`](qml/LibraryAlbumManageDialog.qml) owns rename and delete
  escalation; and [`qml/LibraryAlbumDeleteDialog.qml`](qml/LibraryAlbumDeleteDialog.qml) owns the
  explicit destructive confirmation. The album coordinator remains the authoritative owner of
  data, selection, and mutations behind the stable controller facade.

Import progress reports discovered/catalogued files and queued preview checks without a separate
counting walk. Exact completed, decode-failure, preview-failure, and cancelled-job counts are
terminal summaries. Loaded photos support flags, ratings, undo, paging, and opening Precision
during import. The initial empty window gives available previews priority. Later updates fill
already-visible rows in place and append discoveries until the terminal refresh restores the
configured sort. When an in-flight page carries an older decision, projection keeps
the newer local ledger head for the grid and undo session. Compare evidence writes and Add Folder still wait for
the terminal refresh. Stop Import shares one cooperative token across enumeration and queued
decode jobs. Registered assets remain durable, queued jobs skip provider work, and the in-flight
provider call can finish. The filesystem journal may already be completed if the user cancels
during preview preparation.

When a page or the minimum refresh interval delays a ready preview, the import coordinator
rechecks publication on the next polling ticks. The progress indicators observe only new snapshots.

When the preferred cached visual is JPEG, the core also queues a maximum-512-edge
display-luma observation on a separate bounded single-worker actor. Catalog commits
it only against the exact current source/artifact and algorithm/preprocessing
revision. The selected-photo sidebar shows mean and percentile luma,
near-black/near-white fractions, two scale-sensitive detail proxies, and the input
and analyzer revisions. These are single-photo display-proxy facts: the grid does
not turn them into quality badges, sorting, Picks, or Rejects, and the application
does not automatically compare, rank, or infer across differently
authored/preprocessed proxies.

## Review Decision Ledger vertical slice

Review exposes two independent manual fields for each logical photo: an
`Unflagged` / `Picked` / `Rejected` flag and a zero-through-five rating. `P`, `U`,
and `X` set the flag; `0` through `5` set the rating. Grid badges and stars are
projections of Catalog state, not inferred quality labels. Multiple loaded
representations of the same photo update together.

Each real full-state transition appends one immutable `Human` event with a global
sequence, UUIDv7 identity, timestamp, before state, and after state. Canonical
JSON, a BLAKE3 digest, indexed columns, foreign keys, and update/delete triggers
protect the ledger. The current table stores only each photo's forward-moving
head pointer. A write compares both the expected head and complete before state;
stale or no-op commands append nothing.

Undo is another transition to the prior state, never a deletion or head rewind.
The desktop session enables it only while the authoritative flag, rating, and
head sequence still equal the original command's after state. An intervening
external `Picked → Rejected → Picked` history therefore remains visible and
cannot be overwritten merely because the final values happen to match.

This ledger is deliberately separate from AI feedback. The current UI records
human state only; it does not create feature snapshots, train the preference
head, synthesize pairwise examples, or grant a model write access to Pick,
Reject, or rating. Color labels, bulk mutation, decision filtering, and durable
cross-session command undo remain follow-up work.

Precision can preview a bounded Camera Raw XMP develop subset and import the
accepted values as one new photo-local Grade Node. The preview separates mapped,
ignored, and invalid fields before mutation. This is an approximate format
mapping, not XMP round-trip support: absolute source white balance, curves,
profiles, structured masks, and other parameters without a stable local
equivalent remain explicit non-imported fields. The scalar subset includes eight-band HSL
fields, mapped approximately to Shadow's perceptual Color Mixer; Adobe color-wheel and curve
semantics are not treated as equivalent.

[`src/edit_interchange_controller.*`](src/edit_interchange_controller.hpp) also owns the
versioned `.shadowrecipe` file boundary. Export serializes the complete current immutable Recipe
snapshot (or a selected Grade Node) and publishes the JSON document atomically. Version 2 embeds
bounded, content-verified LUT text; managed masks and AI completion patches remain local dependencies.
File reading, resource validation, and export packaging run off the GUI thread. Import first
validates the document digest and current desktop Recipe shape, then previews a conservative
cross-photo projection. Applying replaces only the destination photo's Grade Node list as one
undoable transaction. It keeps portable normalized masks, assigns fresh independent node
identities, detaches shared-library links, installs bundled LUTs into the destination's managed
store, omits unbundled path-bound LUTs from legacy files, and leaves the destination's
Foundation, RAW denoise, Repair, Completion, Liquify, and Canvas stages unchanged. A managed-raster
node is imported bypassed rather than turning its local adjustment into a global adjustment; its
source pixels are never reused. The dialog reports each omitted or disabled category before the
user accepts the replacement. QML never interprets Recipe JSON or mutates the edit stack directly.

The **Import / export grading** menu also opens [`qml/LutExportDialog.qml`](qml/LutExportDialog.qml).
[`src/lut_export_controller.*`](src/lut_export_controller.hpp) owns a frozen grading snapshot,
cancellable background generation, loss acknowledgement, and atomic `.cube` saving. The exporter
keeps unmasked color operations in node order with their node strength. It explicitly omits spatial
and source operations, including the spatial controls that share the Color Grading execution pass.
17³/33³/65³ tables use linear-sRGB input and output over the input domain [0, 1]; output values retain
negative and super-white headroom. Independent RGB probes report interpolation errors for included
operations only. They neither measure omitted effects nor establish a worst-case error bound.

When an imported Recipe contains semantic masks, the same dialog first adapts those masks to the
destination photo. It presents overall and per-item progress, keeps cancellation and retry visible,
and applies the ordinary all-node import only after every semantic item is ready. A partial result
requires an explicit choice to import the available Grade Nodes; any node containing an unavailable
semantic item is excluded as a whole rather than silently losing one mask component. Runtime
unavailability is presented as an Infer Runtime or local-model readiness issue, without exposing
provider diagnostics in the dialog.

## Review comparison and culling

Ordinary comparison is a browsing capability, not a judgment. Review places two repeatable cached
visuals side by side, initially the selected photo and its adjacent visible result. The two panes
navigate independently within the current Library order. There is intentionally no 1/2/4 layout,
no winner action, and no metadata or learning write coupled to this view.

The selected-photo similarity action uses Infer Runtime image embeddings to suggest a temporary
group from nearby Review photos. Capture timestamps, when both are available, exclude photos more
than two minutes apart; otherwise a bounded path-order neighborhood supplies candidates. Up to
twelve neighbors are ranked by relative image similarity, with the anchor first. The group appears
as a collapsed gallery section that can be expanded and opens directly in ordinary two-pane
comparison; pane arrows then stay within that group. Clearing releases the session result.
Similarity is not calibrated duplicate
confidence or an aesthetic judgment, and no rating, flag, or photo metadata is written.
The separate candidate-grouping task can snapshot selected photos or the loaded, filtered view,
or page the current Manual Album. It checks at most 240 photos per run and links reciprocal nearby
similarity candidates into temporary stacks of up to twelve. A Qt worker reports completed/total
progress; pause waits for the current inference request, resume uses the same in-memory scope,
and cancel invalidates the current provider token. The result is session-only. Album members not
yet loaded in the gallery need to be loaded before they can enter the comparison view. Recent
Imports opens the last completed import that added photos.

Culling is a separate temporary workflow. A user explicitly gathers candidates, enters a focused
1:1 duel, and repeatedly chooses the better photo, declares a tie, skips a pair, or undoes the last
choice. One linear winner-stays pass identifies the top choice and retains only its direct losses as
a compact runner-up pool. It deliberately does not fully rank eliminated photos; if needed, the user
can refine that pool with another bounded pass. Results are advisory session state: selecting a
result returns to the ordinary Library selection, where Like, rating, Pick, or Reject remains a
separate deliberate action.

## Review Compare Evidence backend

The backend can place two already cached visuals side by side and ask for one explicit
`PairwiseOutcome`: `LeftPreferred`, `RightPreferred`, `KeepBoth`, `KeepNeither`,
or `CannotCompare`. Recording an outcome appends one human-feedback event in the
`Global` learning scope. It does not mutate either photo, assign a Pick/Reject,
or silently infer a label from merely opening or leaving the comparison. The ordinary
comparison and candidate duel deliberately do not invoke this exact-evidence contract; it remains
available for a future explicit feedback-capture surface.

Undo is deliberately non-destructive. It appends a forget fact targeting the
source feedback event; it does not update or delete that event. The evidence
counter shown by this first UI covers active, not-forgotten events from the
current application session, not a lifetime evidence total or a count of
model-training examples.

This is an evidence-capture surface, not a learned recommender. The presentation
records neither a group nor an active model, and both candidates currently carry
no feature snapshot. There is therefore no input with which to train the existing
preference head, no personal score, and no automatic ranking change.

Visual identity is no longer inferred from a photo or representation at click
time. Each Review row receives a session-authenticated opaque handle containing
the exact Catalog artifact selected for that page. Entering Compare creates two
purpose-specific request tickets. The image provider loads the frozen records'
verified content-addressed bytes, normalizes successful Qt decodes to
non-premultiplied RGBA8888, hashes only `width × 4` bytes from each row with
SHA-256, and returns those same frames to Qt Quick. Both frame receipts and QML
`Image.Ready` must agree with the pending presentation before an outcome can be
recorded. The feedback event freezes the full source/artifact identity, decoder
and surface revision, requested and decoded dimensions, pixel format, and frame
hash. It never re-queries the preferred visual during load or commit, so a later
artifact A → B change cannot rewrite historical evidence.

This provenance boundary ends at the normalized decoded frame. It does not claim
to preserve display ICC, GPU scaling, the window's final raster, or physical
screen pixels. The pre-release catalog has one supported development schema, v1.
Schema changes replace that shape and require resetting old local development
data; Shadow does not accumulate migration or compatibility chains before its
first stability promise.

Available display-luma observations may appear alongside each photo as parallel
technical facts. The UI does not subtract them, name a winner, or use them to
justify the human outcome. Camera-embedded previews and Shadow-generated proxies
can differ in upstream resizing, sharpening, tone, and color treatment, so their
metrics are not necessarily comparable even when the final analyzer revision is
the same. Their current Catalog revisions remain visible in the UI, but this
slice does not yet copy the separate technical-observation payload into the
feedback event.

## macOS development

The fixed import benchmark uses a fresh profile and registry per run, a 1440 × 900 window, exactly
384 loaded photos, and source rows 288, 192, 96, 0. Each step waits for the real QML thumbnail's
generated proxy. It records this wait separately from total import time and GUI peak RSS. Pass
`--seed-catalog` only for a prepared scratch catalog: its copied metadata/order are retained while
decode snapshots and visual artifact references are cleared in the copy. Source photos stay read-only.

```sh
python3 scripts/benchmark_bulk_import.py run --app /absolute/Shadow.app \
  --source /absolute/corpus --seed-catalog /absolute/scratch/catalog.sqlite \
  --output /private/tmp/import-fifo --fifo
python3 scripts/benchmark_bulk_import.py run --app /absolute/Shadow.app \
  --source /absolute/corpus --seed-catalog /absolute/scratch/catalog.sqlite \
  --output /private/tmp/import-visible
python3 scripts/benchmark_bulk_import.py compare \
  /private/tmp/import-fifo/result.json /private/tmp/import-visible/result.json
```

Use the same linked app for both policies. `--fifo` only disables viewport hints inside the opt-in
fixed benchmark; ordinary imports prioritize visible photos. The complete bundle (including the RAW
helper), corpus bytes/timestamps, seed identity, machine, page count, window size/display scale, and selected
photo identities must match before comparison. Bundle and corpus must also stay unchanged within
each run. Use an optimized build for timing; `--profile-launch-context debug` still isolates every
run from the daily Library. These are measured
observations rather than universal timing budgets; the event-loop p95 is a histogram upper bound.
Run the two policies sequentially without concurrent builds. The legacy continuous-wheel smoke
remains a functional stress test, not a comparable performance workload.

The API baseline is Qt 6.11.1, matching the current stable development runtime.
Shadow follows the latest stable Qt minor instead of preserving compatibility
with an older baseline: upgrades advance only after the native build, QML lint,
desktop lifecycle smokes, and macOS/Windows visual checks pass. The current
Homebrew environment uses the smaller Qt 6.11 component set instead of the full
`qt` meta-package:

```sh
brew install qtdeclarative qttools
cargo xtask desktop-build
open build/desktop-dev/apps/desktop/Shadow.app
```

Every `desktop-build`, `desktop-check`, and `desktop-release` first runs the exact translation
contract. It re-extracts production messages from `qml/` and `src/`, requires the Simplified
Chinese catalog to have exactly one finished, non-empty entry for every message and no stale
entries, verifies placeholder multiplicity, and compiles the result with `lrelease`. Run
`cargo xtask desktop-i18n-check` directly when changing UI text or translations.

Offline country/administrative-area/city lookup uses a prepared GeoNames index. Download
`cities500.zip`, `countryInfo.txt`, and `admin1CodesASCII.txt` from the official
[`export/dump`](https://download.geonames.org/export/dump/) directory into one external source
folder, then prepare and bundle the deterministic index:

```sh
python3 scripts/prepare_geonames_city_index.py \
  --source-dir /absolute/geonames-source \
  --output /absolute/shadow-geonames-cities-v1.tsv \
  --dataset-version geonames-YYYY-MM-DD
cmake --preset desktop-dev \
  -DSHADOW_GEONAMES_CITY_INDEX_PATH=/absolute/shadow-geonames-cities-v1.tsv
```

The index header includes a SHA-256 identity over all three exact source files. Preparation never
contacts the network, and the application never uploads coordinates unless the user separately
allows Google precision lookup. Canonical `run_debug.sh` promotion requires both the index and its
GeoNames attribution notice, so the normal developer entry cannot silently regress to an empty
location provider.

For the everyday complete debug refresh, prefer
`scripts/build_and_promote_debug.sh`. It records the required GeoNames index as an explicit
external bundle input, builds only the launchable desktop targets, runs both application
startup smokes, and then atomically advances `current-debug`. The full `desktop-build` command is
deliberately broader: it also builds the desktop contract executables and remains the integration
or CI command.

The development preset keeps assertions and debug-friendly native code. Use the
optimized preset for interactive photo editing and performance measurements:

```sh
cargo xtask desktop-release
open build/desktop-release/apps/desktop/Shadow.app
```

The daily workflow smoke normally builds and uses the external `desktop-release` preset. To
validate an already-built task-private bundle without touching the shared default build directory,
set both `SHADOW_DAILY_USE_SKIP_DESKTOP_BUILD=1` and the absolute external
`SHADOW_DAILY_USE_DESKTOP_EXECUTABLE=/path/to/Shadow.app/Contents/MacOS/Shadow`. Relative paths and
paths inside the source tree are rejected.

`shadow-desktop_qmllint` is generated by `qt_add_qml_module`. A headless startup check is available for CI and local diagnosis:

```sh
QT_QPA_PLATFORM=offscreen SHADOW_DESKTOP_SMOKE_TEST=1 \
  build/desktop-dev/apps/desktop/Shadow.app/Contents/MacOS/Shadow
```

`shadow-desktop-map-workspace-startup` additionally enters the packaged Map page, verifies that
its Library-scope sidebar starts collapsed, and activates the real title-level scope affordance to
prove that the shared navigation becomes visible.

`SHADOW_DESKTOP_SCAN_FOLDER=/absolute/folder` optionally starts one scan after launch. It is intended for local visual regression and does not bypass the folder picker in normal use.

Non-Release desktop builds can scan the ignored
`local-reference/sample-assets/raw/` fixture folder by setting
`SHADOW_DESKTOP_AUTO_SCAN_SAMPLES=1` when no explicit
`SHADOW_DESKTOP_SCAN_FOLDER` is supplied. This is deliberately opt-in so a
normal debug launch cannot silently restore a Library folder the user removed.
The import is idempotent and remains limited to source fixtures, preventing
generated `raw-probe/` JPEG/PGM/PPM artifacts from entering the Library.
Release builds never embed or scan this repository-local path.

`SHADOW_DESKTOP_DATA_ROOT=/absolute/folder` overrides the local Catalog/cache directory for isolated smoke tests. Normal launches continue to use Qt's per-user application-data location.

Adding `SHADOW_DESKTOP_STREAMING_SCAN_SMOKE=1` proves that both the Review model and QML Grid become non-empty while `scanning` is still true, then requires `refreshing` to settle only after the terminal stable-prefix refresh. `SHADOW_DESKTOP_CANCEL_SCAN_SMOKE=1` requests cooperative cancellation after live progress begins and likewise waits for the final Library refresh before accepting a `cancelled` terminal snapshot. After a completed scan, launch the same isolated data root without `SHADOW_DESKTOP_SCAN_FOLDER` and add `SHADOW_DESKTOP_REOPEN_LIBRARY_SMOKE=1` to prove that the persisted Library appears without rescanning.

`SHADOW_DESKTOP_CULLING_NAVIGATION_SMOKE=1` adds the [navigation workload](src/desktop_smoke/culling_navigation.cpp)
to `SHADOW_DESKTOP_BULK_IMPORT_SMOKE=1` and `SHADOW_DESKTOP_BULK_CULLING_WORKLOAD=1`. It records
first and next viewport readiness at 80 percent of the visible cards, then measures 16 Right-arrow
steps and verifies four committed picks. When the wheel stops short, the workload measures a
full-viewport position separately. An inactive test window uses the visible Pick button.

`SHADOW_DESKTOP_CULLING_BURST_SMOKE=1` selects the [rapid navigation workload](src/desktop_smoke/culling_burst.cpp).
It records wheel reversals, the ready-card fraction after full-viewport steps, immediate and
page-delayed arrow cadence, the final frame, and exact committed marks during import.
The import receipt includes the longest GUI polling interval through the terminal refresh,
covering pauses that fall outside the individual wheel-response samples.

With the reference-to-delivery smoke, `SHADOW_REFERENCE_STALL_PROBE=1` emits a bounded live event
for a long GUI polling gap with window exposure, focus, and the last Qt scene graph phase.

With at least one configured, populated remote mirror, `SHADOW_DESKTOP_REMOTE_LIBRARY_SMOKE=1`
checks the packaged All Photos badge, remote rows in the gallery, and restoration through the
QML All Photos action after a local-only camera filter. System collection counts combine local
Catalog totals with deduplicated remote logical photos, including cached offline mirrors;
remote rating and Like changes update the corresponding global counts.

Adding `SHADOW_DESKTOP_OPEN_FIRST_EDIT=1` to a smoke run waits for the first scanned Review item, opens it through the real Precision controller, renders its processed linear-light RGB edit preview, validates all four 256-bin histogram sums and clipping bounds, and fails after 30 seconds if no generation-matched preview and analysis reach QML.

Adding `SHADOW_DESKTOP_METAL_PREVIEW_SMOKE=1` to that edit smoke performs two real slider
transactions around a root scene-graph invalidation/recreation. Both live generations must import
owned Metal textures, retain their frame owners after factory destruction, advance to the recreated
epoch, and record exactly one import for the one active surface in each epoch, with zero RGB
materializations, CPU uploads, or fallback reasons before the gesture ends. The phase reset
distinguishes that legal post-recreation import from an illegal hidden same-epoch duplicate.
`SHADOW_DESKTOP_SOFTWARE_PREVIEW_SMOKE=1` is the corresponding software-adaptation contract:
Qt retains its CPU scene graph across `releaseResources()`, so the smoke re-shows the window and
requires exactly one named materialize/upload fallback for the active surface in each phase, with
no native import.

Adding `SHADOW_DESKTOP_RAPID_PREVIEW_SMOKE=1` runs 96 rapid exposure samples through the same edit
session and requires the final settled preview pixels and histogram to belong to the last requested
generation. Add `SHADOW_DESKTOP_RAPID_PREVIEW_POINTER=1` to drag the packaged Exposure slider
through its real pointer gesture. Set `SHADOW_DESKTOP_EDIT_SOURCE_PATH=/absolute/source/path` to select the exact scanned
Review item used by an edit smoke instead of relying on Library order.

Adding `SHADOW_DESKTOP_REQUEST_BEFORE=1` to that edit smoke waits for a second, lazily requested
colour-neutral baseline with the current composition and its independent analysis sidecar.
This exercises warm decoded-session reuse without treating the baseline as unprocessed sensor data.

With two local photos in an isolated scanned folder, `SHADOW_DESKTOP_EDIT_NEIGHBOR_SMOKE=1`
alongside `SHADOW_DESKTOP_SMOKE_TEST=1` and `SHADOW_DESKTOP_OPEN_FIRST_EDIT=1` waits for the
adjacent source to be prepared, clicks the packaged Precision next-photo control, then returns
through the previous-photo control. Both settled frames must belong to their selected photos.
The background worker remains read-only;
use a task-private `SHADOW_DESKTOP_DATA_ROOT` for the Catalog created by the smoke.

`SHADOW_DESKTOP_BEFORE_COMPOSITION_SMOKE=1` additionally crops and rotates the selected photo,
reads both frames back through the provider to verify matching dimensions, then changes
exposure and requires the same Before generation to remain cached. Use an isolated
`SHADOW_DESKTOP_DATA_ROOT`: this probe deliberately edits its selected photo.

Adding `SHADOW_DESKTOP_GRADE_STACK_SMOKE=1` to the first-edit smoke runs a real
three-Grade-Node controller round trip: add, edit, duplicate, reorder, bypass,
render, save, close, reopen, and verify stable Grade Node order and identities,
parameters, and bypass state. Use a fresh
`SHADOW_DESKTOP_DATA_ROOT`; the smoke intentionally creates a named Recipe
version plus its atomic Library-wide commit in that isolated Catalog.

Adding `SHADOW_DESKTOP_FULL_DETAIL_SMOKE=1` to the first-edit smoke enters the
real level-zero detail path at the image center, prepares one bounded full-size
LibRaw reference-RGB session, renders the visible adaptive tile grid, assembles
one atomic RGB8 viewport presentation, and reads the complete generation-bound
grid back through the Qt image provider as display-sRGB. When
`SHADOW_DESKTOP_REQUEST_BEFORE=1` is also present, the same runner accepts
Current, Before, and full detail in sequence. It does not save a Recipe, tile
artifact, or Catalog fact.

Adding `SHADOW_DESKTOP_RECORD_FIRST_COMPARISON=1` to a smoke run with at least
two visuals prepares a real Compare presentation, requests both exact frames
through the image provider, confirms their receipts, and records a left-preferred
event. `SHADOW_DESKTOP_FORGET_RECORDED_COMPARISON=1` then appends its forget fact
before exit. Use a fresh `SHADOW_DESKTOP_DATA_ROOT` when inspecting the resulting
single event and fact in isolation.

Adding `SHADOW_DESKTOP_SET_FIRST_DECISION=1` to a smoke run waits for the first
Review row and records a real `Picked` decision while preserving its rating.
`SHADOW_DESKTOP_UNDO_FIRST_DECISION=1` then appends the inverse event before exit.
Use a fresh `SHADOW_DESKTOP_DATA_ROOT` to inspect the resulting two-event ledger
without changing a normal local Catalog.

The model fetches 96 metadata rows per page and requests another page near the end of the grid. Import publishes the first catalogued item immediately at the core boundary, then Qt polls at 150 ms and throttles live prefix reconciliation to at most every 400 ms with a 16-item stride. Pagination stays closed while paths are arriving. The terminal refresh reads stable pages from origin until it covers all keys that were already presented, so it neither drops a loaded tail nor resumes from a cursor whose preceding rows were not actually shown. An intermediate live-page failure cannot consume this terminal refresh; one explicit final attempt still runs. If that attempt fails, existing rows remain visible, pagination stays safely closed, and Add Folder or reopening Shadow can retry. Page membership is accepted before total/cursor/has-more metadata is committed. The keyed model update uses insert/move/remove/data-change signals rather than repeated model resets, preserving retained persistent indexes and avoiding unnecessary thumbnail reloads.

## Precision vertical slice

Double-clicking a Review item opens a real non-destructive Precision workspace:

```text
Qt sliders / named-version actions
  → EditController (debounce, generations, stale-result rejection)
  → shadow-desktop-bridge (Catalog-owned photo/source validation)
  → supported working Recipe + complete transient edit settings
  → ordered 1..16 layer typed render plan
  → per layer: Exposure → Contrast → [Tone Curve] → RGB Channel Gain → Saturation
  ├─ FIT / sub-100%: reusable 1200-edge processed linear-light RGB proxy (sRGB primaries)
  │    → pre-JPEG RGB/luma histogram + pre-clamp clipping sidecar
  │    → JPEG provider
  └─ 100%+: one immutable full-size u16 processed-linear RGB source (sRGB primaries) → display-encoded RGB8 tiles
       → one atomically published viewport image
```

Precision exposes an ordered stack of one through sixteen user-facing Grade Nodes. A Grade Node is one complete adjustment layer: its Light, Tone, and Color controls travel together. The left panel supports add, duplicate, delete, move, select, and enabled/bypassed operations; the final executable Grade Node cannot be deleted. The selected Grade Node's inspector exposes every current adjustment and one instance-local strength control. Strength evaluates the graph once and performs one layer-boundary blend; zero bypasses the graph without deleting its settings, masks multiply the same coverage, and no photographic blend-mode surface is exposed. Recipe v1 still lowers each Grade Node to a canonical four-Render-Op chain when its curve is absent and a five-Render-Op chain when the optional Tone Curve is present. Those Render Ops are execution details, not separate user nodes. Duplicate copies values, curve, strength, and bypass state but receives a new Grade Node identity and five new Render Op identities. Reorder and bypass retain every existing identity and payload.

The controller treats the complete ordered stack—every stable identity, bypass flag, Basic parameter, Tone Curve payload, the independent AI RAW Denoise node, and Foundation intent—as one edit-settings value. The Qt/CXX projection preserves the path-free AI RAW denoise enabled/model/strength tuple separately from RAW white balance and optics; cache locations and materialization state remain runtime-only. Structural commands and bypass toggles are discrete session-undo transitions; sliders and curves coalesce into gestures, including the photo-local denoise-strength gesture. These undo/redo steps are deliberately separate from durable history. After a short idle debounce, every real edit writes an immutable Recipe snapshot and atomically advances only that photo's `working` ref. Closing Shadow waits for this autosave instead of asking the user to discard changes.

Creating a named version first validates stack-wide identity invariants, then stores an immutable Recipe v1 compatibility leaf inside the content-addressed Library tree. The per-photo compatibility Recipe commit and the Library-wide commit, `heads/main`, and both named-version refs publish in one SQLite transaction with mandatory compare-and-swap guards. A Library commit therefore names one comprehensive root that can include photo edits, shared Grade Node heads, masks, Styles, and output state; it is not a collection of unrelated per-slider commits. Autosave commits intentionally create no named ref and do not advance `heads/main`, so the Versions panel remains a concise list of human-created checkpoints. Object packs may be written before publication, but a stale CAS leaves them unreachable and rolls back both commits and every ref movement. Loading an older photo version creates only an in-memory draft and never moves either durable head. Editing that draft produces a new autosaved working branch; creating a named version from it advances from the latest Library root, so newer photo commits and unrelated Library state are not rewound.

Valid persisted curves contain 2 through 256 finite points with exact x endpoints at zero and one and strictly increasing x. They are loaded without clamping. Direct authoring is narrower by design: at most 32 points, y in `[0, 1]`, and an x gap of at least `1/4096` between neighbors; endpoint x positions are fixed. An extended-range, oversized, or too-tightly-spaced legacy curve remains preserved and visible but view-only. `Reset Curve` remains explicitly available to remove the selected Grade Node's curve Render Op without changing its other controls. Each Grade Node may own one piecewise-linear tone curve; this does not implement parameter curves, independent RGB channel curves, or the full Lightroom curve surface.

Precision also keeps a bounded, in-memory undo/redo history for the current edit session. All updates between a slider press/release or one curve-point drag are coalesced into one meaningful full-stack step; Grade Node add/duplicate/delete/reorder/bypass, point add/remove, curve reset, Grade Node reset, and revert are undoable transitions. Grade Node selection is transient UI state and does not make the Recipe dirty. Opening a photo or loading a saved version as a draft clears session history. Autosave preserves this session history; a named version establishes a new durable checkpoint and clears it. Standard Undo/Redo shortcuts use the platform mapping (`Cmd+Z` and `Cmd+Shift+Z` on macOS), with visible controls in the preview toolbar.

`edit_history_snapshot.hpp` keeps the immutable Recipe content anchor with each session undo/redo snapshot, so managed masks remain recoverable after an intervening autosave removes them from the working head. Autosave updates the CAS head separately and preserves the anchor of any newer draft.

Each durable version row summarizes its parent-relative Recipe diff. Renderer-backed controls use readable labels such as `Exposure · Tone Curve · Saturation`; curve edits, additions, and resets share the stable `Tone Curve` change label, while topology and future adjustment types use semantic fallbacks without exposing internal parameter keys or commit identifiers. The current-version badge and exact parent count remain visible beside that summary.

RAW preparation is cached for up to two recent `(representation, source fingerprint, edge)` sessions. A slider, point-curve, structure, reorder, or Grade-Node-visible update reruns the render plan and JPEG encoder; it does not reopen or decode the RAW. For a bounded AI RAW preview, strength also rebinds the retained original/full-strength-AI Camera RGB bases in memory; it does not reread `.shadowrawf`, reopen the source, rerun the model, or mix the full-resolution artifact. Once AI RAW denoise is active, a settled overview no longer speculatively prepares the hundreds-of-MiB 1:1 source; only an explicit detail viewport request pays that cost. Undo and redo restore the complete working stack through the same generation-checked preview path. Continuous gestures use a leading-edge 16 ms throttle: they cannot postpone the first frame indefinitely. A render in flight does not disable controls; a newer revision is queued while the prior render finishes, and a completed same-photo intermediate frame may be presented without declaring the generation settled. Only the exact latest generation publishes histogram state or the current-status message. A deliberately hidden selected Grade Node is different—the controls remain visible but read-only and dimmed so its preserved values stay inspectable. Preview buffers are bounded, rebuildable, and never become Catalog facts. Shared sliders reset to their declared default on double-click; adjustment sliders preserve one undoable gesture, while amount controls such as AI strength fill from the logical minimum rather than painting backward from their reset value.

Every accepted warm-preview render now carries a transient analysis sidecar from the exact same Recipe execution and generation. The right inspector overlays 256-bin display-encoded sRGB R/G/B histograms and a fixed-point encoded Rec.709 luma outline computed from the uncompressed RGB8 proxy immediately before JPEG encoding. Shadow/highlight badges count pixels for which any edited processed-linear working-RGB channel is strictly below zero or above one before output clamping; exact zero and one are legal. Current and neutral Before have independent slots, and the panel remains dimmed as Updating or Stale until its generation matches the `Image.Ready` frame. This is complete-warm-proxy output analysis, not sensor-domain exposure, a full-resolution/viewport scope, or durable Catalog/Recipe/AI evidence. Nonlinear Tone Curve statistics remain an interactive proxy approximation for the same reason as the FIT image.

Before/After comparison uses two independently generation-checked preview slots. `After` is the current working stack; `Before` is the neutral import baseline produced by the same decoded processed linear-light RGB working proxy with one default enabled Grade Node and no Tone Curve. The backend enforces that neutral contract regardless of the caller's Grade Node count, order, bypass states, parameters, or curves. It is rendered only after the user first requests it and only after the latest current preview settles.

`FIT` and `100%` now have distinct meanings. FIT keeps the bounded warm proxy;
100% maps one processed photo pixel to one physical display pixel using Qt's
device-pixel ratio. Entering 100% lazily prepares a separate immutable full-size
16-bit processed-linear RGB reference buffer in sRGB primaries, capped at 512 MiB per retained source and cached
for only the active Catalog representation/fingerprint. The limit does not
claim to include LibRaw's transient decode allocations. A typical 45 MP
three-channel source retains about 260 MiB. It is not converted into one full-size float image: the backend
converts and executes the same complete Recipe only for the current level-zero
tile grid. Normal viewports use 512×512 tiles; viewports wider or taller than
4096 source pixels use 1024×1024 tiles so 5K/6K displays do not silently receive
a partial detail surface. Requests remain explicitly bounded to 8192 pixels per
axis. Tiles are tightly packed RGB8 rather than separately encoded
JPEGs; Qt receives one stitched viewport presentation, avoiding tile codec and
partial nonlinear-curve seams. Requests are rejected before a cold decode if
their worst-case grid exceeds 100 tiles; the assembled RGB presentation is
limited to 96 MiB and stays on the worker path. Qt's image provider retains that
same immutable byte storage instead of making another full viewport copy. The warm proxy remains underneath during cold
decode, pan, stale-result rejection, and errors.

Full detail has an independent `{photo, Recipe revision, viewport revision}`
acceptance contract at both controller and image-store boundaries. Changing a
photo or edit invalidates it immediately. Starting a pan hides the current
presentation; only the final viewport is queued after movement ends. The source
session is Recipe-independent and reusable across ordinary slider revisions, while the
RGB viewport is rebuildable memory state and never enters Catalog or durable
version history. A newer viewport or Recipe token stops the old worker between
tiles; generation checks still reject a result if cancellation races its final
tile. The first cold request still performs a complete LibRaw
demosaic because v1 deliberately does not depend on LibRaw crop semantics. AI
foundation detail shares the same verified artifact, Recipe compiler, optics,
tile renderer, and display path as FIT, but prepares its own full-resolution
source because the bounded FIT basis cannot supply 1:1 pixels. Its cache key
therefore includes strength and retains one mixed raster rather than doubling
hundreds of MiB. Non-AI sources may use idle warmup, but an enabled AI source
stays lazy; an explicit foreground request enters the same full-detail cache
gate without making overview editing pay that cost.

This is a full-resolution parity gate for the current pixel-local Basic nodes,
including nonlinear Tone Curve, but still uses LibRaw's camera-WB, processed
linear-light RGB reference output in sRGB primaries. It is not yet Shadow's final camera-domain color
pipeline, export renderer, ICC-managed display proof, mip pyramid, GPU backend,
or neighborhood-operation tile/halo system.

The current UI authors fixed, complete Grade Nodes rather than exposing arbitrary graph wiring.
Processed-RGB white balance uses the fast adjustment/GPU path with temperature/tint and a
neutral-area picker. Photo-local RAW white balance is explicitly separate: it authors absolute
camera-domain development and currently rebuilds the prepared RAW source after a coalesced drag.
Clipped-highlight continuity is an automatic RawFrame source-development property rather than a
user-facing switch. It prepares one reusable low-frequency source surface only when sensor clipping
exists; later Highlight/White gestures continue to regrade that warm source without another decode,
neighbourhood pass, or host/device transfer. Preview, detail, and export consume the same source
semantics, while ordinary decoded RGB remains a legal no-sensor-evidence fallback.
The application-wide LUT Library
can persist multiple source folders, recursively validate 3D `.cube` resources and expose stable
content identities in a dedicated manager. Valid resources are copied into an application-owned,
content-addressed store; each Grade Node can select one resource and an intensity directly from
the Precision inspector. The immutable Recipe retains the resource id, display title, managed
path, intensity, and a stable LUT render-op identity. Warm preview and full-detail rendering both
parse the exact managed `.cube`, apply trilinear interpolation in processed working RGB, and blend
the result by intensity; an unselected slot is an exact no-op. Only 3D `.cube` is supported, and
the file itself cannot declare whether it expects log, display-encoded, or another input space, so
the contract explicitly uses linear sRGB for both input and output. Library thumbnails decode their
sRGB reference, apply the same native LUT executor, and use the normal display transform; Log and
display-encoded LUTs require conversion before import. Warm FIT preview and its analysis remain an
interactive approximation for nonlinear curves; 100% detail is the full-resolution quality gate
for the supported stack.

## Startup recovery and semantic search lifecycle

[`src/catalog_startup_recovery.cpp`](src/catalog_startup_recovery.cpp) owns startup
failure presentation and preservation of an incompatible test Catalog. Supported
migrations remain Catalog-owned. Creating a new test Catalog moves the old SQLite
files, people data, and local cache into an adjacent recovery directory before
retrying. Remote preview mirror payloads remain in place. The error dialog shows
the executable and Catalog paths so a stale application build can be identified.

[`src/semantic_search_controller.cpp`](src/semantic_search_controller.cpp) serializes
one active search and one replaceable pending query. Clear and replacement cancel
the active Rust request and reject late results. The core caches exact-source image
vectors across queries; QML displays relative ranking and scan coverage without
inventing strong-match confidence. Model files remain managed by Infer Runtime.
The separate similar-review controller shares this UI owner but has its own Rust cancellation
token and transient result. Its anchor and candidates are checked against current Review visual
identities before entering a group-scoped comparison.

## Independent photo editor

The independent editor saves self-contained **`.shdw` documents**. **Save document**,
**Save as**, **Save and close**, and the paged **History** dialog preserve originals,
complete editable state, named versions, semantic steps and their resources. Open an
existing document through `--isolate`, a lone `.shdw` argument, the picker, or drop.
Each opened document gets its own private process. See the [document contract](../../docs/development/editable-document.md)
for the ZIP envelope, source relocation, publication rules and `shadow.document-edit/1`.

Run `Shadow --isolate /absolute/photo.nef /absolute/another.jpg`, or `Shadow --isolate` to
choose/drop files in the window. Input decoding uses the installed RAW, JPEG, HEIF and supported
TIFF and PNG providers. This opens an independent process with a private temporary
Catalog/cache/settings root; the regular Library can remain open. Add up to 256 local photos,
switch with the photo selector or previous/next buttons, then export the set. Switching saves
each photo's working Recipe in this session. Closing with unsaved document edits offers saving or discarding them, then
removes the temporary session. Only an explicit document save retains its state for reopening.

Interactive export chooses an existing output folder, JPEG/PNG/TIFF, sRGB/Display P3 and format
quality/bit depth. Outputs retain full resolution, use `-edited` filenames with numeric collision
suffixes, and do not copy source metadata. Existing files are never replaced. Stopping export
keeps completed files and the live session; retry processes the remaining photos. Export is
atomic per file, not an all-or-nothing transaction across the batch.

External callers retain `Shadow --pipeline-edit --request /absolute/request.json --result
/absolute/result.json`. The single-photo `shadow-pipeline-edit-20260814.1` request and result stay
compatible. Batch callers use:

```json
{
  "schema": "shadow-pipeline-edit-20260920.1",
  "requestId": "caller-job-id",
  "photos": [
    {"input": "/absolute/first.nef", "output": "/absolute/first.png"},
    {"input": "/absolute/second.jpg", "output": "/absolute/second.png"}
  ],
  "export": {"format": "png", "colorSpace": "srgb"}
}
```

The result uses `shadow-pipeline-result-20260920.1`, echoes `requestId`, and records the overall
`outcome`, `errors`, and a `photos` array with each input/output and terminal outcome. Completed
outputs remain identified even if the rest is cancelled or fails. Exit codes are 0 completed,
2 cancelled, and 1 failed (including result publication failure). Output and result paths must
be new files in existing directories. DNG source-stage export is excluded because it does not
apply editing adjustments. Relative paths, when supplied, resolve against the process working
directory. Requests are limited to 1 MiB and 256 photos.

Requests hand off to the human editor; they do not execute an `operations` list or import a
`recipe` field. Unknown request, per-photo, and export fields are rejected before opening the
session so unsupported intent cannot be silently dropped. Export fields use the shared desktop
export codec and its normalization rules; preset `id`/`name` metadata and `filenameSuffix`
are not accepted because output paths are explicit. Batch
requests continue to tolerate legacy root `input`/`output` fields, with `photos` authoritative.
`requestId` is echoed correlation, not a durable deduplication or replay key.

After a partial export, the session opens the first unfinished photo for further editing and retry.
Completed photos remain viewable but read-only; retry leaves their exported bytes untouched.

`SHADOW_PIPELINE_SMOKE_ACTION=complete|cancel|paint|retry|precision` enables the otherwise inert packaged acceptance
harness. The complete scenario changes the first photo's exposure, switches to another photo,
checks state separation, returns and checks persistence, then exports. Interactive smoke also
requires `SHADOW_PIPELINE_SMOKE_OUTPUT`. Use only disposable test outputs. The registered tests
create synthetic raster fixtures and verify original bytes and a separate Library sentinel. For native-window
checks, `SHADOW_PIPELINE_SMOKE_ACTION=window-chrome` with an empty `--isolate` session logs only
window geometry and visibility changes; it opens no photo and performs no automatic edits.
The `retry` scenario creates a temporary output obstruction, verifies that failed photos remain
editable and completed photos are read-only, then edits and retries without rewriting completed files.
`SHADOW_PIPELINE_SMOKE_ACTION=raw-white-balance` drags the real temperature and tint sliders,
reports canvas updates and the settled histogram after release, resets to camera white balance,
and completes the normal export.
The `paint` scenario checks whole-stroke undo/redo, cancelled and erased strokes, A/B isolation,
new-blend layer creation, persisted tip/pressure settings, smoothing endpoints, and exact per-photo
restoration and PNG output pixels. It requires `SHADOW_PIPELINE_SMOKE_OUTPUT` and disposable inputs.
The default wall-clock deadline is 90 seconds for small fixtures; real full-resolution RAW acceptance
may set `SHADOW_PAINT_SMOKE_TIMEOUT_MS` explicitly, bounded to 1–600 seconds. This affects only the
opt-in smoke harness, not normal interactive sessions or export deadlines.

## Local subject emphasis preview

`edit_subject_emphasis_controller` owns the Precision draft. macOS Vision proposes a visible
foreground instance. The adjacent Draw subject box action starts directly with manual guidance
on any platform. A canvas box and include/exclude guides in
[`PrecisionSubjectEmphasisOverlay.qml`](qml/PrecisionSubjectEmphasisOverlay.qml) refine it with
local SAM. Other platforms start with manual guidance. Typing a subject uses local grounding.
Find by description offers optional Qwen captions. While a caption is running, the user can
continue adjusting the staged selection, stop the caption, or start another selection. Applying
the staged result or requesting a new selection cancels the caption with the previous draft intact
until the apply or selection completes.

The main canvas can show mask coverage, the current working image, or the actual transient grade.
Visible subject/background measurements can suggest a restrained adjustment. Either way the
selection can be saved as one editable masked Grade Node in one undo transition. The strength
gesture reuses the staged raster and warm source; it submits only the newest pending grade. It
does not ask a provider or publish a Recipe preview cache.
`PrecisionSubjectEmphasisHeader.qml` keeps Cancel/Done outside the scrolling inspector; dismissal
closes the assistant while preserving any applied node and its undo history.

The independent editor explicitly uses the installed Shadow Infer Runtime credential (or the
existing `SHADOW_INFER_CREDENTIAL_FILE` override). Catalog, derived masks, cache, and preferences
remain private to that editing session. All requests retain local-only, offline, no-fallback policy.

Use a disposable `--pipeline-edit` request with `SHADOW_SUBJECT_EMPHASIS_SMOKE_AUTO=1` to exercise
Vision, cancellation, preview, apply, undo/redo and export. The smoke harness accepts normalized
box and point guides in `SHADOW_SUBJECT_EMPHASIS_SMOKE_GUIDES`, optionally with
`SHADOW_SUBJECT_EMPHASIS_SMOKE_GUIDED_ONLY=1`, or a visible English query in
`SHADOW_SUBJECT_EMPHASIS_SMOKE_QUERY` to exercise the optional local providers. Those paths use
the existing Shadow Runtime credential and local-only admission.

### Expanded color map

`qml/ColorWarperEditor.qml` owns the shared compact/expanded 5×5 Oklab grid and complete pointer,
keyboard and numeric gesture transactions. `qml/PrecisionColorWarperPanel.qml` provides the docked
editor and resize affordance. `PrecisionWorkspace` exchanges the inspector for this panel and hides
the node list; the photograph keeps at least half the workspace and never sits beneath the panel.
Closing, changing photos/variants or selecting another tool retires the expanded interaction.

Point movement changes only the selected Grade Node through the existing parameter scheduler.
The warm scene-linear input and upstream RAW/Foundation state remain reusable; the invalidation
frontier is the affected grade suffix. No new image readback, upload, inference or source cache key
is introduced by the UI. Panel geometry is display-only. Existing revision cancellation, transient
interactive frames and settled publication remain authoritative; preview/detail/export compile the
same unchanged Oklab field. Relative drags preserve the initial grab offset, Shift scales movement
by 0.1, arrows nudge by 0.002 (Shift: 0.0002), and numeric controls retain the normal single-gesture
undo boundary. `SHADOW_PIPELINE_SMOKE_ACTION=color-warper` checks the real expanded RAW workspace,
resizing, transient preview and exact undo/redo; `SHADOW_WARPER_EVIDENCE_DIR` enables bounded captures.

### Automatic adjustments

`src/edit_auto_start_controller.*` owns the cancellable, disposable suggestion and one-undo apply.
`src/auto_start_analysis.*` runs bounded measurements, local Qwen scene checks and per-person skin
selection off the GUI thread. `src/auto_start_policy.*` owns conservative display-tone and skin-hue
limits. `qml/PrecisionAutoStart.qml` presents Auto beside Subject emphasis under Assisted editing and
provides exact candidate preview, hold-to-compare, overall strength and three independent switches.
Its dialog uses the shared Shadow controls, theme typography and separated header/footer.
Suggestions never change edits until applied; manual edits or changing photos invalidate them.
Applying the ready measured preview cancels unfinished AI analysis instead of requiring a model wait.
The optional `AiPreferences::autoStartEnabled` prepares suggestions only for unedited photos.

RAW white balance reuses the retained CFA estimator and interpolates at most 20 mired and six tint
units around the current white point. Tone adjustments are normal Grade Nodes. A bounded candidate
render checks for newly clipped display endpoints; this is not a RAW sensor headroom claim. Skin
uses exact local AI skin masks and restrained Point Color hue shifts around each person's measured
median, without whitening, smoothing or changing geometry. Existing Liquify edits skip automatic
skin selection because this first version does not invert that deformation. Intentional lighting and unreliable
selections remain unchanged. Missing models leave an explicitly labelled measured-only suggestion.

Analysis reads one bounded baseline and up to two trial JPEGs (1024-edge) through the existing warm
source. Strength/switch changes rerender captured nodes, never inference; WB changes rebind the
existing RAW foundation, downstream changes reuse the grade frontier. Candidate masks affect only
the transient render identity. Apply promotes them into the normal Recipe under strict working-head
CAS; preview, detail and export then use the same mask bytes and native operations. No new durable
preview entry, edit history or working head is published by analysis or cancellation.

`SHADOW_PIPELINE_SMOKE_ACTION=auto-start` enables the inert-by-default independent-editor acceptance
harness. `SHADOW_PIPELINE_SMOKE_OUTPUT` selects its output directory; `SHADOW_AUTO_START_REQUIRE_AI=1`
requires actual local scene inference. It checks cancellation, temporary preview, strength, atomic
apply, exact undo/redo and normal export, using installed local providers only.
`SHADOW_AUTO_START_SMOKE_EARLY_APPLY=1` exercises applying before AI completes;
`SHADOW_AUTO_START_SMOKE_LIFECYCLE=1` uses two inputs to check automatic preparation and cancellation
on manual edits or photo switches without exporting.

### Condition mask editing

`src/edit_condition_mask_controller.*` owns the bounded condition editor transaction and legacy
range projection. `qml/PrecisionConditionMaskTools.qml` edits grouped ranges using stable slider
instances; changes reuse mask gesture history, paired-coverage invalidation and preview scheduling.
The Recipe condition owner remains authoritative for persistent expression validation.

People photo browsing uses the catalog membership filter and the existing Review workspace.
[`qml/ReviewPersonBar.qml`](qml/ReviewPersonBar.qml) owns the return and reversible split controls;
`Main.qml` composes their navigation with the independent people controller.
