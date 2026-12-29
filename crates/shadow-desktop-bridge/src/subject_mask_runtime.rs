//! Desktop application adapter for one Infer Runtime SAM subject-mask result.
//!
//! Prepared JPEG rendering remains a desktop-session responsibility. This
//! owner constructs the product job, admits a typed Runtime result, and stages
//! its verified native-resolution bytes without applying them to a Recipe.

pub(crate) mod config;
pub(crate) mod geometry;
#[cfg(target_os = "macos")]
mod vision;

use std::{
    collections::BTreeSet,
    fs::{self, OpenOptions},
    io::Write as _,
    path::Path,
    path::PathBuf,
    str::FromStr,
    sync::{
        Arc,
        atomic::{AtomicU64, Ordering},
    },
};

use shadow_ai::{
    AI_JOB_REQUEST_CONTRACT_VERSION, AdmittedExecution, AiCapability, AiGeneratedPayload,
    AiJobRequest, AiTaskKind, AiTaskParameters, ArtifactHashAlgorithm, ArtifactReference,
    CancellationToken, DetectedFace, ExecutionLease, ExecutionPlanIdentity, ExecutionRouteIdentity,
    FaceAnalysisProvider, FallbackDisclosure, InferRuntimeClient, InputRole, MaskPointPolarity,
    MaskPrompt, MaskPromptPoint, MaskSemantic, NormalizedMaskBox, ObservationTarget, PrivacyClass,
    ProviderTerminal, RasterExtent, ResourceEstimate, RunPlan, RuntimeProgressReporter,
    RuntimeProvider, RuntimeUsage, SoftMaskArtifact, SoftMaskEncoding, SubjectMaskParameters,
    TaskPriority, UnitInterval, bind_local_service_execution, bind_system_execution,
};
use shadow_core::{
    DerivedRasterStageError, DerivedRasterStageReceipt, FilesystemDerivedRasterStore,
    execute_and_stage_derived_raster,
};
use shadow_domain::{MaskCoordinateSpace, PhotoGeometry, PhotoId, SemanticMaskIntent};
use thiserror::Error;

use crate::subject_mask_people::{
    FaceRegionSet, ParsedSubjectMaskPerson, SubjectMaskPersonCandidate, compose_face_region_mask,
};
use crate::subject_mask_service::PreparedSubjectMaskInput;

const MAX_PROVIDER_INPUT_JPEG_BYTES: usize = 64 * 1024 * 1024;
const SOFT_MASK_MEDIA_TYPE: &str = "application/x-shadow-soft-mask";
const SOFT_MASK_ENCODING_VERSION: u32 = 1;
const INFER_FACE_PARSING_CAPABILITY: &str = "infer.vision.face-parsing@20260813.1";

#[derive(Debug)]
pub(crate) struct SubjectMaskRuntime {
    scratch_root: PathBuf,
    infer_base_url_override: Option<String>,
    infer_credential_file: PathBuf,
    scratch_sequence: AtomicU64,
}

#[derive(Debug)]
pub(crate) struct SubjectMaskInvocation {
    pub(crate) request_id: String,
    pub(crate) promotion_id: String,
    pub(crate) generation: u64,
    pub(crate) photo_id: String,
    /// Display-encoded current edits with final photo geometry forced to
    /// identity. Prompt points and the generated raster therefore share the
    /// original-image normalized coordinate space used by Grade Node masks.
    pub(crate) original_space_input_jpeg: Arc<[u8]>,
    pub(crate) original_space_input_content_hash: String,
    pub(crate) coordinate_extent: RasterExtent,
    pub(crate) selection: SubjectMaskSelection,
}

#[derive(Debug)]
pub(crate) struct SemanticMaskInvocation {
    pub(crate) request_id: String,
    pub(crate) promotion_id: String,
    pub(crate) generation: u64,
    pub(crate) photo_id: String,
    pub(crate) original_space_input: PreparedSubjectMaskInput,
    pub(crate) intent: SemanticMaskIntent,
    pub(crate) visible_geometry: Option<PhotoGeometry>,
}

