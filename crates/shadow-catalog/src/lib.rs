//! SQLite-backed catalog persistence.
//!
//! This crate owns the current development schema and write transactions. It deliberately
//! knows nothing about Qt, RAW decoding, or render jobs.
//!
//! Start with [`catalog`] for connection lifecycle, [`asset_registration`] for idempotent
//! source registration, [`schema`] for the on-disk shape, [`writer`] for serialized
//! mutation dispatch, [`import_journal`] for durable scans and logical-photo companion grouping,
//! and [`library`] for photo-first browsing, distinct-photo relationships, and coordinate-bound
//! place resolution. The
//! responsibility-named repository modules below own feature reads and transactions.

mod asset_registration;
mod backup;
mod cache_artifact;
mod catalog;
mod decision;
mod decode_snapshot;
mod edit_repository;
mod error;
mod export_queue;
mod feedback;
mod import_journal;
mod library;
mod library_metadata;
mod recipe;
mod review;
mod row_codec;
mod schema;
mod store;
mod technical_observation;
mod writer;

pub use asset_registration::{RegisterAsset, RegisteredAsset, RegistrationStatus};
pub use backup::{
    CatalogBackupError, CatalogBackupReceipt, CatalogBackupVerification, CatalogRestoreError,
    CatalogRestoreReceipt, create_catalog_backup, restore_catalog_backup_offline,
    verify_catalog_backup,
};
pub use cache_artifact::{
    CULLING_CAMERA_PREVIEW_VARIANT, CachedArtifact, CachedArtifactGeneratorIdentity,
    CachedArtifactRecord, CachedArtifactRole, InvalidateCachedArtifactStatus,
    LiveCachedArtifactBlob, RecordCachedArtifact, RecordCachedArtifactStatus,
};
pub use catalog::{Catalog, CatalogStats};
pub use decision::{
    MAX_PHOTO_DECISION_PAGE_SIZE, PhotoDecisionPage, ReviewAlbumSnapshot, ReviewBatchReceipt,
    ReviewBatchUndoResult,
};
pub use decode_snapshot::{
    DecodeSnapshotRecord, RecordDecodeSnapshot, RecordDecodeSnapshotStatus,
    RepresentationFingerprint,
};
pub use edit_repository::{
    CommitEditRepository, CommitRecipeAndEditRepository, CommitRecipeAndEditRepositoryResult,
    EditObjectPackWrite, EditObjectRecord, EditRepositoryCommitRecord, EditRepositoryHistoryCursor,
    EditRepositoryHistoryEntry, EditRepositoryHistoryPage, EditRepositoryRefPage,
    EditRepositoryRefRecord, EditRepositoryRefUpdate, MAX_EDIT_REPOSITORY_HISTORY_PAGE_SIZE,
    MAX_EDIT_REPOSITORY_REF_PAGE_SIZE, StoreEditObjectPackResult,
};
pub use error::CatalogError;
pub use export_queue::{
    AdvanceExportItem, EnqueueExportJob, ExportFailure, ExportItemId, ExportItemRecord,
    ExportItemState, ExportJobId, ExportJobProgress, ExportJobRecord, ExportJobState,
    ExportOutputReceiptId, ExportOutputReceiptRecord, ExportPresetId, ExportPresetRecord,
    ExportPresetRevisionId, ExportPresetRevisionRecord, ExportPublication,
    ExportPublicationOutcome, ExportQueueRecovery, ExportSettingsSource, MAX_EXPORT_JOB_PAGE_SIZE,
    NewExportItem, NewExportOutputReceipt, RetryableExportOutput,
};
pub use feedback::{FeedbackPage, LearningEvidencePage, MAX_FEEDBACK_PAGE_SIZE};
pub use import_journal::{
    ImportPhotoGrouping, ImportSession, ImportSessionState, ImportSessionSummary,
    SourceScanReconciliation,
};
pub use library::{
    AlbumKind, AlbumRecord, ContentIdentity, ContentIdentityScope, CreatePhotoGroup,
    LibraryApertureRange, LibraryCoordinates, LibraryDateRange, LibraryFacetCursor,
    LibraryFacetKind, LibraryFacetPage, LibraryFacetValue, LibraryKeywordAssignmentOrigin,
    LibraryKeywordDeletionReceipt, LibraryKeywordMutationReceipt, LibraryKeywordRecord,
    LibraryLivingPlaceRule, LibraryMapCluster, LibraryMapGrid, LibraryMapSnapshot,
    LibraryMapViewport, LibraryMetadataOverride, LibraryMetadataOverrideAction,
    LibraryMetadataOverrideOrigin, LibraryPhotoCursor, LibraryPhotoCursorValue, LibraryPhotoFacts,
    LibraryPhotoFilter, LibraryPhotoKeyword, LibraryPhotoOrder, LibraryPhotoPage,
    LibraryPhotoPlace, LibraryPhotoRecord, LibraryPlaceResolution, LibraryPlaceResolutionCandidate,
    LibrarySourceHealth, LibrarySourceRecord, MAX_LIBRARY_FACET_PAGE_SIZE,
    MAX_LIBRARY_KEYWORD_FILTERS, MAX_LIBRARY_KEYWORD_MUTATION_PHOTOS,
    MAX_LIBRARY_LIVING_PLACE_RULES, MAX_LIBRARY_MAP_CELLS, MAX_LIBRARY_MAP_GRID_AXIS,
    MAX_LIBRARY_PAGE_SIZE, MAX_LIBRARY_PLACE_RESOLUTION_CANDIDATES, MAX_PHOTO_GROUP_MEMBERS,
    MissingSourceLocationCursor, MissingSourceLocationPage, MissingSourceLocationRecord,
    MissingSourceRelinkTarget, PhotoGroupKind, PhotoGroupMember, PhotoGroupOrigin,
    PhotoGroupRecord, PhotoLibraryMetadataOverrides, PhotoLibraryState,
    RecordLibraryPlaceResolution, RecordLibraryPlaceResolutionStatus,
    RecordRepresentationContentIdentity, RecordRepresentationContentIdentityStatus, RelinkMatch,
    SetPhotoLibraryMetadataOverrides, SetPhotoLibraryState, SmartAlbumQueryV1,
    library_equipment_key,
};
pub use recipe::{
    ActivatePhotoVariant, CommitRecipe, CommitSharedGradeLinkUpdate, CreatePhotoVariant,
    MAX_RECIPE_HISTORY_PAGE_SIZE, MAX_SHARED_GRADE_LINK_PAGE_SIZE, PhotoVariantRecord,
    RecipeCommitRecord, RecipeHistoryCursor, RecipeHistoryEntry, RecipeHistoryPage,
    RecipeRefExpectation, RecipeRefKind, RecipeRefRecord, RecipeRefTarget, RemovePhotoVariant,
    RenamePhotoVariant, SetRecipeRef, SharedGradeLinkWriteResult, SharedGradeLinkedInstanceRecord,
    SharedGradeLinkedWorkingPage, SharedGradeLinkedWorkingRecord, SharedGradeSourceGuard,
};
pub use review::{
    PhotoInspectionRecord, PhotoRepresentationRecord, ReviewCursor, ReviewItemRecord,
    ReviewPageRecord,
};
pub use store::CatalogStore;
pub use technical_observation::{
    RecordTechnicalObservation, RecordTechnicalObservationStatus, TechnicalObservationRecord,
    TechnicalObservationRevision, TechnicalObservationSummary,
};
pub use writer::{CatalogActor, CatalogHandle};
