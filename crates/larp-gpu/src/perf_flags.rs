//! Environment-variable feature flags for GPU CPU-overhead optimizations.
//! Every optimization defaults to ON; set `<FLAG>=0` or `<FLAG>=off` to
//! disable it for A/B testing without rebuilding.

use std::sync::OnceLock;

#[inline]
pub(crate) fn env_bool(cell: &OnceLock<bool>, var: &str, label: &str) -> bool {
    *cell.get_or_init(|| {
        let on = flag_on(std::env::var_os(var).as_deref());
        tracing::info!(on, "perf: {label} ({var})");
        on
    })
}

/// Whether a flag's value leaves its optimization on: unset, or anything but
/// `0` / `off`. The value is trimmed first: `set LARP_OPT_COPY_BATCH=0 ` in a
/// `.cmd` keeps the space, and the switch must still turn the path off.
fn flag_on(value: Option<&std::ffi::OsStr>) -> bool {
    value
        .and_then(|v| v.to_str())
        .map(str::trim)
        .is_none_or(|v| v != "0" && !v.eq_ignore_ascii_case("off"))
}

#[inline]
pub(crate) fn fast_heap_tables() -> bool {
    static ON: OnceLock<bool> = OnceLock::new();
    env_bool(&ON, "LARP_FAST_HEAP_TABLES", "fast heap table cache")
}

#[inline]
pub(crate) fn opt_copy_batch() -> bool {
    static ON: OnceLock<bool> = OnceLock::new();
    env_bool(&ON, "LARP_OPT_COPY_BATCH", "copy-upload batching & coalescing")
}

#[inline]
pub(crate) fn opt_view_mirror() -> bool {
    static ON: OnceLock<bool> = OnceLock::new();
    env_bool(&ON, "LARP_OPT_VIEW_MIRROR", "descriptor view mirror fast path")
}

#[inline]
pub(crate) fn opt_list_reuse() -> bool {
    static ON: OnceLock<bool> = OnceLock::new();
    env_bool(&ON, "LARP_OPT_LIST_REUSE", "command-list reset/recycle fast path")
}

#[inline]
pub(crate) fn opt_release_held() -> bool {
    static ON: OnceLock<bool> = OnceLock::new();
    env_bool(
        &ON,
        "LARP_OPT_RELEASE_HELD",
        "non-blocking release_held + bounded COM reaper",
    )
}

/// Whether to install the title's native fence wait detour on supported builds.
pub fn opt_fence_wait() -> bool {
    static ON: OnceLock<bool> = OnceLock::new();
    env_bool(&ON, "LARP_OPT_FENCE_WAIT", "title fence wait")
}

#[inline]
pub(crate) fn opt_skip_untouched_lists() -> bool {
    static ON: OnceLock<bool> = OnceLock::new();
    env_bool(
        &ON,
        "LARP_OPT_SKIP_UNTOUCHED_LISTS",
        "skip submitting untouched title command lists",
    )
}

/// Opt-in (`LARP_DEFER_RECORD`): the title's commands go through a queue on
/// their list (`crate::list::with_state`) before they reach the host list.
/// `1`/`on`: the queue runs at once, on the title's thread; `lazy`: it runs
/// only when something reads the host list (a barrier, a copy, the close),
/// still on the title's thread.
fn defer_mode() -> u8 {
    static MODE: OnceLock<u8> = OnceLock::new();
    *MODE.get_or_init(|| {
        let mode = defer_mode_of(std::env::var("LARP_DEFER_RECORD").ok().as_deref());
        tracing::info!(mode, "perf: title commands through a queue on their list (LARP_DEFER_RECORD; 1 at once, 2 lazy, 3 workers)");
        mode
    })
}

/// `LARP_DEFER_RECORD`'s value as a mode: 0 off (unset or anything else),
/// 1 at once, 2 lazy, 3 workers; trimmed and case-blind like the other flags.
fn defer_mode_of(value: Option<&str>) -> u8 {
    match value.map(|v| v.trim().to_ascii_lowercase()).as_deref() {
        Some("1" | "on") => 1,
        Some("2" | "lazy") => 2,
        Some("3" | "worker") => 3,
        _ => 0,
    }
}

pub(crate) fn defer_record() -> bool {
    defer_mode() != 0
}

pub(crate) fn defer_lazy() -> bool {
    defer_mode() == 2
}