#[derive(Debug)]
pub(crate) enum SemanticMaskStageOutcome {
    Staged(DerivedRasterStageReceipt),
    ProviderUnavailable(DerivedRasterStageReceipt),
    ProviderFailed(DerivedRasterStageReceipt),
    NotFound,
    Cancelled,
    Unavailable(SubjectMaskRuntimeError),
}

#[derive(Debug, Clone)]
pub(crate) enum SubjectMaskSelection {
    PromptedSubject {
        points: Vec<MaskPromptPoint>,
        bounds: Option<NormalizedMaskBox>,
    },
    NativeForeground {
        geometry: PhotoGeometry,
    },
    FaceRegions {
        person: SubjectMaskPersonCandidate,
        regions: FaceRegionSet,
        parsed: Arc<ParsedSubjectMaskPerson>,
    },
    SemanticQuery {
        intent: SemanticMaskIntent,
        visible_geometry: Option<PhotoGeometry>,
    },
}

impl SubjectMaskRuntime {
    pub(crate) fn new(
        scratch_root: impl Into<PathBuf>,
        infer_base_url_override: Option<String>,
        infer_credential_file: impl Into<PathBuf>,
    ) -> Result<Self, SubjectMaskRuntimeError> {
        let scratch_root = scratch_root.into();
        fs::create_dir_all(&scratch_root).map_err(SubjectMaskRuntimeError::Scratch)?;
        Ok(Self {
            scratch_root,
            infer_base_url_override,
            infer_credential_file: infer_credential_file.into(),
            scratch_sequence: AtomicU64::new(0),
        })
    }

    pub(crate) fn stage(
        &self,
        store: &FilesystemDerivedRasterStore,
        invocation: SubjectMaskInvocation,
        cancellation: &CancellationToken,
    ) -> Result<DerivedRasterStageReceipt, SubjectMaskRuntimeError> {
        self.stage_with_runtime(store, invocation, cancellation)
    }

    /// Grounds one semantic intent and stages its SAM-derived raster without
    /// publishing durable Recipe state.
    pub(crate) fn stage_semantic_intent(
        &self,
        store: &FilesystemDerivedRasterStore,
        invocation: SemanticMaskInvocation,
        cancellation: &CancellationToken,
    ) -> SemanticMaskStageOutcome {
        let invocation = SubjectMaskInvocation {
            request_id: invocation.request_id,
            promotion_id: invocation.promotion_id,
            generation: invocation.generation,
            photo_id: invocation.photo_id,
            original_space_input_jpeg: invocation.original_space_input.bytes,
            original_space_input_content_hash: invocation.original_space_input.content_hash,
            coordinate_extent: invocation.original_space_input.coordinate_extent,
            selection: SubjectMaskSelection::SemanticQuery {
                intent: invocation.intent,
                visible_geometry: invocation.visible_geometry,
            },
        };
        Self::classify_semantic_stage(self.stage_with_runtime(store, invocation, cancellation))
    }

    fn classify_semantic_stage(
        result: Result<DerivedRasterStageReceipt, SubjectMaskRuntimeError>,
    ) -> SemanticMaskStageOutcome {
        match result {
            Ok(receipt)
                if matches!(
                    receipt.outcome,
                    shadow_core::DerivedRasterStageOutcome::Unavailable { .. }
                ) =>
            {
                SemanticMaskStageOutcome::ProviderUnavailable(receipt)
            }
            Ok(receipt)
                if matches!(
                    receipt.outcome,
                    shadow_core::DerivedRasterStageOutcome::Failed { .. }
                ) =>
            {
                SemanticMaskStageOutcome::ProviderFailed(receipt)
            }
            Ok(receipt)
                if matches!(
                    receipt.outcome,
                    shadow_core::DerivedRasterStageOutcome::Cancelled
                ) =>
            {
                SemanticMaskStageOutcome::Cancelled
            }
            Ok(receipt) => SemanticMaskStageOutcome::Staged(receipt),
            Err(SubjectMaskRuntimeError::SubjectNotFound) => SemanticMaskStageOutcome::NotFound,
            Err(error) => SemanticMaskStageOutcome::Unavailable(error),
        }
    }

