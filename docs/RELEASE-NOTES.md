# cyberpunk-rdna2 Core 4 — RDNA 2 FSR 4.1.2 / Frame Generation Fixes (3.1.1)

Fourth installable build for the RX 6800 XT (RDNA 2) profile. It keeps the Core 1 stability/branding, Core 2 glass/tree fixes and Core 3 RX 6800 XT ray-tracing presets, and adds FSR 4.1.2 and FSR Frame Generation fixes and optimizations for RDNA 2.

## What is in this release

- Full Windows x64 (x86-64-v3) package based on VIctory Bogdy 3.1.1 Deluxe.
- **HUDless capture on by default on AMD/RDNA 2:** `BOGDY_FSR_HUDLESS` is on when unset (explicit `off`/`0` keeps the old behaviour), so the interface is not ghosted in FSR-generated frames on the layer's own pacer used by RX 6800 XT.
- **Temporal history fixes:**
  - `BOGDY_UPSCALER_PAUSE_RESET` is on by default on AMD: a pause of more than one second (menu, loading, map) resets FSR history instead of smearing old frames.
  - Frame-generation context creation now forces `reset=true` on the first frame of a newly created context (when resolution/flags change), and reset propagation through dispatched/submitted frames is preserved.
- **Frame-generation input sizing / FSR corruption fix:**
  - `dlssfg::dispatched` now copies only the used motion-vector region (`render` size, or `upscale` with display-resolution MVs) instead of the full title texture; the runtime description is fitted to the size it reads (extending the FSR 4.1.2 FidelityFX-SDK #218 oversized-input guard to FG).
  - `fsrfg` validates vectors (`unfit_vectors`) and passes fitted `PrepareV2` depth/motion-vector descriptions; depth copies keep the D3D12 whole-subresource size and are described at `renderSize`.
- **VRAM / performance:**
  - `BOGDY_FG_POOL_TRIM` is on by default on AMD: idle FG input copies (max 4 kept while FG runs, 0 after FG is off) and idle HUDless ring textures (starts at 2, grows to 6, released after 10 s idle) are freed.
  - Per-frame `Vec` allocations removed from the FSR dispatch path and the render-size input check (stack arrays).
  - Estimated (source-based, not hardware-measured) VRAM saving is ~100–500+ MiB depending on resolution/mode; estimated FPS gain is 3–8% in ordinary scenes and 10–30% in VRAM-bound scenes, with no render-scale/quality setting changed. Details, formulas and measurement procedure: `FSR-FG-RDNA2.md`.
- **Stable FSR FG path on RX 6800 XT:** native FSR 4 Frame Generation is RX 9000 only; on RX 6800 XT the AMD runtime offers FSR 3.1 frame interpolation. The layer logs `provider` and `path` (`FSR 3.1 frame interpolation fallback ...`) at context creation and keeps the tested layer pacer (`BOGDY_FSR_FG_PROXY=0` on RX 6000). FSR 3.1 FG quality limitations (fast camera/transparency/particles) and estimated latency (~one display interval to a few ms GPU cost) are documented in `FSR-FG-RDNA2.md`.
- **Core 2/3 kept:** `BOGDY_FSR_INPUT_FIT` on by default with FSR 4, `BOGDY_AMD_FSR_MASKS=off` default with FSR 4, RDNA 2 LOD depth-reject tree shaders, descriptor-slot in-flight hold, three RX 6800 XT RT presets (`series-s`, `ps5`, `ps5-pro`) with `PLAY-RT-*.cmd` launchers.
- Cyberpunk start picture, shader-preparation screen, F9 performance panel, overlay palette, window title, product name, icon and package branding.
- Existing saves, settings paths, shader-cache paths and engine filenames preserved.

## Assets

- `cyberpunk-rdna2-v3.1.1-windows-x64-x86-64-v3-core4.zip` — extract and run `RUN-CYBERPUNK-RDNA2.cmd`, `PLAY.cmd` or one of the `PLAY-RT-*.cmd` preset launchers.
- `SHA256SUMS.txt` — SHA-256 of the ZIP and `victory-amd.exe`.
- Package docs: `CYBERPUNK-RDNA2-README.md`, `FSR-FG-RDNA2.md`, `RT-PRESETS.md`, `ROLLBACK.md`, `TEST-REPORT.md`.

## Validation status

Built and unit-tested on a Windows GitHub Actions runner: new pure-logic tests for RDNA 2 defaults/copy sizing/provider path, HUDless default/trim, FSR pause-reset history tests, FG vector-size validation, input-fit/mask tests and the RT preset tables; the patched engine compiles via `scripts/BUILD_AMD.ps1` and packages the Core 4 ZIP. No physical RX 6800 XT was available in the build environment, so real FPS, VRAM usage, FG latency and visual ghosting/HUDless output are not measured on hardware yet; documented performance/VRAM numbers are source-based calculations and estimates. Every change has an environment switch for A/B testing and rollback.

## Scope

This cumulative build covers the RDNA 2 core, branding/theme, glass/tree fixes, RDNA 2 RT presets and the FSR 4.1.2 / Frame Generation fixes and optimizations. The full cyberpunk launcher and the benchmark/recovery/update center are separate roadmap milestones.
