# cyberpunk-rdna2 Core 9 — Scheduled Automatic Backup (3.1.1)

Ninth installable build for the RX 6800 XT (RDNA 2) profile. It keeps all Core 1–8 work (crash fix, branding/theme, glass/tree fixes, RX 6800 XT RT presets, FSR 4.1.2 / Frame Generation fixes, launcher, default F10 Bogdy Menu theme, benchmark/recovery/update center, benchmark scene labels and automatic three-run mode, automatic update install with pre-update rollback) and adds scheduled automatic full backups with limited retention.

## What is in this release

- Full Windows x64 (x86-64-v3) package based on VIctory Bogdy 3.1.1 Deluxe, with `release-info.json` describing the installed release tag/version/commit.
- Full patched engine source archive: `cyberpunk-rdna2-source-v3.1.1-core9.zip` (created from the built upstream commit with the cyberpunk-rdna2 overlay applied).
- **Scheduled automatic backup (Core 9):**
  - New **Automatic backup** section in the Recovery tab with an interval selector (1 / 3 / 7 days, default 3 days) saved in the launcher's `config.json` as `autoBackupDays`.
  - On launcher start and on game exit (Run game), the launcher checks the newest automatic backup timestamp; if none exists or more than the selected interval has passed, it creates a full recovery ZIP (saves/settings `data` + shader cache) named `recovery-auto-<timestamp>.zip` in `recovery\backups` with `"auto": true` in its `backup.json` manifest.
  - After creating an automatic backup, only the newest **5 automatic backups** (`recovery-auto-*.zip`) are kept; older automatic backups are removed. Manual backups (`recovery-*.zip`, created by Create recovery backup) are never deleted or counted against the limit.
  - The Recovery tab shows the selected interval, the last automatic backup time (or "Never"), and the number of kept automatic backups / 5, noting that manual backups are never deleted.
- **Core 1–8 kept:** crash fix, branding/theme, glass/tree fixes, RX 6800 XT RT presets, FSR 4.1.2 / Frame Generation fixes, cyberpunk-rdna2 desktop launcher (Controls, Benchmark, Recovery, Updates tabs), default F10 Bogdy Menu theme, benchmark/recovery/update center, scene labels and automatic three-run benchmarks, automatic update install with pre-update backup and rollback.
- Existing saves, settings paths, shader-cache paths, `BOGDY_*` technical identifiers and engine filenames preserved.

## Assets

- `cyberpunk-rdna2-v3.1.1-windows-x64-x86-64-v3-core9.zip` — extract and run `cyberpunk-rdna2-launcher.exe` (or `CYBERPUNK-RDNA2-LAUNCHER.cmd`), `RUN-CYBERPUNK-RDNA2.cmd`, `PLAY.cmd` or one of the `PLAY-RT-*.cmd` preset launchers.
- `cyberpunk-rdna2-source-v3.1.1-core9.zip` — full patched engine 3.1.1 source archive for this build.
- `SHA256SUMS.txt` — SHA-256 of the package ZIP, the source ZIP and `victory-amd.exe`.
- Package docs: `CYBERPUNK-RDNA2-README.md`, `LAUNCHER.md`, `BENCHMARK-RECOVERY-UPDATES.md`, `FSR-FG-RDNA2.md`, `RT-PRESETS.md`, `ROLLBACK.md`, `TEST-REPORT.md` (also in the project repository `docs/`).

## Validation status

Built and tested on a Windows GitHub Actions runner: the launcher SelfTest runs on Windows PowerShell 5.1 and in Core 9 additionally validates interval normalization (1/3/7 else default 3), `config.json` persistence of `autoBackupDays` alongside language/game path, due-time decisions for 1/3/7-day intervals (never-run, too-early, overdue boundaries), automatic backup creation with `recovery-auto-*` filename and `auto` manifest flag versus manual backup filename/flag, automatic backup state count/last time (including empty folder), retention removing only the two oldest of seven automatic backups while keeping the newest five, and preservation of manual backups. The .NET Framework `csc.exe` stub compiles with the generated icon; all Core 1–4 engine unit tests run; the patched engine builds via `scripts/BUILD_AMD.ps1`; packaging creates the Core 9 package with `release-info.json`, the source archive and `SHA256SUMS.txt`.

**Not verified on hardware:** no physical RX 6800 XT/Windows desktop was available in the build environment, so real scheduled backups triggered on WPF launcher startup/game exit (including large shader-cache backup duration), the new Automatic backup controls rendering, and config persistence on a real install were not observed on hardware; they are validated by SelfTest, XAML/JSON checks and Windows CI packaging. `BENCHMARK-RECOVERY-UPDATES.md` lists paths, behavior and limitations.

## Scope

This cumulative build covers the RDNA 2 core, branding/theme, glass/tree fixes, RDNA 2 RT presets, FSR 4.1.2 / Frame Generation fixes, the cyberpunk-rdna2 launcher with default F10 theme, the benchmark/recovery/update center, scene labels with automatic three-run benchmark summaries, automatic update installation with pre-update backup and rollback, and scheduled automatic backups with 5-backup retention.