    pub(crate) fn detect_people(
        &self,
        input_jpeg: &[u8],
        input_content_hash: &str,
        coordinate_extent: RasterExtent,
        cancellation: &CancellationToken,
    ) -> Result<Option<Vec<DetectedFace>>, SubjectMaskRuntimeError> {
        validate_input_jpeg(input_jpeg)?;
        if cancellation.is_cancelled() {
            return Ok(None);
        }
        let Some(detections) = self.client()?.detect_faces_cancellable(
            input_jpeg,
            "image/jpeg",
            &input_source_revision(input_content_hash),
            &|| cancellation.is_cancelled(),
        )?
        else {
            return Ok(None);
        };
        if detections.width != coordinate_extent.width
            || detections.height != coordinate_extent.height
        {
            return Err(SubjectMaskRuntimeError::RuntimeGeometryMismatch);
        }
        if cancellation.is_cancelled() {
            Ok(None)
        } else {
            Ok(Some(detections.detections))
        }
    }

    pub(crate) fn parse_person(
        &self,
        input_jpeg: &[u8],
        input_content_hash: &str,
        coordinate_extent: RasterExtent,
        person: &SubjectMaskPersonCandidate,
        cancellation: &CancellationToken,
    ) -> Result<Option<ParsedSubjectMaskPerson>, SubjectMaskRuntimeError> {
        validate_input_jpeg(input_jpeg)?;
        if cancellation.is_cancelled() {
            return Ok(None);
        }
        let Some(parsed) = self.client()?.parse_face_cancellable(
            input_jpeg,
            "image/jpeg",
            &input_source_revision(input_content_hash),
            person.bounding_box,
            &|| cancellation.is_cancelled(),
        )?
        else {
            return Ok(None);
        };
        if parsed.width != coordinate_extent.width || parsed.height != coordinate_extent.height {
            return Err(SubjectMaskRuntimeError::RuntimeGeometryMismatch);
        }
        if cancellation.is_cancelled() {
            Ok(None)
        } else {
            Ok(Some(ParsedSubjectMaskPerson::new(
                parsed.labels,
                coordinate_extent,
                parsed.provenance,
            )?))
        }
    }

    pub(crate) fn client(&self) -> Result<InferRuntimeClient, SubjectMaskRuntimeError> {
        Ok(InferRuntimeClient::from_credential_file_with_discovery(
            self.infer_base_url_override.as_deref(),
            &self.infer_credential_file,
        )?)
    }

