# cyberpunk-rdna2 Core 2 — Glass & Tree Fixes (3.1.1)

Second installable build for the RX 6800 XT (RDNA 2) profile. It keeps the Core 1 stability and theme changes and adds the glass/tree fixes.

## What is in this release

- Full Windows x64 (x86-64-v3) package based on VIctory Bogdy 3.1.1 Deluxe.
- RDNA 2 stable core: dynamic descriptor slots held in flight on AMD, targeting the DRED-identified page fault behind the character-switch `DXGI_ERROR_DEVICE_REMOVED` hang.
- **Glass/FSR 4 fix:** `BOGDY_FSR_INPUT_FIT` is on by default with FSR 4 (guards FSR 4.1.2 oversized-input corruption) and FSR 4 no longer receives the title's reactive/transparency masks unless explicitly requested. Both were documented in the engine source as paths to corrupt transparent/glass pixels.
- **Tree fix:** on RDNA 2 the 13 LOD depth-reject crossfade shaders are selected by default (`BOGDY_LOD_DEPTH_REJECT`), replacing the dither `discard` that causes visible tree LOD pop. `BOGDY_LOD_DEPTH_REJECT=0` restores the old path.
- Cyberpunk start picture, shader-preparation screen, F9 performance panel, overlay palette, window title, product name, icon and package branding from Core 1.
- Existing saves, settings paths, shader-cache paths and engine filenames preserved.

## Assets

- `cyberpunk-rdna2-v3.1.1-windows-x64-x86-64-v3-core2.zip` — extract and run `RUN-CYBERPUNK-RDNA2.cmd` or `PLAY.cmd`.
- `SHA256SUMS.txt` — SHA-256 of the ZIP and `victory-amd.exe`.
- Package docs: `CYBERPUNK-RDNA2-README.md`, `ROLLBACK.md`, `TEST-REPORT.md`.

## Validation status

Built and unit-tested on a Windows GitHub Actions runner. Not physically tested on an RX 6800 XT; the reported crash, glass and tree fixes are based on source and upstream reports and should be confirmed on hardware. Every new default has an environment switch for A/B testing.

## Scope

This cumulative build covers the RDNA 2 core, branding/theme and the glass/tree fixes. RT presets, FSR/Frame Generation optimization, the cyberpunk launcher and the benchmark/recovery/update center are separate roadmap milestones.
