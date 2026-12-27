//! Bounded pending import work, latest visible identities, and background fairness.
//! Only scheduling changes: every accepted job keeps its original completion and source guard.

use super::InspectionMessage;
use shadow_domain::RepresentationId;
use std::{
    collections::{HashMap, VecDeque},
    sync::{Arc, Condvar, Mutex},
    time::Duration,
};

pub const MAX_VISIBLE_REFINEMENTS: usize = 512;
const PRIORITY_BURST: usize = 8;

#[derive(Debug, Default)]
struct Visible {
    selected: Option<RepresentationId>,
    ranks: HashMap<RepresentationId, usize>,
}

/// One import's transient viewport hint. Replacing it never cancels durable work.
#[derive(Debug, Clone, Default)]
pub struct RefinementPriority(Arc<Mutex<Visible>>);

impl RefinementPriority {
    /// The viewport supplies on-screen representations before adjacent rows.
    /// Keep that order even when file discovery enqueues them in a different order.
    pub fn replace(&self, selected: Option<RepresentationId>, visible: &[RepresentationId]) {
        let mut state = self
            .0
            .lock()
            .unwrap_or_else(std::sync::PoisonError::into_inner);
        state.selected = selected;
        state.ranks.clear();
        for (rank, id) in visible.iter().take(MAX_VISIBLE_REFINEMENTS).enumerate() {
            state.ranks.entry(*id).or_insert(rank);
        }
    }
}

#[derive(Debug)]
struct QueueState<Job> {
    jobs: VecDeque<Job>,
    closed: bool,
    priority_streak: usize,
}

#[derive(Debug)]
pub(in crate::decode_inspection) struct PriorityQueue<Job> {
    state: Mutex<QueueState<Job>>,
    changed: Condvar,
    priority: RefinementPriority,
    capacity: usize,
    inspection: fn(&Job) -> &InspectionMessage,
}

impl<Job> PriorityQueue<Job> {
    pub(super) fn new(
        priority: RefinementPriority,
        capacity: usize,
        inspection: fn(&Job) -> &InspectionMessage,
    ) -> Self {
        Self {
            state: Mutex::new(QueueState {
                jobs: VecDeque::new(),
                closed: false,
                priority_streak: 0,
            }),
            changed: Condvar::new(),
            priority,
            capacity,
            inspection,
        }
    }

    pub(in crate::decode_inspection) fn push(&self, job: Job) -> Result<u64, Box<Job>> {
        let cancellation = &(self.inspection)(&job).cancellation;
        let mut full_events = 0_u64;
        let mut state = self
            .state
            .lock()
            .unwrap_or_else(std::sync::PoisonError::into_inner);
        while state.jobs.len() >= self.capacity && !state.closed && !cancellation.is_cancelled() {
            full_events = full_events.saturating_add(1);
            state = self
                .changed
                .wait_timeout(state, Duration::from_millis(10))
                .unwrap_or_else(std::sync::PoisonError::into_inner)
                .0;
        }
        if state.closed || cancellation.is_cancelled() {
            return Err(Box::new(job));
        }
        state.jobs.push_back(job);
        self.changed.notify_one();
        Ok(full_events)
    }

    pub(super) fn pop(&self) -> Option<Job> {
        let mut state = self
            .state
            .lock()
            .unwrap_or_else(std::sync::PoisonError::into_inner);
        loop {
            if !state.jobs.is_empty() {
                let visible = self
                    .priority
                    .0
                    .lock()
                    .unwrap_or_else(std::sync::PoisonError::into_inner);
                let preferred = if state.priority_streak < PRIORITY_BURST
                    && (visible.selected.is_some() || !visible.ranks.is_empty())
                {
                    let selected = visible.selected.and_then(|id| {
                        state
                            .jobs
                            .iter()
                            .position(|job| (self.inspection)(job).request.representation_id == id)
                    });
                    selected.or_else(|| {
                        state
                            .jobs
                            .iter()
                            .enumerate()
                            .filter_map(|(index, job)| {
                                let id = (self.inspection)(job).request.representation_id;
                                visible.ranks.get(&id).map(|rank| (rank, index))
                            })
                            .min()
                            .map(|(_, index)| index)
                    })
                } else {
                    None
                };
                state.priority_streak = if preferred.is_some() {
                    state.priority_streak + 1
                } else {
                    0
                };
                let job = state.jobs.remove(preferred.unwrap_or(0));
                self.changed.notify_all();
                return job;
            }
            if state.closed {
                return None;
            }
            state = self
                .changed
                .wait(state)
                .unwrap_or_else(std::sync::PoisonError::into_inner);
        }
    }

    pub(super) fn close(&self) {
        self.state
            .lock()
            .unwrap_or_else(std::sync::PoisonError::into_inner)
            .closed = true;
        self.changed.notify_all();
    }
}

#[cfg(test)]
mod tests;
