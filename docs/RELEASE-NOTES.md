# cyberpunk-rdna2 Core 11 — Launcher Settings, Standalone Launcher and File Downloads (3.1.1)

Eleventh installable build for the RX 6800 XT (RDNA 2) profile. It keeps all Core 1–10 work (crash fix, branding/theme, glass/tree fixes, RX 6800 XT RT presets, FSR 4.1.2 / Frame Generation fixes, launcher, default F10 theme, benchmark/recovery/update center, scene labels/three-run benchmark, automatic update install with rollback, scheduled automatic backups with 5-backup retention, RDNA 2 visual quality profile) and makes the launcher cover every graphics setting and recently added feature, adds in-launcher downloads for every published release file, and publishes a bare launcher-only ZIP.

## What is in this release

- Full Windows x64 (x86-64-v3) package based on VIctory Bogdy 3.1.1 Deluxe, with `release-info.json` describing the installed release tag/version/commit.
- Full patched engine source archive: `cyberpunk-rdna2-source-v3.1.1-core11.zip` (created from the built upstream commit with the cyberpunk-rdna2 overlay applied).
- **Launcher setting coverage (Core 11):**
  - All recently added switches and the RDNA 2 visual quality profile are now rows in the launcher: `rdna2_quality` (`default`/`auto`/`on`/`off`), `fsr_fg_generated`, `fg_own_multi`, `antilag2`, plus every Core 10 profile field (shadows including alpha/leaf shadow quality, face/ped textures and subsurface scattering, water quality/SSR/reflection resolution, building and distant texture distance, texture streaming, imposter/tree/POM quality).
  - Common graphics/video settings are editable too: `texture_preset`, `resolution`, `display_mode`, `hdr`, `vsync`, `frame_rate`, `fps_mode`, `exposure`, `vram_target`, `mip_bias`, `mip_bias_static`, `first_person`.
  - The Upscale and Quality columns are scrollable so every row stays reachable, and every row has localised English/Persian labels and descriptions.
  - Changes still go through the existing settings writer (comments/sections/rows preserved, backup created before writing, `settings.ini` path untouched, `default` leaves the title's value).
- **Release file downloads in the Updates tab (Core 11):** after **Check GitHub Releases**, the launcher lists the release files (package ZIP, source ZIP, standalone launcher ZIP, `SHA256SUMS.txt`) and offers a separate background download button for each one (package, source, launcher, checksums). Each download is verified with SHA-256 against the GitHub asset digest or `SHA256SUMS.txt`, saved into `%LOCALAPPDATA%\VIctoryBogdy\cyberpunk-rdna2-launcher\updates\`, and logged in the launcher log. The package/install state is kept separate from the other downloads.
- **Standalone launcher bootstrap (Core 11):** `Install update` can now install the full package over a bare launcher-only folder (no prior engine/version files): it skips the healthy snapshot when there is nothing to snapshot and still creates the pre-update copy and per-file verification. A user can download only the launcher, then fetch and install the package from inside the launcher.
- **Bare launcher-only release (Core 11):** `cyberpunk-rdna2-launcher-standalone-core11.zip` contains only `cyberpunk-rdna2-launcher.exe`, `cyberpunk-rdna2-launcher.ps1`, `CYBERPUNK-RDNA2-LAUNCHER.cmd`, `launcher\lang`, `launcher\assets`, `launcher\theme` and `release-info.json`. It is uploaded to the main Core 11 release and also to its own GitHub prerelease tag `cyberpunk-rdna2-launcher-standalone` (only that asset), so the launcher alone can be downloaded from GitHub and the full files downloaded through it.
- **Core 1–10 kept:** crash fix, branding/theme, glass/tree fixes, RX 6800 XT RT presets, FSR 4.1.2 / Frame Generation fixes, cyberpunk-rdna2 desktop launcher (Controls, Benchmark, Recovery, Updates tabs), default F10 Bogdy Menu theme, benchmark/recovery/update center, scene labels and three-run benchmarks, automatic update install with pre-update backup and rollback, scheduled automatic backups with 5-backup retention, and the raise-only RDNA 2 visual quality profile.
- Existing saves, settings paths, shader-cache paths, `BOGDY_*` technical identifiers and engine filenames preserved; no new PREPARE is needed for the launcher settings and no shader cache, save or install path is changed.

## Assets

- `cyberpunk-rdna2-v3.1.1-windows-x64-x86-64-v3-core11.zip` — extract and run `cyberpunk-rdna2-launcher.exe` (or `CYBERPUNK-RDNA2-LAUNCHER.cmd`), `RUN-CYBERPUNK-RDNA2.cmd`, `PLAY.cmd` or one of the `PLAY-RT-*.cmd` preset launchers.
- `cyberpunk-rdna2-source-v3.1.1-core11.zip` — full patched engine 3.1.1 source archive for this build.
- `cyberpunk-rdna2-launcher-standalone-core11.zip` — bare launcher only (also published under tag `cyberpunk-rdna2-launcher-standalone`).
- `SHA256SUMS.txt` — SHA-256 of the package ZIP, the source ZIP, the standalone launcher ZIP and `victory-amd.exe`.
- Package docs: `CYBERPUNK-RDNA2-README.md`, `QUALITY-RDNA2.md`, `LAUNCHER.md`, `BENCHMARK-RECOVERY-UPDATES.md`, `FSR-FG-RDNA2.md`, `RT-PRESETS.md`, `ROLLBACK.md`, `TEST-REPORT.md` (also in the project repository `docs/`).

## Validation status

Built and tested on a Windows GitHub Actions runner: the launcher SelfTest runs on Windows PowerShell 5.1 (Core 11 version/fallback labels; every new setting row's label/description and EN/FA key parity; settings write/restore with `rdna2_quality`, `shadow_alpha_shadow_quality` and `water_reflection_ssr`; release-file helper matching package/source/launcher/checksums and fallback; bootstrap install over an empty launcher root); the existing FSR/FG/shader/settings/RDNA 2 quality unit tests run; the launcher stub compiles with the generated icon; the patched engine builds via `scripts/BUILD_AMD.ps1`; packaging creates the Core 11 package, the Core 11 source archive, the standalone launcher ZIP and a `SHA256SUMS.txt` covering all of them; CI publishes both the Core 11 release and the standalone launcher release.

**Not verified on hardware:** no physical RX 6800 XT/Windows desktop was available in the build environment, so real picture quality/FPS/VRAM impact, the new scrollable launcher layout, real downloads from GitHub Releases (asset digest or `SHA256SUMS.txt` path), and installing the package over a standalone launcher were not observed on a real desktop. The logic is covered by the Windows PowerShell 5.1 SelfTest and the Windows CI build.

## Scope

This cumulative build covers the RDNA 2 core, branding/theme, glass/tree fixes, RDNA 2 RT presets, FSR 4.1.2 / Frame Generation fixes, the cyberpunk-rdna2 launcher with default F10 theme, the benchmark/recovery/update center, scene labels with automatic three-run benchmark summaries, automatic update installation with pre-update backup and rollback, scheduled automatic backups with 5-backup retention, the RDNA 2 visual quality profile, full launcher coverage of the graphics/quality settings, in-launcher release file downloads and the standalone launcher release.
