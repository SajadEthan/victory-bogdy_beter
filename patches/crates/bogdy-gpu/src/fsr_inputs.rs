//! V2.8, AMD: the FSR upscaler's inputs against the frame's render size.
//! FidelityFX-SDK issue #218 (26-11-2026): FSR 4.1.2's output is corrupt
//! when the colour, depth or motion vector textures are larger than
//! `renderSize`, as with dynamic resolution into targets made for the
//! largest size (even without auto exposure).
//!
//! Always (log only, free): a dispatch whose colour, depth or motion vectors
//! (these at render size; not with display-size motion vectors) are larger
//! than its render size is counted, the first one said with its sizes and
//! the FSR version, and the count every 30 s while it happens.
//!
//! `BOGDY_FSR_INPUT_FIT` (only with FSR 4): such inputs are
//! described to the runtime with the render size as their width and height
//! (the texture is the same; the frame's part of it starts at its corner, as
//! FSR reads it). A guard for the A/B of #218: whether the runtime sizes its
//! reads by the description is not documented. On the RDNA 2 stable build it
//! is **on by default** for FSR 4 (it prevents the corrupt picture of
//! FidelityFX-SDK #218, which shows as black/coloured spots in transparent
//! surfaces); `0`/`off`/`false`/`no` restores the old behaviour. A copy into
//! exact-size textures is not possible for depth (D3D12 copies a depth
//! texture whole only) and would cost memory and bandwidth.
//!
//! cyberpunk-rdna2: the dispatch path keeps its per-frame working set on the
//! stack (no `Vec` allocation per dispatch).

use std::sync::OnceLock;
use std::sync::atomic::{AtomicBool, AtomicU64, Ordering::Relaxed};

use crate::ffx::Resource;

/// The inputs looked at (places in the dispatch): colour, depth, motion vectors.
const COLOUR: usize = 0;
const DEPTH: usize = 1;
const VECTORS: usize = 2;

/// The places larger than the render size, in a fixed buffer (no heap
/// allocation on the dispatch path).
pub(crate) struct Oversized {
    places: [usize; 3],
    len: usize,
}

impl Oversized {
    pub(crate) fn as_slice(&self) -> &[usize] {
        &self.places[..self.len]
    }

    pub(crate) fn is_empty(&self) -> bool {
        self.len == 0
    }
}

/// Whether `size` is larger than `render` on either side.
pub(crate) fn oversized(size: [u32; 2], render: [u32; 2]) -> bool {
    render[0] != 0 && render[1] != 0 && (size[0] > render[0] || size[1] > render[1])
}

/// The places of the inputs larger than `render` (motion vectors only when
/// they are at render size).
pub(crate) fn oversized_inputs(resources: &[Resource; 7], render: [u32; 2], vectors_at_output: bool) -> Oversized {
    let mut out = Oversized { places: [0; 3], len: 0 };
    for i in [COLOUR, DEPTH, VECTORS] {
        if i == VECTORS && vectors_at_output {
            continue;
        }
        let r = &resources[i];
        if r.resource.is_null() {
            continue;
        }
        if oversized([r.description.width, r.description.height], render) {
            out.places[out.len] = i;
            out.len += 1;
        }
    }
    out
}

/// The descriptions of `places` given the render size (`BOGDY_FSR_INPUT_FIT`).
pub(crate) fn fit(resources: &mut [Resource; 7], places: &[usize], render: [u32; 2]) {
    for &i in places {
        let d = &mut resources[i].description;
        d.width = d.width.min(render[0]);
        d.height = d.height.min(render[1]);
    }
}

fn fit_switch(value: Option<&str>) -> bool {
    match value.map(str::trim) {
        None | Some("") => true,
        Some(v) => !matches!(v.to_ascii_lowercase().as_str(), "0" | "off" | "false" | "no"),
    }
}

fn fit_asked() -> bool {
    static ON: OnceLock<bool> = OnceLock::new();
    *ON.get_or_init(|| fit_switch(bogdy_core::switches::var("BOGDY_FSR_INPUT_FIT").as_deref()))
}

