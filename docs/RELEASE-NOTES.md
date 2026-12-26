# cyberpunk-rdna2 Core 3 — RDNA 2 RT Presets (3.1.1)

Third installable build for the RX 6800 XT (RDNA 2) profile. It keeps the Core 1 stability/branding and Core 2 glass/tree fixes and adds three RX 6800 XT ray-tracing presets.

## What is in this release

- Full Windows x64 (x86-64-v3) package based on VIctory Bogdy 3.1.1 Deluxe.
- **RX 6800 XT RT presets (new `ray_tracing` choices):**
  - `series-s` — Xbox Series S: very light RT (BVH low, RT distant/dynamic shadows off, refit every 4 frames, 256 MiB positions pool, 80% memory target, 60 fps cap, temporal histories off).
  - `ps5` — PS5: full balanced RT (BVH high, RT distant/dynamic shadows on, RT sun/local kept low, refit every 2 frames, 512 MiB pool, 88% memory target, 120 fps cap, full title denoiser).
  - `ps5-pro` — PS5 Pro: maximum RT (BVH ultra, RT sun medium and local low, refit every frame, 1024 MiB pool, 90% memory target, uncapped 240 budget, full title denoiser).
  - Each profile also tunes shadow map resolution/sampling (`*_shadow_quality`, `ssro_sample_count`, soft/see-through/height-map shadows) and enables serial BVH builds on RX 6800 XT for build stability. Explicit user rows win; the default `ray_tracing = full` is unchanged.
  - Select in F10 (Ray tracing page), in `settings.ini` (`ray_tracing = series-s|ps5|ps5-pro`), in the generated settings schema used by the launcher, or with the packaged launcher scripts `PLAY-RT-SERIES-S.cmd`, `PLAY-RT-PS5.cmd`, `PLAY-RT-PS5-PRO.cmd` (they set `VICTORY_FORCE_RAY_TRACING` for one launch without touching settings.ini).
  - Full values, precedence rules, estimated FPS/VRAM/quality table, measurement procedure and rollback: `RT-PRESETS.md`.
- RDNA 2 stable core: dynamic descriptor slots held in flight on AMD, targeting the DRED-identified page fault behind the character-switch `DXGI_ERROR_DEVICE_REMOVED` hang.
- Glass/FSR 4 fix: `BOGDY_FSR_INPUT_FIT` on by default with FSR 4; FSR 4 no longer receives the title's reactive/transparency masks by default.
- Tree fix: on RDNA 2 the 13 LOD depth-reject crossfade shaders are selected by default (`BOGDY_LOD_DEPTH_REJECT`).
- Cyberpunk start picture, shader-preparation screen, F9 performance panel, overlay palette, window title, product name, icon and package branding.
- Existing saves, settings paths, shader-cache paths and engine filenames preserved.

## Assets

- `cyberpunk-rdna2-v3.1.1-windows-x64-x86-64-v3-core3.zip` — extract and run `RUN-CYBERPUNK-RDNA2.cmd`, `PLAY.cmd` or one of the `PLAY-RT-*.cmd` preset launchers.
- `SHA256SUMS.txt` — SHA-256 of the ZIP and `victory-amd.exe`.
- Package docs: `CYBERPUNK-RDNA2-README.md`, `RT-PRESETS.md`, `ROLLBACK.md`, `TEST-REPORT.md`.

## Validation status

Built and unit-tested on a Windows GitHub Actions runner (overlay modules, RT preset tables, preset precedence/application and host tuning tests). No physical RX 6800 XT was available in the build environment, so real FPS, VRAM usage and visual output of the RT presets are not measured on hardware yet; the documented numbers are source-based settings differences and estimates. Every preset has per-switch environment overrides for A/B testing.

## Scope

This cumulative build covers the RDNA 2 core, branding/theme, glass/tree fixes and RDNA 2 RT presets. FSR/Frame Generation optimization, the full cyberpunk launcher and the benchmark/recovery/update center are separate roadmap milestones.
