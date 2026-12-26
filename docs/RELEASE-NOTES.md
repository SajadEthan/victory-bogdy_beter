# cyberpunk-rdna2 Core 10 — RDNA 2 Visual Quality and FSR/FG Review (3.1.1)

Tenth installable build for the RX 6800 XT (RDNA 2) profile. It keeps all Core 1–9 work (crash fix, branding/theme, glass/tree fixes, RX 6800 XT RT presets, FSR 4.1.2 / Frame Generation fixes, launcher, default F10 Bogdy Menu theme, benchmark/recovery/update center, scene labels/automatic three-run benchmark, automatic update install with pre-update rollback, scheduled automatic backups with 5-backup retention) and adds a default-on **RDNA 2 visual quality profile** for faces, water, foliage shadows and distant buildings, plus a second source-level review of the FSR/Frame Generation paths.

## What is in this release

- Full Windows x64 (x86-64-v3) package based on VIctory Bogdy 3.1.1 Deluxe, with `release-info.json` describing the installed release tag/version/commit.
- Full patched engine source archive: `cyberpunk-rdna2-source-v3.1.1-core10.zip` (created from the built upstream commit with the cyberpunk-rdna2 overlay applied).
- **RDNA 2 visual quality profile (Core 10):**
  - New `rdna2_quality` setting row in `[picture]` (and F10): `auto` (default), `on`, `off`. `auto` enables the profile on AMD Radeon RX 6000 (RDNA 2) cards with 12 GiB+ dedicated memory (RX 6800 XT 16 GB); `on` forces it on AMD; `off` leaves the title's own values. `VICTORY_FORCE_RDNA2_QUALITY` overrides it for one run without editing `settings.ini`.
  - Raise-only, default-only profile applied at the title's first settings apply (after the ray-tracing/FPS/night/PS5/highest presets): it never lowers a field and leaves every row written by the player, FPS mode's own rows while FPS mode is on, the upscaler/resolution/frame-generation rows, ray-traced shadow rows, and the known-trouble rows (ultra GI, high reflections/mirrors, `map_msaa`, CPU draw-call/foliage/grass/crowd/traffic distances) untouched.
  - **Shadows:** sun/local shadow quality high, ultra see-through/alpha shadow quality for leaf/fence silhouettes, soft/grass/long/particle/tinted shadows, high sun screen-space shadow quality, height-map shadow quality, alpha transmission high.
  - **Faces:** pedestrian/head texture limit ultra, ped prop texture limit high, subsurface scattering quality high, decal quality high.
  - **Water:** water surface/lighting/simulation/wave/tessellation quality high, water SSR on, water reflection buffer 1024x512.
  - **Buildings and world streaming:** building and distant-model texture distance 1.5x, texture streaming quality high, texture upgrades per frame 10, imposter quality ultra, tree quality high, parallax occlusion quality high.
  - **Engine tests:** new `bogdy-game` settings tests validate the profile fields, raise-only behavior, auto/enable rules and card-name detection; new `bogdy-hle` `settings::rdna2_quality_tests` validates the apply path, written-row preservation, off/non-AMD/non-RDNA2/small-card cases, forced `on`, FPS-mode rows and applied-row labels.
- **FSR/Frame Generation review (Core 10):** all Core 2/4 fixes were reviewed again at source level (FSR 4.1.2 oversized-input fit, FSR 4 mask default, no per-frame Vec dispatch allocations, HUDless default, pause history reset, fresh FG context reset, exact-size motion-vector copies and fitted PrepareV2 descriptions, `unfit_vectors` validation, idle pool/ring trim, explicit FSR 3.1 interpolation provider path log). No new definite defect was found that would justify a risky change; the stable RX 6800 XT configuration is kept unchanged and the new quality profile does not touch upscaler/frame-generation rows.
- **Core 1–9 kept:** crash fix, branding/theme, glass/tree fixes, RX 6800 XT RT presets, FSR 4.1.2 / Frame Generation fixes, cyberpunk-rdna2 desktop launcher (Controls, Benchmark, Recovery, Updates tabs), default F10 Bogdy Menu theme, benchmark/recovery/update center, scene labels and automatic three-run benchmarks, automatic update install with pre-update backup and rollback, scheduled automatic backups with 5-backup retention.
- Existing saves, settings paths, shader-cache paths, `BOGDY_*` technical identifiers and engine filenames preserved; no new PREPARE is needed for the settings profile and no shader cache, save or install path is changed.

## Assets

- `cyberpunk-rdna2-v3.1.1-windows-x64-x86-64-v3-core10.zip` — extract and run `cyberpunk-rdna2-launcher.exe` (or `CYBERPUNK-RDNA2-LAUNCHER.cmd`), `RUN-CYBERPUNK-RDNA2.cmd`, `PLAY.cmd` or one of the `PLAY-RT-*.cmd` preset launchers.
- `cyberpunk-rdna2-source-v3.1.1-core10.zip` — full patched engine 3.1.1 source archive for this build.
- `SHA256SUMS.txt` — SHA-256 of the package ZIP, the source ZIP and `victory-amd.exe`.
- Package docs: `CYBERPUNK-RDNA2-README.md`, `QUALITY-RDNA2.md`, `LAUNCHER.md`, `BENCHMARK-RECOVERY-UPDATES.md`, `FSR-FG-RDNA2.md`, `RT-PRESETS.md`, `ROLLBACK.md`, `TEST-REPORT.md` (also in the project repository `docs/`).

## Validation status

Built and tested on a Windows GitHub Actions runner: the launcher SelfTest runs on Windows PowerShell 5.1 (with the Core 10 version/fallback release labels); the Core 1–4 FSR/FG/shader unit tests run; the new `bogdy-game` settings tests (including the RDNA 2 quality profile tests) and `bogdy-hle` `settings::rdna2_quality_tests` run; the launcher stub compiles with the generated icon; the patched engine builds via `scripts/BUILD_AMD.ps1`; packaging creates the Core 10 package with `release-info.json`, the Core 10 source archive and `SHA256SUMS.txt`.

**Not verified on hardware:** no physical RX 6800 XT/Windows desktop was available in the build environment, so real picture-quality differences (leaf shadow silhouettes, face texture clarity, water reflections, building texture sharpness), real FPS/VRAM impact of the profile, and real scheduled backups/launcher UI on hardware were not observed. The settings choices are source-grounded and unit-tested; hardware A/B is still required, and the profile can be turned off with `rdna2_quality = off` or `VICTORY_FORCE_RDNA2_QUALITY=off`.

## Scope

This cumulative build covers the RDNA 2 core, branding/theme, glass/tree fixes, RDNA 2 RT presets, FSR 4.1.2 / Frame Generation fixes, the cyberpunk-rdna2 launcher with default F10 theme, the benchmark/recovery/update center, scene labels with automatic three-run benchmark summaries, automatic update installation with pre-update backup and rollback, scheduled automatic backups with 5-backup retention, and the RDNA 2 visual quality profile with a source-level FSR/FG review.
