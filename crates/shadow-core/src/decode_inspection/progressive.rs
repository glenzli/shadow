//! Separate quick source/embedded-preview work from deterministic proxy refinement.
//!
//! Both stages own independent providers. The bounded handoff holds request metadata and
//! completion senders only: camera bytes live in the session sink, and developed pixels
//! never wait in a queue. One accepted request reaches exactly one terminal result.

use std::{
    path::Path,
    sync::{Arc, Mutex, atomic::AtomicUsize},
    thread::{self, JoinHandle},
};

use shadow_cache::ContentAddressedStore;
use shadow_catalog::CatalogHandle;

use crate::{
    performance::DecodePerformance,
    technical_observation::{
        TechnicalObservationActor, TechnicalObservationHandle,
        technical_analysis_preprocessing_version,
    },
};

use super::{
    contract::{
        DecodeInspectionError, DecodeInspectionOutcome, DecodeInspectionSummary, DecodeInspector,
        EmbeddedPreviewSink, PreviewCacheOutcome,
    },
    pool::actor::decode_inspector_contract,
    runtime_state::DecodeInspectionState,
    submission::{DecodeInspectionHandle, InspectionMessage},
    visual_cache::{
        VisualCacheContext, cache_embedded_preview, cache_generated_preview, cancelled_outcome,
        reuse_generated_proxy,
    },
    worker::{WorkerContext, inspect_source_and_record},
};

const QUICK_QUEUE_CAPACITY: usize = 96;
const REFINEMENT_QUEUE_CAPACITY: usize = 16_384;
// Scheduling policy has its own owner; workers retain source/publication semantics.
mod priority_queue;
pub(super) use priority_queue::PriorityQueue;
pub use priority_queue::{MAX_VISIBLE_REFINEMENTS, RefinementPriority};

struct RefinementJob {
    inspection: InspectionMessage,
    provider_id: String,
    provider_version: String,
    fallback: Option<PreviewCacheOutcome>,
}

struct Services {
    catalog: CatalogHandle,
    cache: ContentAddressedStore,
    state: Arc<Mutex<DecodeInspectionState>>,
    observer: TechnicalObservationHandle,
    sink: Arc<dyn EmbeddedPreviewSink>,
}

impl Services {
    fn finish(
        &self,
        inspection: InspectionMessage,
        result: Result<DecodeInspectionOutcome, DecodeInspectionError>,
    ) {
        self.state
            .lock()
            .unwrap_or_else(std::sync::PoisonError::into_inner)
            .summary
            .record(&result);
        let _ = inspection.response.send(result);
    }

    fn worker_context(&self) -> WorkerContext<'_> {
        WorkerContext {
            catalog: &self.catalog,
            cache: Some(&self.cache),
            technical_observer: Some(&self.observer),
            embedded_preview_sink: Some(self.sink.as_ref()),
            state: &self.state,
            profiled: false,
        }
    }

    fn visual_context<'a>(&'a self, job: &'a RefinementJob) -> VisualCacheContext<'a> {
        VisualCacheContext {
            catalog: &self.catalog,
            cache: &self.cache,
            technical_observer: Some(&self.observer),
            embedded_preview_sink: Some(self.sink.as_ref()),
            request: &job.inspection.request,
            provider_id: &job.provider_id,
            provider_version: &job.provider_version,
            cancellation: &job.inspection.cancellation,
        }
    }
}

/// A session-owned staged import pool. Shutdown drains quick admission first, then refinement.
pub struct ProgressiveInspectionPool {
    handle: DecodeInspectionHandle,
    quick_workers: Vec<JoinHandle<()>>,
    refinement_workers: Vec<JoinHandle<()>>,
    quick_queue: Arc<PriorityQueue<InspectionMessage>>,
    queue: Arc<PriorityQueue<RefinementJob>>,
    observer: Option<TechnicalObservationActor>,
}

impl std::fmt::Debug for ProgressiveInspectionPool {
    fn fmt(&self, formatter: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        formatter
            .debug_struct("ProgressiveInspectionPool")
            .field("quick_workers", &self.quick_workers.len())
            .field("refinement_workers", &self.refinement_workers.len())
            .finish_non_exhaustive()
    }
}

impl ProgressiveInspectionPool {
    /// Starts independent quick and refinement providers sharing one guarded publication path.
    ///
    /// # Errors
    /// Returns an error if construction, provider contracts, cache, or worker startup fails.
    pub fn spawn<I, F, E>(
        catalog: CatalogHandle,
        quick_count: usize,
        refinement_count: usize,
        factory: F,
        cache_root: &Path,
        sink: Arc<dyn EmbeddedPreviewSink>,
    ) -> Result<Self, DecodeInspectionError>
    where
        I: DecodeInspector,
        F: FnMut(usize) -> Result<I, E>,
        E: std::fmt::Display,
    {
        Self::spawn_with_priority(
            catalog,
            quick_count,
            refinement_count,
            factory,
            cache_root,
            sink,
            RefinementPriority::default(),
        )
    }

