//! cyberpunk-rdna2: FSR 4.1.2 and AMD FSR frame generation on RDNA 2
//! (RX 6800 XT).
//!
//! One place for the RDNA 2 defaults and sizes the FSR/FG paths share, as
//! pure functions that can be tested without a D3D12 device:
//!
//! - HUDless capture on by default on AMD when `BOGDY_FSR_HUDLESS` is unset
//!   (explicit `off`/`0` keeps it off): stops the interface ghosting in
//!   FSR-generated frames on the layer's own pacer (RX 6000).
//! - temporal history reset after a pause of over one second on AMD by
//!   default (`BOGDY_UPSCALER_PAUSE_RESET`; explicit off keeps the old
//!   behaviour): avoids smearing old frames after menus/loading/the map.
//! - idle copy and HUDless ring trim on AMD by default
//!   (`BOGDY_FG_POOL_TRIM`), so the HUDless ring and frame-generation input
//!   copies return VRAM when idle and do not hold hundreds of MiB.
//! - frame-generation depth/motion-vector inputs are copied at the size the
//!   runtime reads (render size for depth and render-size motion vectors;
//!   upscale size when motion vectors are at display resolution), never
//!   larger, and the resource descriptions passed to the runtime are fitted
//!   to those sizes (the FSR 4.1.2 FidelityFX-SDK #218 oversized-input guard,
//!   extended to FSR frame generation).
//! - FSR frame-generation provider path: RX 6800 XT (RDNA 2) has no native
//!   FSR 4 frame generation; the runtime's FSR 3.1 frame interpolation
//!   provider is the documented fallback.

pub(crate) const HUDLESS_VAR: &str = "BOGDY_FSR_HUDLESS";
pub(crate) const PAUSE_RESET_VAR: &str = "BOGDY_UPSCALER_PAUSE_RESET";
pub(crate) const POOL_TRIM_VAR: &str = "BOGDY_FG_POOL_TRIM";

/// Parses a boolean switch, returning `default` when it is unset, empty,
/// `auto`/`default`, or not a known value: `1/on/true/yes` is true,
/// `0/off/false/no` is false.
pub(crate) fn switch(value: Option<&str>, default: bool) -> bool {
    let Some(raw) = value.map(str::trim) else {
        return default;
    };
    if raw.is_empty() {
        return default;
    }
    match raw.to_ascii_lowercase().as_str() {
        "1" | "on" | "true" | "yes" => true,
        "0" | "off" | "false" | "no" => false,
        _ => default,
    }
}

/// The colour without the interface (`BOGDY_FSR_HUDLESS`) on AMD: on by
/// default when the switch says nothing; explicit `off`/`0` turns it off.
/// Not AMD: never.
pub(crate) fn fsr_hudless_enabled(value: Option<&str>, amd: bool) -> bool {
    amd && switch(value, true)
}

/// History reset after a long pause (`BOGDY_UPSCALER_PAUSE_RESET`): on by
/// default on AMD; explicit `0`/`off` restores the old off behaviour.
pub(crate) fn pause_reset_enabled(value: Option<&str>, amd: bool) -> bool {
    switch(value, amd)
}

/// Idle copy and HUDless ring trimming (`BOGDY_FG_POOL_TRIM`): on by default
/// on AMD so the copies and ring return VRAM when idle; explicit off keeps
/// them allocated for the whole run.
pub(crate) fn pool_trim_enabled(value: Option<&str>, amd: bool) -> bool {
    switch(value, amd)
}

/// The size of the part of an input texture the frame uses: never larger
/// than the source texture. A zero dimension stays zero.
pub(crate) fn copy_region(source: [u32; 2], wanted: [u32; 2]) -> [u32; 2] {
    let pick = |s: u32, w: u32| match (s, w) {
        (0, _) => 0,
        (_, 0) => s,
        _ => s.min(w),
    };
    [pick(source[0], wanted[0]), pick(source[1], wanted[1])]
}

/// The size of the motion vectors frame generation reads: render size
/// normally, the upscaled/display size with display-resolution motion
/// vectors.
pub(crate) fn vectors_size(render: [u32; 2], upscale: [u32; 2], at_output: bool) -> [u32; 2] {
    if at_output && upscale[0] != 0 && upscale[1] != 0 {
        upscale
    } else {
        render
    }
}

