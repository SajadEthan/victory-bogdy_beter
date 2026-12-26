# Test Report — cyberpunk-rdna2 Core 2 (3.1.1)

## Scope

This cumulative build covers:

- building the RDNA 2 stable core from the official 3.1.1 source;
- fixing the reported character-switch GPU device-removed hang through the descriptor-slot lifetime path;
- replacing the Victory/Bogdy start-picture branding with cyberpunk-rdna2;
- applying the cyberpunk palette to the F9 performance panel and shared overlay palette;
- Core 2: fixing the FSR 4.1.2 oversized-input/mask paths linked to black/corrupt transparent glass, and making the RDNA 2 LOD depth-reject tree shaders the default to remove tree LOD pop;
- packaging an installable Windows x64 (x86-64-v3) build with rollback instructions.

RT preset tuning, FSR Frame Generation optimization, the launcher and the benchmark/update center remain on the roadmap.

## Core 2: Glass and tree changes

### Likely causes found in source

- `crates/bogdy-gpu/src/fsr_inputs.rs` documents FidelityFX-SDK #218: FSR 4.1.2 draws a corrupt picture when colour, depth or motion-vector inputs are larger than `renderSize`, showing as incorrect/black spots on transparent and lit surfaces. The engine had `BOGDY_FSR_INPUT_FIT` off by default; on RDNA 2 the corrupted picture was therefore reachable.
- `crates/bogdy-gpu/src/fsr_masks.rs` documents that FSR 4 needs neither the reactive mask nor the transparency/composition mask, while the layer still passed the title's masks by default, which can feed glass artifacts.
- `crates/bogdy-gpu/src/shader_replace.rs` has the 13 `lod-depth` crossfade shaders (PR #403 / #303) that replace the tree/foliage LOD dither `discard` with a depth reject. They were opt-in on RDNA 2; upstream issue #490 names `271a87c54ac648a5` (trees/log piles) and records the visible tree LOD pop with the original programs.

### Code changes

- `crates/bogdy-gpu/src/fsr_inputs.rs`: `BOGDY_FSR_INPUT_FIT` is now on by default with FSR 4 (on any card); `0`/`off`/`false`/`no` disables it.
- `crates/bogdy-gpu/src/fsr_masks.rs`: with FSR 4 and no explicit `BOGDY_AMD_FSR_MASKS` value, neither mask is passed; FSR 3.1 and explicit `on`/`off`/mask variants behave as before.
- `crates/bogdy-gpu/src/shader_replace.rs`: `wanted_added_set` now receives AMD/RDNA3 state. `BOGDY_LOD_DEPTH_REJECT` defaults to `lod-depth` on RDNA 2 AMD when unset; explicit `0` disables it; RDNA 3 keeps `lod-whole` default and accepts explicit `1` for `lod-depth`.

### Limit

The glass fix is based on the engine's own documented FSR 4.1.2 corruption and mask paths; no physical RX 6800 XT run was available to photograph the cups/glasses before and after. Tree LOD is validated by the shader selection tests and upstream reports; visual validation on hardware is still required. Both defaults have an environment switch for A/B testing.

## Root-cause investigation (reported RDNA 2 crash)

- User report #591 / #618: `DXGI_ERROR_DEVICE_REMOVED` (`0x887A0005`), DRED summary says `DXGI_ERROR_DEVICE_HUNG` during an `ExecuteIndirect` compute command while switching to Lucia.
- DRED stopped at command 31 of 114: indirect compute program `a41f0b553a07e79d` (`RTShadowTrace32TemporalHQ_OneOver2RPP_TiledFarOnly`).
- Page fault at `0x5217e0708000`: no live allocation and no recently freed allocation; the view and sampler heaps showed the address past their ends.
- The hang report also logged: `descriptor slots: the last 256 of 2790623 ranges given back, 233 of them at once while submissions ran, 0 held for them (BOGDY_SLOT_HOLD_INFLIGHT)`.
- Source inspection (`crates/bogdy-gpu/src/descriptor/slothold.rs`): a dynamic descriptor slot was returned to the ring as soon as CPU-side lists finished, while GPU submissions could still read it. The existing opt-in fix holds the slot until all submissions in flight at release time finish. The RDNA 2 stable build enables that hold by default on AMD.

### Code change

- `crates/bogdy-gpu/src/descriptor/slothold.rs`
  - `decide(None, amd)` now returns `true` on AMD; `0`/`off`/`false`/`no` disables it; non-AMD stays off.
  - Updated the unit test to cover default-on and explicit off.

### Limit

This addresses the descriptor-lifetime bug shown in the DRED report. It is not a claim that every possible RDNA 2 hang is gone. Physical RX 6800 XT validation is still required; `BOGDY_SLOT_HOLD_INFLIGHT=0` is available for A/B testing.

## UI/theme changes

- `crates/bogdy-gpu/src/overlay/theme.rs`
  - Replaced the dark-red/metal palette with cyberpunk-rdna2 tokens: near-black violet ground, neon magenta accent, electric cyan, hot pink, neon yellow and violet.
  - Kept WCAG AA contrast tests; added no layout or behavioral changes.
- `crates/bogdy-gpu/src/overlay.rs`
  - Default `BOGDY` overlay palette now points at the cyberpunk tokens; updated comments.
- `crates/bogdy-gpu/src/overlay/splash.rs`
  - Start picture byline is `CYBERPUNK-RDNA2`; bar track uses the new theme ground; no change to shader counting, timing, or pipeline stages.
- `crates/bogdy-gpu/src/overlay/scene.rs`
  - Wordmark metadata is `CYBERPUNK-RDNA2`; embedded sprite width is 1020 for the new 1020×80 overlay wordmark.
- `crates/bogdy-gpu/src/overlay/card.rs`, `overlay/perf.rs`
  - Updated tests for the new wordmark; F9 metrics and layout logic untouched.
- `crates/bogdy-gpu/src/branding.rs`
  - Window title: `cyberpunk-rdna2`; product name: `CYBERPUNK-RDNA2`.
- `brand/make_assets.py` + `brand/Orbitron-Bold.ttf`
  - Generates `splash-emblem.png` (1914×1190), `splash-wordmark.png` (height 140), `bogdy-vi-logo-128.rgba` (128×128), `bogdy-vi-wordmark.rgba` (1020×80) and multi-size `bogdy-vi.ico`.
  - Emblem: neon V frame, sunset disc, city skyline with lit windows, palm silhouettes, magenta/cyan glow.
  - Wordmark: Orbitron text with cyan-white-magenta-violet gradient.
  - Orbitron is used under SIL OFL 1.1 (`brand/OFL-Orbitron.txt`).

## Validation

### Automated (GitHub Actions, windows-latest)

- Runs `cargo test -p bogdy-gpu --lib` for the changed modules: all `overlay::` tests (theme, scene, card, perf, splash/art), `descriptor::slothold`, `branding::`, `shader_replace::`, `fsr_inputs::` and `fsr_masks::`.
- The upstream `cargo test -p bogdy-gpu --lib` includes an existing `cardmem` test that assumes the AMD 88% target; on a non-AMD GitHub runner it fails without touching the changed code, so the CI step targets the modules changed here and records the full-suite result separately.
- Builds `victory-amd.exe` with the repository's `scripts/BUILD_AMD.ps1` (amd profile, x86-64-v3). CI sets `CARGO_PROFILE_AMD_LTO=thin` and `CARGO_PROFILE_AMD_CODEGEN_UNITS=16` so the build fits the hosted runner; local release builds keep the upstream fat-LTO profile by running the script without those variables.
- Packages the official 3.1.1 runtime files with the new engine binary and shaders.
- Records SHA-256 for the ZIP and `victory-amd.exe` in `SHA256SUMS.txt`.
- Results are attached to the workflow run and the GitHub release.

**Final CI result for this build:** see the GitHub Actions run and the release page; this report is committed before the build and may be updated after a run.

### Not tested here

- No physical RX 6800 XT / Windows desktop is available in this environment. Actual frame rate, VRAM behaviour, the Lucia transition, and visual inspection of F9/splash were not run on hardware.
- No test on 8 GB cards or RX 7000.
- The supplied logo was recreated as procedural art; the exact bitmap was not a project file at build time.
- Frame Generation and RT preset optimization are intentionally out of scope for this build.
- Glass black spots and tree popping were not reproduced on a physical RX 6800 XT in this environment.

## Files modified in upstream source (cumulative)

- `crates/bogdy-gpu/src/descriptor/slothold.rs`
- `crates/bogdy-gpu/src/branding.rs`
- `crates/bogdy-gpu/src/overlay.rs`
- `crates/bogdy-gpu/src/overlay/theme.rs`
- `crates/bogdy-gpu/src/overlay/splash.rs`
- `crates/bogdy-gpu/src/overlay/scene.rs`
- `crates/bogdy-gpu/src/overlay/card.rs`
- `crates/bogdy-gpu/src/overlay/perf.rs`
- `crates/bogdy-gpu/src/shader_replace.rs`
- `crates/bogdy-gpu/src/fsr_inputs.rs`
- `crates/bogdy-gpu/src/fsr_masks.rs`

Generated at build time: the five `crates/bogdy-gpu/assets/` branding files listed above.