    /// Starts the same pipeline with an import-owned viewport priority handle.
    ///
    /// # Errors
    /// Returns the same provider, worker, or cache failures as [`Self::spawn`].
    #[allow(clippy::too_many_arguments)]
    pub fn spawn_with_priority<I, F, E>(
        catalog: CatalogHandle,
        quick_count: usize,
        refinement_count: usize,
        mut factory: F,
        cache_root: &Path,
        sink: Arc<dyn EmbeddedPreviewSink>,
        priority: RefinementPriority,
    ) -> Result<Self, DecodeInspectionError>
    where
        I: DecodeInspector,
        F: FnMut(usize) -> Result<I, E>,
        E: std::fmt::Display,
    {
        if quick_count == 0 || refinement_count == 0 {
            return Err(DecodeInspectionError::InvalidWorkerCount);
        }
        let mut inspectors = (0..quick_count + refinement_count)
            .map(|worker_index| {
                factory(worker_index).map_err(|error| DecodeInspectionError::WorkerFactory {
                    worker_index,
                    message: error.to_string(),
                })
            })
            .collect::<Result<Vec<_>, _>>()?;
        let contract = decode_inspector_contract(&inspectors[0]);
        for (worker_index, inspector) in inspectors.iter().enumerate().skip(1) {
            if decode_inspector_contract(inspector) != contract {
                return Err(DecodeInspectionError::WorkerContractMismatch { worker_index });
            }
        }
        let refiners = inspectors.split_off(quick_count);
        let cache = ContentAddressedStore::open(cache_root)?;
        let observer = TechnicalObservationActor::spawn_for_progressive_import(
            catalog.clone(),
            cache.clone(),
        )?;
        let state = Arc::new(Mutex::new(DecodeInspectionState::default()));
        let services = Arc::new(Services {
            catalog,
            cache,
            state: Arc::clone(&state),
            observer: observer.handle(),
            sink,
        });
        let quick_queue = Arc::new(PriorityQueue::new(
            priority.clone(),
            QUICK_QUEUE_CAPACITY,
            |inspection| inspection,
        ));
        let queue = Arc::new(PriorityQueue::new(
            priority,
            REFINEMENT_QUEUE_CAPACITY,
            |job: &RefinementJob| &job.inspection,
        ));
        let mut pool = Self {
            handle: DecodeInspectionHandle {
                senders: Arc::from([]),
                next_worker: Arc::new(AtomicUsize::new(0)),
                priority_queue: Some(Arc::clone(&quick_queue)),
                state,
                provider_id: contract.provider_id,
                provider_version: contract.provider_version,
                proxy_variant_key: contract.proxy_variant_key,
                technical_preprocessing_version: Some(Arc::from(
                    technical_analysis_preprocessing_version(),
                )),
                supports_original_raw: contract.supports_original_raw,
                supported_original_raster_extensions: contract.supported_original_raster_extensions,
                caches_previews: true,
                profiled: false,
            },
            quick_workers: Vec::new(),
            refinement_workers: Vec::new(),
            quick_queue,
            queue,
            observer: Some(observer),
        };
        for (index, inspector) in refiners.into_iter().enumerate() {
            let services = Arc::clone(&services);
            let quick_queue = Arc::clone(&pool.quick_queue);
            let queue = Arc::clone(&pool.queue);
            pool.refinement_workers.push(
                thread::Builder::new()
                    .name(format!("shadow-import-refinement-{index}"))
                    .spawn(move || {
                        guarded_worker(&services, &quick_queue, &queue, || {
                            run_refinement(inspector, &queue, &services)
                        })
                    })
                    .map_err(DecodeInspectionError::WorkerStart)?,
            );
        }
        for (index, inspector) in inspectors.into_iter().enumerate() {
            let services = Arc::clone(&services);
            let quick_queue = Arc::clone(&pool.quick_queue);
            let queue = Arc::clone(&pool.queue);
            let worker = thread::Builder::new()
                .name(format!("shadow-import-quick-{index}"))
                .spawn(move || {
                    guarded_worker(&services, &quick_queue, &queue, || {
                        let mut inspector = inspector;
                        while let Some(inspection) = quick_queue.pop() {
                            run_quick(&mut inspector, inspection, &queue, &services);
                        }
                    })
                })
                .map_err(DecodeInspectionError::WorkerStart)?;
            pool.quick_workers.push(worker);
        }
        Ok(pool)
    }

    #[must_use]
    pub fn handle(&self) -> DecodeInspectionHandle {
        self.handle.clone()
    }