    // Shadow owns input rendering, staging and durable promotion. Infer Runtime
    // owns the user-installed SAM model, scheduling and native worker lifecycle.
    #[allow(clippy::too_many_lines)]
    fn stage_with_runtime(
        &self,
        store: &FilesystemDerivedRasterStore,
        invocation: SubjectMaskInvocation,
        cancellation: &CancellationToken,
    ) -> Result<DerivedRasterStageReceipt, SubjectMaskRuntimeError> {
        if cancellation.is_cancelled() {
            return Ok(cancelled_stage_receipt(&invocation));
        }
        let input_bytes = invocation.original_space_input_jpeg.as_ref();
        validate_input_jpeg(input_bytes)?;
        let photo_id = PhotoId::from_str(&invocation.photo_id)
            .map_err(|_| SubjectMaskRuntimeError::InvalidPhotoId)?;
        let prompt = match &invocation.selection {
            SubjectMaskSelection::PromptedSubject { points, bounds } => match bounds {
                Some(bounds) if points.is_empty() => MaskPrompt::Box { bounds: *bounds },
                Some(bounds) => MaskPrompt::BoxAndPoints {
                    bounds: *bounds,
                    points: points.clone(),
                },
                None => MaskPrompt::Points {
                    points: points.clone(),
                },
            },
            SubjectMaskSelection::FaceRegions { person, .. } => MaskPrompt::Points {
                points: vec![MaskPromptPoint {
                    x: UnitInterval::new(
                        ((person.bounding_box.x + person.bounding_box.width * 0.5)
                            / invocation.coordinate_extent.width as f32)
                            as f64,
                    )
                    .map_err(|_| SubjectMaskRuntimeError::InvalidPrompt)?,
                    y: UnitInterval::new(
                        ((person.bounding_box.y + person.bounding_box.height * 0.5)
                            / invocation.coordinate_extent.height as f32)
                            as f64,
                    )
                    .map_err(|_| SubjectMaskRuntimeError::InvalidPrompt)?,
                    polarity: MaskPointPolarity::Foreground,
                }],
            },
            SubjectMaskSelection::NativeForeground { .. }
            | SubjectMaskSelection::SemanticQuery { .. } => MaskPrompt::AutomaticSubject,
        };
        prompt
            .validate()
            .map_err(|_| SubjectMaskRuntimeError::InvalidPrompt)?;
        let input_content_hash = &invocation.original_space_input_content_hash;
        let request = AiJobRequest {
            contract_version: AI_JOB_REQUEST_CONTRACT_VERSION,
            request_id: invocation.request_id.clone(),
            generation: invocation.generation,
            task: AiTaskKind::ProposeSubjectMask,
            target: ObservationTarget::Photo { photo_id },
            priority: TaskPriority::CurrentInput,
            privacy: PrivacyClass::Personal,
            inputs: vec![ArtifactReference {
                role: InputRole::DisplayProxy,
                content_hash: input_content_hash.clone(),
                byte_len: input_bytes.len() as u64,
                media_type: "image/jpeg".into(),
                privacy: PrivacyClass::Personal,
            }],
            parameters: AiTaskParameters::SubjectMask(SubjectMaskParameters {
                prompt,
                coordinate_space: MaskCoordinateSpace::Original,
                coordinate_extent: invocation.coordinate_extent,
                edge_refinement: UnitInterval::new(0.5).expect("constant edge refinement is valid"),
                maximum_candidates: 3,
            }),
            // Infer Runtime performs actual resource admission. This small
            // consumer plan only records the staged local result boundary.
            estimate: ResourceEstimate {
                cpu_threads: 1,
                ..ResourceEstimate::default()
            },
        };
        if let SubjectMaskSelection::NativeForeground { geometry } = invocation.selection {
            #[cfg(target_os = "macos")]
            {
                let (samples, extent, route, plan) =
                    vision::select_foreground(input_bytes, invocation.coordinate_extent, geometry)?;
                let execution = bind_system_execution(
                    format!("vision-subject-mask-execution-{}", invocation.request_id),
                    request,
                    route,
                    &BTreeSet::from([AiCapability::SubjectMask]),
                    plan,
                    ResourceEstimate {
                        cpu_threads: 1,
                        ..ResourceEstimate::default()
                    },
                    FallbackDisclosure::Primary,
                )?;
                return self.stage_verified_mask(
                    store,
                    invocation,
                    execution,
                    &samples,
                    extent,
                    MaskSemantic::Subject,
                    cancellation,
                );
            }
            #[cfg(not(target_os = "macos"))]
            {
                let _ = geometry;
                return Err(SubjectMaskRuntimeError::VisionUnavailable);
            }
        }
        let (samples, raster_extent, provenance, api_contract) = match &invocation.selection {
            SubjectMaskSelection::PromptedSubject { points, bounds } => {
                let client = self.client()?;
                let revision = input_source_revision(input_content_hash);
                let evidence = match bounds {
                    Some(bounds) => client.segment_subject_box_and_points_soft_mask_cancellable(
                        input_bytes,
                        &revision,
                        *bounds,
                        points,
                        cancellation,
                    )?,
                    None => client.segment_subject_soft_mask_cancellable(
                        input_bytes,
                        &revision,
                        points,
                        cancellation,
                    )?,
                };
                let Some(evidence) = evidence else {
                    return Ok(cancelled_stage_receipt(&invocation));
                };
                if evidence.input_extent != invocation.coordinate_extent {
                    return Err(SubjectMaskRuntimeError::RuntimeGeometryMismatch);
                }
                (
                    evidence.samples,
                    RasterExtent::new(256, 256)
                        .map_err(|_| SubjectMaskRuntimeError::RuntimeMaskMalformed)?,
                    evidence.provenance,
                    shadow_ai::INFER_SUBJECT_MASK_CAPABILITY,
                )
            }
            SubjectMaskSelection::FaceRegions {
                regions, parsed, ..
            } => {
                let samples = compose_face_region_mask(parsed, *regions)?;
                (
                    samples,
                    invocation.coordinate_extent,
                    parsed.provenance.clone(),
                    INFER_FACE_PARSING_CAPABILITY,
                )
            }
            SubjectMaskSelection::NativeForeground { .. } => unreachable!("handled by Vision"),
            SubjectMaskSelection::SemanticQuery {
                intent,
                visible_geometry,
            } => {
                let client = self.client()?;
                let source_revision = input_source_revision(input_content_hash);
                let Some(grounding) = client.ground_semantics_cancellable(
                    input_bytes,
                    &source_revision,
                    intent.query(),
                    intent.query_revision(),
                    if visible_geometry.is_some() {
                        4
                    } else {
                        intent.maximum_regions()
                    },
                    f32::from(intent.score_threshold_percent()) / 100.0,
                    cancellation,
                )?
                else {
                    return Ok(cancelled_stage_receipt(&invocation));
                };
                if grounding.input_extent != invocation.coordinate_extent {
                    return Err(SubjectMaskRuntimeError::RuntimeGeometryMismatch);
                }
                if grounding.regions.is_empty() {
                    return Err(SubjectMaskRuntimeError::SubjectNotFound);
                }
                let mut merged = vec![0_u8; 256 * 256];
                let mut sam_provenance = None;
                let visible_samples = visible_geometry.map(|geometry| {
                    geometry::visible_canvas_samples(geometry, invocation.coordinate_extent)
                        .map(|(point, _)| (point.x.get() as f32, point.y.get() as f32))
                        .collect::<Vec<_>>()
                });
                for region in grounding
                    .regions
                    .into_iter()
                    .filter(|region| {
                        visible_samples.as_ref().is_none_or(|samples| {
                            samples.iter().any(|&(x, y)| {
                                x >= region.x
                                    && y >= region.y
                                    && x <= region.x + region.width
                                    && y <= region.y + region.height
                            })
                        })
                    })
                    .take(usize::from(intent.maximum_regions()))
                {
                    let Some(evidence) = client.segment_subject_box_soft_mask_cancellable(
                        input_bytes,
                        &source_revision,
                        region,
                        cancellation,
                    )?
                    else {
                        return Ok(cancelled_stage_receipt(&invocation));
                    };
                    if evidence.input_extent != invocation.coordinate_extent
                        || evidence.samples.len() != merged.len()
                    {
                        return Err(SubjectMaskRuntimeError::RuntimeGeometryMismatch);
                    }
                    for (target, sample) in merged.iter_mut().zip(evidence.samples) {
                        *target = (*target).max(sample);
                    }
                    sam_provenance = Some(evidence.provenance);
                }
                (
                    merged,
                    RasterExtent::new(256, 256)
                        .map_err(|_| SubjectMaskRuntimeError::RuntimeMaskMalformed)?,
                    sam_provenance.ok_or(SubjectMaskRuntimeError::SubjectNotFound)?,
                    shadow_ai::INFER_SUBJECT_MASK_CAPABILITY,
                )
            }
        };
        let (route, plan) = infer_route_and_plan(&provenance, api_contract)?;
        let execution = bind_local_service_execution(
            format!("infer-subject-mask-execution-{}", invocation.request_id),
            request,
            route,
            &BTreeSet::from([AiCapability::SubjectMask]),
            plan,
            ResourceEstimate {
                cpu_threads: 1,
                ..ResourceEstimate::default()
            },
            FallbackDisclosure::Primary,
        )?;
        self.stage_verified_mask(
            store,
            invocation,
            execution,
            &samples,
            raster_extent,
            MaskSemantic::UserPrompt,
            cancellation,
        )
    }

