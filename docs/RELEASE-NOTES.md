# cyberpunk-rdna2 Core 7 — Benchmark Scenes & Multi-Run (3.1.1)

Seventh installable build for the RX 6800 XT (RDNA 2) profile. It keeps all Core 1–6 work (crash fix, branding/theme, glass/tree fixes, RX 6800 XT RT presets, FSR 4.1.2 / Frame Generation fixes, launcher, default F10 Bogdy Menu theme, benchmark/recovery/update center) and adds scene labels and automatic 3-run benchmarks.

## What is in this release

- Full Windows x64 (x86-64-v3) package based on VIctory Bogdy 3.1.1 Deluxe, with `release-info.json` describing the installed release tag/version/commit.
- Full patched engine source archive: `cyberpunk-rdna2-source-v3.1.1-core7.zip` (created from the built upstream commit with the cyberpunk-rdna2 overlay applied).
- **Benchmark scene label and multi-run (Core 7):**
  - **Scene / route label selector** in the Benchmark tab with three tags: City street, Driving and Interior. Every saved result stores its scene; older Core 6 results without a scene are treated as Unlabeled.
  - **Run mode selector**: single run or **3 runs (auto)** with the same duration, scene and settings. For automatic runs the launcher closes the game after each recorded run, waits for the process to exit, then starts the next `scripts\PLAY_AMD.ps1` run with a new `BOGDY_FRAME_CSV` file. If a run fails (no world frames/too short/start failure), the batch stops and reports the reason; completed runs remain saved.
  - **Multi-run summary** displayed under Metrics and saved in the `batches` list of `benchmarks\results.json` (last 20): runs count, scene, average FPS, average 1% low, worst 1% low, peak VRAM, peak temperature, average-FPS spread and a consistency score `100 × (1 − spread ÷ mean avg FPS)` clamped to 0–100%. The summary persists across restarts and language switches.
  - **Scene-aware A/B comparison**: initial and stepped comparison suggestions prefer results with the same scene label as Result A (Result B only steps through same-label results when available); if the selected results have different scene labels, the comparison shows a warning with both labels. A/B selectors still fall back to other results when no same-label partner exists.
  - Individual results preserve all Core 6 metrics, recommendation, sensor sources and settings snapshot; all benchmark data stays in `%LOCALAPPDATA%\VIctoryBogdy\cyberpunk-rdna2-launcher\benchmarks\` and never touches saves, settings or cache.
- **Core 1–6 kept:** crash fix, branding/theme, glass/tree fixes, RX 6800 XT RT presets, FSR 4.1.2 / Frame Generation fixes, cyberpunk-rdna2 desktop launcher (Controls, Benchmark, Recovery, Updates tabs), default F10 Bogdy Menu theme and the Core 6 benchmark/recovery/update center.
- Existing saves, settings paths, shader-cache paths, `BOGDY_*` technical identifiers and engine filenames preserved.

## Assets

- `cyberpunk-rdna2-v3.1.1-windows-x64-x86-64-v3-core7.zip` — extract and run `cyberpunk-rdna2-launcher.exe` (or `CYBERPUNK-RDNA2-LAUNCHER.cmd`), `RUN-CYBERPUNK-RDNA2.cmd`, `PLAY.cmd` or one of the `PLAY-RT-*.cmd` preset launchers.
- `cyberpunk-rdna2-source-v3.1.1-core7.zip` — full patched engine 3.1.1 source archive for this build.
- `SHA256SUMS.txt` — SHA-256 of the package ZIP, the source ZIP and `victory-amd.exe`.
- Package docs: `CYBERPUNK-RDNA2-README.md`, `LAUNCHER.md`, `BENCHMARK-RECOVERY-UPDATES.md`, `FSR-FG-RDNA2.md`, `RT-PRESETS.md`, `ROLLBACK.md`, `TEST-REPORT.md` (also in the project repository `docs/`).

## Validation status

Built and tested on a Windows GitHub Actions runner: the launcher SelfTest runs on Windows PowerShell 5.1 and now also validates scene keys/display/legacy handling, same-scene neighbor selection (forward/backward/exclusions), initial A/B selection preferring same-label results, scene-mismatch comparison warning, multi-run summary math (average FPS, average 1% low, worst 1% low, peak VRAM/temperature, average-FPS spread, consistency score), batch save/load and preservation of batches when a result is saved, alongside all previous benchmark/recovery/rollback tests. The .NET Framework `csc.exe` stub compiles with the generated icon; all Core 1–4 engine unit tests run; the patched engine builds via `scripts/BUILD_AMD.ps1`; packaging creates the Core 7 package with `release-info.json`, the source archive and `SHA256SUMS.txt`.

**Not verified on hardware:** no physical RX 6800 XT/Windows desktop was available in the build environment, so a real 3-run benchmark (automatic game close/relaunch between runs, in-world recording, sensor values), the new selector/summary rendering in WPF and a live in-launcher update download were not observed on hardware; they are validated by SelfTest, XAML/JSON checks and Windows CI packaging. `BENCHMARK-RECOVERY-UPDATES.md` lists methods, thresholds and limitations.

## Scope

This cumulative build covers the RDNA 2 core, branding/theme, glass/tree fixes, RDNA 2 RT presets, FSR 4.1.2 / Frame Generation fixes, the cyberpunk-rdna2 launcher with default F10 theme, the benchmark/recovery/update center, and scene labels with automatic 3-run benchmark summaries.