/// Whether a copy region matches the whole source (a full `CopyResource`).
pub(crate) fn whole_source(source: [u32; 2], region: [u32; 2]) -> bool {
    source == region
}

/// Which FSR frame-generation provider is running: native FSR 4 frame
/// generation on cards that offer it (RX 9000/RDNA 4), else FSR 3.1 frame
/// interpolation (RX 6800 XT/RDNA 2 fallback).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(crate) enum FgPath {
    NativeFsr4,
    Fsr31Fallback,
}

impl FgPath {
    pub(crate) fn label(self) -> &'static str {
        match self {
            Self::NativeFsr4 => "native FSR 4 frame generation",
            Self::Fsr31Fallback => "FSR 3.1 frame interpolation fallback (this card offers no native FSR 4 frame generation; RDNA 2 path)",
        }
    }
}

/// The path of the provider the runtime reports (`4.0.2`, `3.1.6`, `?`).
pub(crate) fn fg_path(provider: &str) -> FgPath {
    if provider.trim_start().starts_with('4') {
        FgPath::NativeFsr4
    } else {
        FgPath::Fsr31Fallback
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn switches_respect_explicit_values_and_defaults() {
        assert!(switch(Some("1"), false));
        assert!(switch(Some(" ON "), false));
        assert!(switch(Some("true"), false));
        assert!(switch(Some("yes"), false));
        assert!(!switch(Some("0"), true));
        assert!(!switch(Some("off"), true));
        assert!(!switch(Some("false"), true));
        assert!(!switch(Some("no"), true));
        assert!(switch(None, true));
        assert!(!switch(None, false));
        assert!(switch(Some(""), true));
        assert!(switch(Some("auto"), true));
        assert!(switch(Some("default"), true));
        assert!(!switch(Some("junk"), false));
        assert!(switch(Some("junk"), true));
    }

    #[test]
    fn hudless_pause_reset_and_pool_trim_follow_the_amd_defaults() {
        assert!(fsr_hudless_enabled(None, true));
        assert!(fsr_hudless_enabled(Some("on"), true));
        assert!(!fsr_hudless_enabled(Some("off"), true));
        assert!(!fsr_hudless_enabled(Some("0"), true));
        assert!(!fsr_hudless_enabled(None, false));
        assert!(!fsr_hudless_enabled(Some("on"), false));

        assert!(pause_reset_enabled(None, true));
        assert!(pause_reset_enabled(Some("1"), true));
        assert!(!pause_reset_enabled(Some("off"), true));
        assert!(!pause_reset_enabled(None, false));
        assert!(pause_reset_enabled(Some("on"), false));

        assert!(pool_trim_enabled(None, true));
        assert!(!pool_trim_enabled(Some("0"), true));
        assert!(!pool_trim_enabled(None, false));
        assert!(pool_trim_enabled(Some("1"), false));
    }

    #[test]
    fn copy_regions_and_vector_sizes_follow_the_frame() {
        assert_eq!(copy_region([2560, 1440], [1920, 1080]), [1920, 1080]);
        assert_eq!(copy_region([1920, 1080], [2560, 1440]), [1920, 1080]);
        assert_eq!(copy_region([0, 1440], [1920, 1080]), [0, 1080]);
        assert_eq!(copy_region([1920, 1080], [0, 0]), [1920, 1080]);
        assert!(whole_source([1920, 1080], [1920, 1080]));
        assert!(!whole_source([2560, 1440], [1920, 1080]));

        assert_eq!(vectors_size([1920, 1080], [2560, 1440], false), [1920, 1080]);
        assert_eq!(vectors_size([1920, 1080], [2560, 1440], true), [2560, 1440]);
        assert_eq!(vectors_size([1920, 1080], [0, 0], true), [1920, 1080]);
    }

    #[test]
    fn fg_provider_path_separates_fsr4_from_fsr31_fallback() {
        assert_eq!(fg_path("4.0.2"), FgPath::NativeFsr4);
        assert_eq!(fg_path("4.1.2"), FgPath::NativeFsr4);
        assert_eq!(fg_path("3.1.6"), FgPath::Fsr31Fallback);
        assert_eq!(fg_path("?"), FgPath::Fsr31Fallback);
        assert!(FgPath::Fsr31Fallback.label().contains("FSR 3.1"));
        assert!(FgPath::NativeFsr4.label().contains("native FSR 4"));
    }
}