/// `worker`: the queues run on workers of their own (`crate::list`); the
/// title waits only where it reads a list (a barrier, a copy, the
/// submission).
pub(crate) fn defer_worker() -> bool {
    defer_mode() == 3
}

/// An announcement's bytes are taken with the fed heap's lock let go
/// (`crate::heapfeed`, `Feed`), not under it. A temporary kill switch: it goes,
/// and the path under the lock with it, once a stable release with it on has
/// been out for two weeks with no fault that turning it off cures.
#[inline]
pub(crate) fn opt_feed_unlocked() -> bool {
    static ON: OnceLock<bool> = OnceLock::new();
    env_bool(
        &ON,
        "LARP_OPT_FEED_UNLOCKED",
        "heap bytes taken with the feed's lock let go",
    )
}

/// [`opt_record_priority`]'s mode, read once.
static RECORD_PRIORITY: OnceLock<u8> = OnceLock::new();

/// `LARP_OPT_RECORD_PRIORITY` (opt-in, unlike the flags above): 1 (`1` or
/// `on`) raises the title's recording threads to `THREAD_PRIORITY_HIGHEST`
/// (`crate::list`'s `recording_priority`); 2 (`ab`) switches that at every
/// frame-rate line, for a measurement in one run; 0 (unset or anything
/// else) leaves them as the title made them.
pub(crate) fn opt_record_priority() -> u8 {
    *RECORD_PRIORITY.get_or_init(|| {
        let mode = record_priority_mode(std::env::var("LARP_OPT_RECORD_PRIORITY").ok().as_deref());
        tracing::info!(mode, "perf: title recording threads at HIGHEST priority (LARP_OPT_RECORD_PRIORITY)");
        mode
    })
}

/// [`opt_record_priority`]'s mode if it has been read (at the first reset of
/// a title list), else 0, without reading it: a report line asks this and
/// says nothing of the setting before the title has recorded anything.
pub(crate) fn record_priority_if_read() -> u8 {
    RECORD_PRIORITY.get().copied().unwrap_or(0)
}

/// The mode a value of `LARP_OPT_RECORD_PRIORITY` asks for: see
/// [`opt_record_priority`].
fn record_priority_mode(value: Option<&str>) -> u8 {
    match value.map(str::trim) {
        Some(v) if v == "1" || v.eq_ignore_ascii_case("on") => 1,
        Some(v) if v.eq_ignore_ascii_case("ab") => 2,
        _ => 0,
    }
}
#[cfg(test)]
mod tests {
    use super::{defer_mode_of, flag_on};
    use std::ffi::OsStr;

    #[test]
    fn unset_or_other_values_leave_the_optimization_on() {
        assert!(flag_on(None));
        assert!(flag_on(Some(OsStr::new("1"))));
        assert!(flag_on(Some(OsStr::new("on"))));
        assert!(flag_on(Some(OsStr::new(""))));
    }

    #[test]
    fn zero_or_off_turn_it_off_even_with_spaces() {
        for v in ["0", "off", "OFF", "Off", "0 ", " 0", "off ", "\t0\r\n"] {
            assert!(
                !flag_on(Some(OsStr::new(v))),
                "{v:?} should turn the flag off"
            );
        }
    }

    #[test]
    fn defer_record_modes_and_off_by_default() {
        for (v, mode) in [
            (None, 0),
            (Some(""), 0),
            (Some("0"), 0),
            (Some("off"), 0),
            (Some("yes"), 0),
            (Some("1"), 1),
            (Some("on"), 1),
            (Some("2"), 2),
            (Some(" Lazy "), 2),
            (Some("3"), 3),
            (Some("WORKER\n"), 3),
        ] {
            assert_eq!(defer_mode_of(v), mode, "{v:?}");
        }
    }

    #[test]
    fn record_priority_is_opt_in() {
        use super::record_priority_mode;
        for (v, mode) in [
            (None, 0),
            (Some(""), 0),
            (Some("0"), 0),
            (Some("off"), 0),
            (Some("yes"), 0),
            (Some("1"), 1),
            (Some(" on "), 1),
            (Some("ON"), 1),
            (Some("ab"), 2),
            (Some("AB\r\n"), 2),
        ] {
            assert_eq!(record_priority_mode(v), mode, "{v:?}");
        }
    }
}
