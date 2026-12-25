# cyberpunk-rdna2 Core — RDNA 2 Stability Build (3.1.1)

First installable core build for the RX 6800 XT (RDNA 2) profile.

## What is in this release

- Full Windows x64 (x86-64-v3) package based on VIctory Bogdy 3.1.1 Deluxe.
- RDNA 2 stable core fix: dynamic descriptor slots are held in flight on AMD, targeting the DRED-identified page fault behind the character-switch `DXGI_ERROR_DEVICE_REMOVED` hang.
- Cyberpunk start picture and shader-preparation screen with the cyberpunk-rdna2 emblem and wordmark instead of the Victory/Bogdy logo.
- F9 performance panel and shared overlay palette switched to the cyberpunk neon theme; metrics and shader counting behaviour preserved.
- Window title, product name, icon and package branding changed to cyberpunk-rdna2.
- Existing saves, settings paths, shader-cache paths and engine filenames preserved.

## Assets

- `cyberpunk-rdna2-v3.1.1-windows-x64-x86-64-v3-core.zip` — extract and run `RUN-CYBERPUNK-RDNA2.cmd` or `PLAY.cmd`.
- `SHA256SUMS.txt` — SHA-256 of the ZIP and `victory-amd.exe`.
- Package docs: `CYBERPUNK-RDNA2-README.md`, `ROLLBACK.md`, `TEST-REPORT.md`.

## Validation status

Built and unit-tested on a Windows GitHub Actions runner. Not physically tested on an RX 6800 XT; the reported crash fix is based on source and DRED analysis and should be confirmed on hardware, optionally with `BOGDY_SLOT_HOLD_INFLIGHT=0` for an A/B comparison.

## Scope

This is the core milestone only. RT presets, glass/tree fixes, FSR/Frame Generation optimization, the cyberpunk launcher and the benchmark/recovery/update center are separate roadmap milestones.
