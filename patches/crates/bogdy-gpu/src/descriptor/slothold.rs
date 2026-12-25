//! `BOGDY_SLOT_HOLD_INFLIGHT` (AMD only, **on by default** since the RDNA 2
//! stable build; the idea of larp #6652, written here for this layer):
//! dynamic descriptor slots given back
//! ([`super::host::HostHeap::release`]) go back to the free ring
//! only once every submission started when they were given back has
//! finished.
//!
//! Without the hold, a dynamic slot goes back the moment the lists that took
//! it are done with on the CPU (`crate::draw::State::tables_done` after the
//! submission is sent, or a list's reset or drop). The resource it showed is
//! retired against the running submissions (`crate::host::retire`), but the
//! slot itself can be taken by the next table at once and rewritten while a
//! list already on the card may still read it: the card then reads another
//! view, or one half written, at an address of the old resource's kind
//! (hypothesis H1b of the V2.8 hang study: page faults at junk addresses).
//! With the hold, a slot is rewritten only after those submissions finished,
//! exactly as `retire` keeps its resource; the cost is slot pressure (more
//! slots taken at once). When the ring runs short the due entries are given
//! back first (`HostHeap::dynamic`).
//!
//! The RDNA 2 stable build holds slots by default on AMD;
//! `BOGDY_SLOT_HOLD_INFLIGHT=0` (`off`, `false`, `no`) restores the old
//! behaviour for A/B testing.

use std::sync::Mutex;
use std::sync::atomic::{AtomicU64, Ordering::Relaxed};

/// The switch.
pub(crate) const VAR: &str = "BOGDY_SLOT_HOLD_INFLIGHT";

/// Whether `value` of [`VAR`] turns the hold on: on AMD, unset or empty means
/// on; `0`/`off`/`false`/`no` turns it off. On other vendors it stays off.
pub(crate) fn decide(value: Option<&str>, amd: bool) -> bool {
    if !amd {
        return false;
    }
    match value.map(str::trim) {
        None | Some("") => true,
        Some(v) => !matches!(v.to_ascii_lowercase().as_str(), "0" | "off" | "false" | "no"),
    }
}

/// [`decide`] for this run, read once.
pub(crate) fn on() -> bool {
    static ON: std::sync::OnceLock<bool> = std::sync::OnceLock::new();
    *ON.get_or_init(|| {
        let on = decide(bogdy_core::switches::var(VAR).as_deref(), crate::vendor::is_amd());
        if on {
            tracing::info!(
                "descriptor tables: dynamic slots given back wait for the submissions running then to finish \
                 (BOGDY_SLOT_HOLD_INFLIGHT)"
            );
        }
        on
    })
}

/// Slot ranges held, by run: given back early (the ring ran short) and held
/// at all, for the hang report.
static COUNTS: [AtomicU64; 2] = [const { AtomicU64::new(0) }; 2];

/// What the hold counts: ranges held, ranges given back before their
/// submissions finished because the ring ran short.
pub(crate) fn counts() -> [u64; 2] {
    [COUNTS[0].load(Relaxed), COUNTS[1].load(Relaxed)]
}

/// The ranges a heap holds back: `(first, n, started)`, `started` the number
/// of the last submission started when they were given back.
#[derive(Default)]
pub(crate) struct SlotHold {
    held: Mutex<Vec<(u32, u32, u64)>>,
    /// Entries in `held`: 0 lets [`SlotHold::take_due`] go by without the lock.
    count: AtomicU64,
}

impl SlotHold {
    /// Holds `n` slots from `first` until submission `started` has finished.
    pub(crate) fn push(&self, first: u32, n: u32, started: u64) {
        let mut held = self.held.lock().unwrap_or_else(|e| e.into_inner());
        held.push((first, n, started));
        self.count.store(held.len() as u64, Relaxed);
        COUNTS[0].fetch_add(1, Relaxed);
    }

    /// The ranges whose submissions have finished by `finished` (all of them
    /// with `all`: the ring ran short), taken out of the hold, oldest first.
    pub(crate) fn take_due(&self, finished: u64, all: bool) -> Vec<(u32, u32)> {
        if self.count.load(Relaxed) == 0 {
            return Vec::new();
        }
        let mut held = self.held.lock().unwrap_or_else(|e| e.into_inner());
        let mut due = Vec::new();
        held.retain(|&(first, n, started)| {
            let go = started <= finished || all;
            if go {
                if started > finished {
                    COUNTS[1].fetch_add(1, Relaxed);
                }
                due.push((first, n));
            }
            !go
        });
        self.count.store(held.len() as u64, Relaxed);
        due
    }

    /// Ranges held now.
    #[cfg_attr(not(test), allow(dead_code))]
    pub(crate) fn len(&self) -> usize {
        self.count.load(Relaxed) as usize
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn should_hold_by_default_on_amd_and_only_turn_off_when_asked() {
        assert!(decide(None, true));
        assert!(decide(Some(""), true));
        assert!(decide(Some("1"), true));
        assert!(decide(Some(" on "), true));
        assert!(!decide(Some("0"), true));
        assert!(!decide(Some("off"), true));
        assert!(!decide(Some("false"), true));
        assert!(!decide(Some("no"), true));
        assert!(!decide(Some("1"), false));
        assert!(!decide(None, false));
    }

    #[test]
    fn should_give_back_a_range_only_once_its_submissions_have_finished() {
        let hold = SlotHold::default();
        assert!(hold.take_due(0, false).is_empty());
        hold.push(10, 4, 5);
        hold.push(20, 2, 7);
        assert_eq!(hold.len(), 2);
        assert!(hold.take_due(4, false).is_empty());
        assert_eq!(hold.take_due(5, false), vec![(10, 4)]);
        assert_eq!(hold.len(), 1);
        assert!(hold.take_due(6, false).is_empty());
        assert_eq!(hold.take_due(9, false), vec![(20, 2)]);
        assert_eq!(hold.len(), 0);
    }

    #[test]
    fn should_give_back_everything_when_the_ring_runs_short() {
        let hold = SlotHold::default();
        hold.push(1, 1, 100);
        hold.push(2, 1, 3);
        assert_eq!(hold.take_due(3, true), vec![(1, 1), (2, 1)]);
        assert_eq!(hold.len(), 0);
    }
}
