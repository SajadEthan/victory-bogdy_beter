# cyberpunk-rdna2 Core 8 — Automatic Update Install (3.1.1)

Eighth installable build for the RX 6800 XT (RDNA 2) profile. It keeps all Core 1–7 work (crash fix, branding/theme, glass/tree fixes, RX 6800 XT RT presets, FSR 4.1.2 / Frame Generation fixes, launcher, default F10 Bogdy Menu theme, benchmark/recovery/update center, benchmark scene labels and automatic three-run mode) and adds one-click update installation with pre-update backup and automatic rollback.

## What is in this release

- Full Windows x64 (x86-64-v3) package based on VIctory Bogdy 3.1.1 Deluxe, with `release-info.json` describing the installed release tag/version/commit.
- Full patched engine source archive: `cyberpunk-rdna2-source-v3.1.1-core8.zip` (created from the built upstream commit with the cyberpunk-rdna2 overlay applied).
- **Install update (Core 8):**
  - The **Install update** button in the Updates tab becomes enabled after a package ZIP has been downloaded and its SHA-256 verified against the release digest/`SHA256SUMS.txt`.
  - Before any replacement, the ZIP is re-verified against the downloaded SHA-256 and extracted into a unique staging folder under `updates\staging` with path-traversal checks (`..`, absolute/drive paths, NUL rejected), then validated to contain `victory-amd.exe`, `cyberpunk-rdna2-launcher.ps1` and `release-info.json`/`build-info.json`; an optional release tag in `release-info.json` must match the release being installed.
  - A pre-update copy of the current version files is saved under `recovery\pre-update-<time>` and the current healthy version snapshot is refreshed (previous healthy snapshot kept as `recovery\healthy-old-*`).
  - Only version files are replaced: `victory-amd.exe`, `build-info.json`, `release-info.json`, `shader-replace`, `shader-replace-amd`, `scripts`, `cyberpunk-rdna2-launcher.ps1`/`.exe`/`.cmd`, `launcher\` and the F10 theme files under `mods\BogdyMenu\themes\cyberpunk-rdna2*` (legacy `mods\BogdyMunu` handled when the package has no `BogdyMenu`). Saves, settings.ini, shader cache and unrelated mods are not touched.
  - After copying, every replaced item is verified file-by-file by SHA-256 against the staged package and the engine/launcher files are checked; any verification or copy failure automatically restores the replaced items from the pre-update copy (and removes newly added version files) and shows the error.
  - After a successful install the launcher starts a new instance of the updated launcher (`cyberpunk-rdna2-launcher.exe`, or the updated PowerShell script when the exe is absent) and closes the old window, reloading the launcher.
  - Install is refused with a clear status while a game/benchmark process is running or the launcher is busy; staging folders are cleaned up after install or failure.
- **Core 1–7 kept:** crash fix, branding/theme, glass/tree fixes, RX 6800 XT RT presets, FSR 4.1.2 / Frame Generation fixes, cyberpunk-rdna2 desktop launcher (Controls, Benchmark, Recovery, Updates tabs), default F10 Bogdy Menu theme, benchmark/recovery/update center, scene labels and automatic three-run benchmarks.
- Existing saves, settings paths, shader-cache paths, `BOGDY_*` technical identifiers and engine filenames preserved.

## Assets

- `cyberpunk-rdna2-v3.1.1-windows-x64-x86-64-v3-core8.zip` — extract and run `cyberpunk-rdna2-launcher.exe` (or `CYBERPUNK-RDNA2-LAUNCHER.cmd`), `RUN-CYBERPUNK-RDNA2.cmd`, `PLAY.cmd` or one of the `PLAY-RT-*.cmd` preset launchers.
- `cyberpunk-rdna2-source-v3.1.1-core8.zip` — full patched engine 3.1.1 source archive for this build.
- `SHA256SUMS.txt` — SHA-256 of the package ZIP, the source ZIP and `victory-amd.exe`.
- Package docs: `CYBERPUNK-RDNA2-README.md`, `LAUNCHER.md`, `BENCHMARK-RECOVERY-UPDATES.md`, `FSR-FG-RDNA2.md`, `RT-PRESETS.md`, `ROLLBACK.md`, `TEST-REPORT.md` (also in the project repository `docs/`).

## Validation status

Built and tested on a Windows GitHub Actions runner: the launcher SelfTest runs on Windows PowerShell 5.1 and in Core 8 additionally validates SHA-256 and tag rejection before changes, secure ZIP staging extraction (including rejection of `../` traversal entries and invalid packages), full update installation from a synthetic package into a fake install root (only version files replaced; unrelated mod and save file preserved; original directory contents replaced), pre-update backup contents, healthy snapshot refresh and previous healthy snapshot retention, staging cleanup, file-hash comparison, and automatic rollback of a partial replacement failure (old engine/scripts restored, new files removed, unrelated mods file untouched, error reports rollback). The .NET Framework `csc.exe` stub compiles with the generated icon; all Core 1–4 engine unit tests run; the patched engine builds via `scripts/BUILD_AMD.ps1`; packaging creates the Core 8 package with `release-info.json`, the source archive and `SHA256SUMS.txt`.

**Not verified on hardware:** no physical RX 6800 XT/Windows desktop was available in the build environment, so installing a real downloaded Core update from inside the WPF launcher, restarting the updated launcher process, the new Install update button rendering, and rollback on a real locked/large install were not observed on hardware; they are validated by SelfTest, XAML/JSON checks and Windows CI packaging. `BENCHMARK-RECOVERY-UPDATES.md` lists paths, verification steps and limitations.

## Scope

This cumulative build covers the RDNA 2 core, branding/theme, glass/tree fixes, RDNA 2 RT presets, FSR 4.1.2 / Frame Generation fixes, the cyberpunk-rdna2 launcher with default F10 theme, the benchmark/recovery/update center, scene labels with automatic three-run benchmark summaries, and automatic update installation with pre-update backup and rollback.