    /// Drains both stages and returns exact terminal accounting.
    ///
    /// # Errors
    /// Returns an error if a worker or detached technical observer failed.
    pub fn shutdown_with_summary(
        mut self,
    ) -> Result<DecodeInspectionSummary, DecodeInspectionError> {
        self.stop_and_join()
    }

    fn stop_and_join(&mut self) -> Result<DecodeInspectionSummary, DecodeInspectionError> {
        self.quick_queue.close();
        self.handle
            .state
            .lock()
            .unwrap_or_else(std::sync::PoisonError::into_inner)
            .stopping = true;
        let mut unavailable = false;
        for worker in self.quick_workers.drain(..) {
            unavailable |= worker.join().is_err();
        }
        self.queue.close();
        for worker in self.refinement_workers.drain(..) {
            unavailable |= worker.join().is_err();
        }
        if let Some(observer) = self.observer.take() {
            observer.shutdown()?;
        }
        let state = self
            .handle
            .state
            .lock()
            .unwrap_or_else(std::sync::PoisonError::into_inner);
        if state.worker_panicked {
            return Err(DecodeInspectionError::WorkerPanicked);
        }
        if unavailable {
            return Err(DecodeInspectionError::WorkerUnavailable);
        }
        Ok(state.summary)
    }
}

impl Drop for ProgressiveInspectionPool {
    fn drop(&mut self) {
        let _ = self.stop_and_join();
    }
}

fn guarded_worker(
    services: &Services,
    quick_queue: &PriorityQueue<InspectionMessage>,
    queue: &PriorityQueue<RefinementJob>,
    run: impl FnOnce(),
) {
    if std::panic::catch_unwind(std::panic::AssertUnwindSafe(run)).is_err() {
        quick_queue.close();
        queue.close();
        let mut state = services
            .state
            .lock()
            .unwrap_or_else(std::sync::PoisonError::into_inner);
        state.worker_panicked = true;
        state.stopping = true;
    }
}

fn run_quick(
    inspector: &mut impl DecodeInspector,
    inspection: InspectionMessage,
    queue: &PriorityQueue<RefinementJob>,
    services: &Services,
) {
    let mut performance = DecodePerformance::default();
    let admission = inspect_source_and_record(
        inspector,
        &inspection.request,
        &inspection.cancellation,
        services.worker_context(),
        &mut performance,
    );
    let (provider_id, provider_version) = match admission {
        Ok(DecodeInspectionOutcome::Recorded {
            provider_id,
            provider_version,
            ..
        }) => (provider_id, provider_version),
        other => {
            services.finish(inspection, other);
            return;
        }
    };
    let mut job = RefinementJob {
        inspection,
        provider_id,
        provider_version,
        fallback: None,
    };
    if let Some(preview) =
        reuse_generated_proxy(inspector, services.visual_context(&job), &mut performance)
    {
        let result = Ok(DecodeInspectionOutcome::Recorded {
            provider_id: job.provider_id,
            provider_version: job.provider_version,
            preview,
        });
        services.finish(job.inspection, result);
        return;
    }
    job.fallback = cache_embedded_preview(
        inspector,
        services.visual_context(&job),
        &services.state,
        &mut performance,
        true,
    );
    if let Some(preview @ PreviewCacheOutcome::StoredEmbeddedPreview { .. }) = job.fallback {
        // A durable camera JPEG of sufficient size already has a Library frame.
        // Full development stays available on entering Precision or exporting.
        services.finish(
            job.inspection,
            Ok(DecodeInspectionOutcome::Recorded {
                provider_id: job.provider_id,
                provider_version: job.provider_version,
                preview,
            }),
        );
        return;
    }
    if let Some(PreviewCacheOutcome::Discarded(reason)) = &job.fallback {
        let result = Ok(DecodeInspectionOutcome::Discarded(*reason));
        services.finish(job.inspection, result);
        return;
    }
    if let Err(job) = queue.push(job) {
        let result = if job.inspection.cancellation.is_cancelled() {
            Ok(cancelled_outcome())
        } else {
            Err(DecodeInspectionError::WorkerUnavailable)
        };
        services.finish(job.inspection, result);
    }
}

fn run_refinement(
    mut inspector: impl DecodeInspector,
    queue: &PriorityQueue<RefinementJob>,
    services: &Services,
) {
    while let Some(mut job) = queue.pop() {
        let fallback = job.fallback.take();
        let preview = cache_generated_preview(
            &mut inspector,
            services.visual_context(&job),
            &services.state,
            &mut DecodePerformance::default(),
            fallback,
        );
        let result = Ok(DecodeInspectionOutcome::Recorded {
            provider_id: job.provider_id,
            provider_version: job.provider_version,
            preview,
        });
        services.finish(job.inspection, result);
    }
}

#[cfg(test)]
mod tests;