    #[allow(clippy::too_many_arguments)]
    fn stage_verified_mask(
        &self,
        store: &FilesystemDerivedRasterStore,
        invocation: SubjectMaskInvocation,
        execution: AdmittedExecution,
        samples: &[u8],
        raster_extent: RasterExtent,
        semantic: MaskSemantic,
        cancellation: &CancellationToken,
    ) -> Result<DerivedRasterStageReceipt, SubjectMaskRuntimeError> {
        if cancellation.is_cancelled() {
            return Ok(cancelled_stage_receipt(&invocation));
        }
        let payload = soft_mask_payload(
            samples,
            raster_extent,
            invocation.coordinate_extent,
            semantic,
        )?;
        let provider = PreverifiedSubjectMaskProvider {
            route: execution.route().clone(),
            plan: execution.plan_identity().clone(),
            payload,
        };
        let lease = ExecutionLease::issue(
            format!("subject-mask-lease-{}", invocation.request_id),
            execution,
        )?;
        let output_mask = self.next_scratch_path("proposal", "gray8")?;
        write_verified_soft_mask(&output_mask, samples, raster_extent)?;
        let receipt = execute_and_stage_derived_raster(
            store,
            invocation.promotion_id,
            lease,
            &provider,
            cancellation,
            &output_mask,
        );
        // Retire request scratch also on store failures and a lease that was
        // cancelled before its provider was entered.
        if !matches!(
            receipt,
            Ok(DerivedRasterStageReceipt {
                outcome: shadow_core::DerivedRasterStageOutcome::Staged(_),
                ..
            })
        ) {
            let _ = fs::remove_file(&output_mask);
        }
        receipt.map_err(SubjectMaskRuntimeError::Stage)
    }

