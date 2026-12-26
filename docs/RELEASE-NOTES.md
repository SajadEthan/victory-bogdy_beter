# cyberpunk-rdna2 Core 6 — Benchmark, Recovery & Update Center (3.1.1)

Sixth installable build for the RX 6800 XT (RDNA 2) profile. It keeps all Core 1–5 work (crash fix, branding/theme, glass/tree fixes, RX 6800 XT RT presets, FSR 4.1.2 / Frame Generation fixes, cyberpunk-rdna2 desktop launcher and default F10 Bogdy Menu theme) and adds the benchmark, recovery and update center.

## What is in this release

- Full Windows x64 (x86-64-v3) package based on VIctory Bogdy 3.1.1 Deluxe, with `release-info.json` describing the installed release tag/version/commit.
- Full patched engine source archive: `cyberpunk-rdna2-source-v3.1.1-core6.zip` (created from the built upstream commit with the cyberpunk-rdna2 overlay applied).
- **Launcher tabs** (same neon cyberpunk-rdna2 window, EN/FA RTL aware):
  - **Controls** — all Core 5 controls, presets, settings backup/restore, safe shader cache prepare and Run game.
  - **Benchmark center** — short 30/60/90 s benchmark driven by the engine's own `BOGDY_FRAME_CSV` per-frame log (set for the game process only via `BOGDY_FRAME_CSV`, recording starts at the first `in_world=1` frame). Shows Average FPS, 1% low, minimum FPS, P99 frame time, frames/world time, FG share and best-effort VRAM/temperature/power peaks with their sensor sources (`N/A` when a sensor is unavailable). Automatically recommends an RX 6800 XT preset (Xbox Series S if average FPS < 55 or 1% low < 40 or temperature ≥ 84 °C or VRAM ≥ 90%; PS5 Pro if average FPS ≥ 85, 1% low ≥ 60, temperature < 80 °C and VRAM < 85%; PS5 otherwise) with an Apply recommended preset button. Every completed result is saved to `benchmarks\results.json` (last 40) and results A/B can be compared (FPS, 1% low, VRAM, temperature, power deltas).
  - **Recovery center** — automatic DXGI/DRED crash detection from the latest game `*-runtime.log`/`*.exit.json` files (`DXGI_ERROR_DEVICE_REMOVED/HUNG`, `0x887A0005/0006`, DRED/PageFault/page fault/device removed markers and non-zero exit codes except `0xC000013A`) after Run game/Benchmark and on startup/manual scan, writing automatic `.txt` + `.json` reports under `recovery\reports`; full backup ZIP (`recovery-<time>.zip` in `recovery\backups` with `data/` saves+settings, `cache/` shader cache and `backup.json`) and restore that keeps current folders as `.before-restore-<time>`; healthy version snapshot (auto-saved on first run, manual refresh with old snapshot kept under `recovery\healthy-old-*`) and one-click rollback restoring only version files (engine exe, build/release info, shader sets, scripts, launcher, F10 theme) while keeping a `recovery\pre-rollback-*` copy and leaving saves/settings/cache and unrelated mods untouched.
  - **Update center** — connected to the public GitHub repository `SajadEthan/victory-bogdy_beter` Releases API. Compares the installed release tag (`release-info.json`) with the highest `core-N` release, shows release/asset details (tag, name, date, ZIP name/size, SHA-256, page), opens the release page, and downloads the package ZIP in the background to `updates\` with progress, verifying its SHA-256 against the release asset digest or `SHA256SUMS.txt`. Installation stays manual (extract the downloaded ZIP or use the healthy rollback).
- `BENCHMARK-RECOVERY-UPDATES.md` added to the package docs (Persian guide for all new features, sensor sources, thresholds, paths and limitations).
- Existing saves, settings paths, shader-cache paths, `BOGDY_*` technical identifiers and engine filenames preserved; the launcher only writes its own state folder, the game `settings.ini` (with backup) and the F10 theme default, as before.

## Assets

- `cyberpunk-rdna2-v3.1.1-windows-x64-x86-64-v3-core6.zip` — extract and run `cyberpunk-rdna2-launcher.exe` (or `CYBERPUNK-RDNA2-LAUNCHER.cmd`), `RUN-CYBERPUNK-RDNA2.cmd`, `PLAY.cmd` or one of the `PLAY-RT-*.cmd` preset launchers.
- `cyberpunk-rdna2-source-v3.1.1-core6.zip` — full patched engine 3.1.1 source archive for this build.
- `SHA256SUMS.txt` — SHA-256 of the package ZIP, the source ZIP and `victory-amd.exe`.
- Package docs: `CYBERPUNK-RDNA2-README.md`, `LAUNCHER.md`, `BENCHMARK-RECOVERY-UPDATES.md`, `FSR-FG-RDNA2.md`, `RT-PRESETS.md`, `ROLLBACK.md`, `TEST-REPORT.md` (also in the project repository `docs/`).

## Validation status

Built and tested on a Windows GitHub Actions runner: the launcher SelfTest runs on Windows PowerShell 5.1 (localization parity and new UI keys, theme/asset presence, INI update/backup/restore with comments preserved, preset/choice validation, default-theme application, synthetic frame-CSV benchmark statistics including 1% low/FG share/world filtering/duration window, preset recommendation thresholds, benchmark result save/load, release tag comparison and release-info reading, crash marker detection and txt/json report creation, full backup ZIP creation/restore preserving settings and cache, healthy snapshot save and rollback preserving unrelated files); the .NET Framework `csc.exe` stub compiles with the generated icon; all Core 1–4 engine unit tests run; the patched engine builds via `scripts/BUILD_AMD.ps1`; packaging creates the Core 6 package with `release-info.json`, the source archive and `SHA256SUMS.txt`.

**Not verified on hardware:** no physical RX 6800 XT/Windows desktop was available in the build environment, so actual FPS/VRAM/temperature/power readings with `BOGDY_FRAME_CSV`, sensor availability (LibreHardwareMonitor/ACPI/Power Meter), the new WPF tabs/animations rendering, and a real in-launcher GitHub release download were not observed on hardware; they are validated by SelfTest, XAML structure and Windows CI packaging. `BENCHMARK-RECOVERY-UPDATES.md` lists the exact sensor sources, thresholds and limitations.

## Scope

This cumulative build covers the RDNA 2 core, branding/theme, glass/tree fixes, RDNA 2 RT presets, FSR 4.1.2 / Frame Generation fixes, the cyberpunk-rdna2 launcher with default F10 theme, and the benchmark/recovery/update center.