/// Whether the FSR version running is 4.x.
fn fsr4() -> bool {
    crate::fsr::version().is_some_and(|v| v.trim_start_matches(|c: char| !c.is_ascii_digit()).starts_with('4'))
}

static OVERSIZED: AtomicU64 = AtomicU64::new(0);
static FITTED: AtomicU64 = AtomicU64::new(0);

/// At a dispatch with the host resources in `resources` and render size
/// `render`: counted and said where an input is larger, and fitted where asked.
pub(crate) fn check(resources: &mut [Resource; 7], render: [u32; 2], vectors_at_output: bool) {
    let places = oversized_inputs(resources, render, vectors_at_output);
    if places.is_empty() {
        return;
    }
    let n = OVERSIZED.fetch_add(1, Relaxed) + 1;
    let four = fsr4();
    static SAID: AtomicBool = AtomicBool::new(false);
    if !SAID.swap(true, Relaxed) {
        let mut sizes = [String::new(), String::new(), String::new()];
        let places = places.as_slice();
        for (slot, &i) in sizes.iter_mut().zip(places) {
            *slot = format!("{}: {}x{}", i, resources[i].description.width, resources[i].description.height);
        }
        tracing::warn!(
            render = format_args!("{}x{}", render[0], render[1]),
            inputs = ?&sizes[..places.len()],
            version = crate::fsr::version().as_deref().unwrap_or("?"),
            fit = four && fit_asked(),
            "FSR: inputs larger than the render size (colour 0, depth 1, motion vectors 2); FSR 4.1.2 can draw a \
             corrupt picture so (FidelityFX-SDK #218). BOGDY_FSR_INPUT_FIT=1 describes them at the render size \
             (said once; counted)"
        );
    }
    if four && fit_asked() {
        fit(resources, places.as_slice(), render);
        FITTED.fetch_add(1, Relaxed);
    }
    // Every 30 s while it happens (at 30 fps: every 900th such dispatch).
    if n.is_multiple_of(900) {
        tracing::debug!(
            oversized = n,
            fitted = FITTED.load(Relaxed),
            "FSR: dispatches with inputs larger than the render size since the start"
        );
    }
}

#[cfg(test)]
mod tests {
    use super::{fit, fit_switch, oversized, oversized_inputs};
    use crate::ffx::Resource;

    fn named(w: u32, h: u32) -> Resource {
        let mut r = Resource::NONE;
        r.resource = 8 as *mut _;
        r.description.width = w;
        r.description.height = h;
        r
    }

    #[test]
    fn should_tell_larger_inputs_from_fitting_ones() {
        assert!(!oversized([1706, 960], [1706, 960]));
        assert!(oversized([2560, 1440], [1706, 960]));
        assert!(oversized([1706, 961], [1706, 960]));
        assert!(!oversized([2560, 1440], [0, 0]));
    }

    #[test]
    fn should_pick_colour_depth_and_render_size_vectors_only() {
        let mut rs = [Resource::NONE; 7];
        rs[0] = named(2560, 1440);
        rs[1] = named(1706, 960);
        rs[2] = named(2560, 1440);
        rs[6] = named(2560, 1440);
        assert_eq!(oversized_inputs(&rs, [1706, 960], false).as_slice(), &[0, 2][..]);
        assert_eq!(oversized_inputs(&rs, [1706, 960], true).as_slice(), &[0][..]);
        let places = oversized_inputs(&rs, [1706, 960], false);
        fit(&mut rs, places.as_slice(), [1706, 960]);
        assert_eq!((rs[0].description.width, rs[0].description.height), (1706, 960));
        assert_eq!(rs[6].description.width, 2560);
        assert!(oversized_inputs(&rs, [1706, 960], false).is_empty());
        assert!(fit_switch(None) && fit_switch(Some("1")) && fit_switch(Some(" on ")));
        assert!(!fit_switch(Some("0")) && !fit_switch(Some("off")) && !fit_switch(Some("false")) && !fit_switch(Some("no")));
    }
}