    fn next_scratch_path(
        &self,
        role: &str,
        extension: &str,
    ) -> Result<PathBuf, SubjectMaskRuntimeError> {
        let token = self
            .scratch_sequence
            .fetch_update(Ordering::SeqCst, Ordering::SeqCst, |current| {
                current.checked_add(1)
            })
            .map_err(|_| SubjectMaskRuntimeError::TokenExhausted)?
            + 1;
        Ok(self
            .scratch_root
            .join(format!("subject-mask-{role}-{token}.{extension}")))
    }
}

fn input_source_revision(input_content_hash: &str) -> String {
    format!("shadow:subject-mask/artifact:{input_content_hash}")
}

fn validate_input_jpeg(bytes: &[u8]) -> Result<(), SubjectMaskRuntimeError> {
    if bytes.is_empty() || bytes.len() > MAX_PROVIDER_INPUT_JPEG_BYTES {
        Err(SubjectMaskRuntimeError::InputSize(bytes.len()))
    } else {
        Ok(())
    }
}

fn cancelled_stage_receipt(invocation: &SubjectMaskInvocation) -> DerivedRasterStageReceipt {
    DerivedRasterStageReceipt {
        request_id: invocation.request_id.clone(),
        generation: invocation.generation,
        usage: RuntimeUsage::default(),
        outcome: shadow_core::DerivedRasterStageOutcome::Cancelled,
    }
}

#[derive(Debug)]
struct PreverifiedSubjectMaskProvider {
    route: ExecutionRouteIdentity,
    plan: ExecutionPlanIdentity,
    payload: AiGeneratedPayload,
}

impl RuntimeProvider for PreverifiedSubjectMaskProvider {
    type Output = AiGeneratedPayload;

    fn route(&self) -> &ExecutionRouteIdentity {
        &self.route
    }

    fn execution_plan(&self) -> &ExecutionPlanIdentity {
        &self.plan
    }

    fn supports(&self, capability: AiCapability) -> bool {
        capability == AiCapability::SubjectMask
    }

    fn execute(
        &self,
        _execution: &AdmittedExecution,
        cancellation: &CancellationToken,
        _progress: &RuntimeProgressReporter<'_>,
    ) -> ProviderTerminal<Self::Output> {
        if cancellation.is_cancelled() {
            ProviderTerminal::Cancelled {
                usage: RuntimeUsage::default(),
            }
        } else {
            ProviderTerminal::Succeeded {
                output: self.payload.clone(),
                usage: RuntimeUsage::default(),
            }
        }
    }
}

fn write_verified_soft_mask(
    path: &Path,
    samples: &[u8],
    raster_extent: RasterExtent,
) -> Result<(), SubjectMaskRuntimeError> {
    let expected = u64::from(raster_extent.width)
        .checked_mul(u64::from(raster_extent.height))
        .and_then(|value| usize::try_from(value).ok())
        .ok_or(SubjectMaskRuntimeError::RuntimeMaskMalformed)?;
    if samples.len() != expected {
        return Err(SubjectMaskRuntimeError::RuntimeMaskMalformed);
    }
    let mut file = OpenOptions::new()
        .write(true)
        .create_new(true)
        .open(path)
        .map_err(SubjectMaskRuntimeError::Scratch)?;
    if let Err(error) = file.write_all(samples).and_then(|()| file.sync_all()) {
        let _ = fs::remove_file(path);
        return Err(SubjectMaskRuntimeError::Scratch(error));
    }
    Ok(())
}

fn soft_mask_payload(
    samples: &[u8],
    raster_extent: RasterExtent,
    coordinate_extent: RasterExtent,
    semantic: MaskSemantic,
) -> Result<AiGeneratedPayload, SubjectMaskRuntimeError> {
    let artifact = shadow_ai::GeneratedArtifactReference::new(
        ArtifactHashAlgorithm::Blake3_256,
        blake3::hash(samples).to_hex().to_string(),
        u64::try_from(samples.len()).map_err(|_| SubjectMaskRuntimeError::RuntimeMaskMalformed)?,
        SOFT_MASK_MEDIA_TYPE.into(),
        SOFT_MASK_ENCODING_VERSION,
    )
    .map_err(|_| SubjectMaskRuntimeError::RuntimeMaskMalformed)?;
    Ok(AiGeneratedPayload::SoftMask(SoftMaskArtifact {
        artifact,
        raster_extent,
        coordinate_extent,
        coordinate_space: MaskCoordinateSpace::Original,
        encoding: SoftMaskEncoding::Gray8Unorm,
        semantic,
    }))
}

fn infer_route_and_plan(
    provenance: &shadow_ai::VisionProvenance,
    api_contract_revision: &str,
) -> Result<(ExecutionRouteIdentity, RunPlan), SubjectMaskRuntimeError> {
    crate::infer_execution_plan::admit(provenance, api_contract_revision).map_err(|error| {
        match error {
            crate::infer_execution_plan::AdmissionError::FallbackDisclosed => {
                SubjectMaskRuntimeError::RuntimeFallbackDisclosed
            }
            crate::infer_execution_plan::AdmissionError::MalformedProvenance => {
                SubjectMaskRuntimeError::RuntimeProvenanceMalformed
            }
        }
    })
}

#[derive(Debug, Error)]
pub(crate) enum SubjectMaskRuntimeError {
    #[error("subject-mask input JPEG size {0} is outside the bounded contract")]
    InputSize(usize),
    #[error("subject-mask photo identity is invalid")]
    InvalidPhotoId,
    #[error("subject-mask point prompt is invalid")]
    InvalidPrompt,
    #[error("subject-mask scratch output token space is exhausted")]
    TokenExhausted,
    #[error("Infer Runtime returned a subject mask for a different input geometry")]
    RuntimeGeometryMismatch,
    #[error("Infer Runtime returned a malformed subject probability mask")]
    RuntimeMaskMalformed,
    #[error("no foreground subject matched a visible region")]
    SubjectNotFound,
    #[cfg(target_os = "macos")]
    #[error("Apple Vision foreground selection failed: {0}")]
    Vision(String),
    #[cfg(not(target_os = "macos"))]
    #[error("automatic foreground selection with Vision requires macOS")]
    VisionUnavailable,
    #[error("Infer Runtime disclosed a forbidden execution-provider fallback")]
    RuntimeFallbackDisclosed,
    #[error("Infer Runtime returned malformed subject-mask provenance")]
    RuntimeProvenanceMalformed,
    #[error("create subject-mask scratch directory")]
    Scratch(#[source] std::io::Error),
    #[error(transparent)]
    RuntimeContract(#[from] shadow_ai::RuntimeContractError),
    #[error(transparent)]
    Infer(#[from] shadow_ai::InferRuntimeClientError),
    #[error(transparent)]
    People(#[from] crate::subject_mask_people::SubjectMaskPeopleError),
    #[error("stage subject-mask provider output")]
    Stage(#[source] DerivedRasterStageError),
}

#[cfg(test)]
mod tests;
