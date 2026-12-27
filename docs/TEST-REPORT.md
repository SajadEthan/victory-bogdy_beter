# Test Report — cyberpunk-rdna2 Core 12 (3.1.1)

## Scope

This cumulative build covers:

- building the RDNA 2 stable core from the official 3.1.1 source;
- fixing the reported character-switch GPU device-removed hang through the descriptor-slot lifetime path;
- replacing the Victory/Bogdy start-picture branding with cyberpunk-rdna2;
- applying the cyberpunk palette to the F9 performance panel and shared overlay palette;
- Core 2: fixing the FSR 4.1.2 oversized-input/mask paths linked to black/corrupt transparent glass, and making the RDNA 2 LOD depth-reject tree shaders the default to remove tree LOD pop;
- Core 3: three RX 6800 XT ray-tracing presets (`series-s`, `ps5`, `ps5-pro`) tuning BVH quality, refit rate, shadow resolution/sampling, title denoiser, VRAM use and frame budget, selectable in settings/F10, the generated launcher schema and packaged `PLAY-RT-*.cmd` launcher scripts;
- Core 4: FSR 4.1.2 and Frame Generation fixes/optimizations for RDNA 2 (HUDless default, temporal pause reset, FG context reset, exact-size motion-vector copies and fitted input descriptions, pool/ring trim default, no per-frame Vec allocations, explicit FSR 3.1 FG fallback path logging);
- Core 5: cyberpunk-rdna2 Windows desktop launcher (WPF PowerShell UI, bilingual FA/EN, animated neon city, presets/FSR-XeSS-FG/RT-quality controls, game folder detection, settings backup/restore, safe shader cache prepare, run game, compiled WinExe stub with icon/metadata) and a complete default `cyberpunk-rdna2` Bogdy Menu F10 theme with generated logo/banner/selection artwork;
- Core 6: launcher **benchmark center** (`BOGDY_FRAME_CSV` short 30/60/90 s benchmark, Average FPS/1% low/0.1% low/min/P99, best-effort VRAM/temperature/power peaks with sources, automatic RX 6800 XT preset recommendation and apply, saved results and A/B comparison), **recovery center** (DXGI/DRED crash detection and automatic txt/json reports, full backup/restore ZIP of saves+settings+shader cache, healthy version snapshot and one-click rollback), **update center** connected to the public GitHub repository Releases (check, details, background download with SHA-256 verification), `release-info.json` in the package, full patched engine source archive published with the release, checksums for package/source/exe;
- Core 7: benchmark scene/route labels (City street, Driving, Interior) stored with every result, automatic 3-run benchmark mode with same duration/settings (closes the game and relaunches `PLAY_AMD.ps1` between runs), persisted multi-run summary (average FPS, average 1% low, worst 1% low, peak VRAM/temperature, average-FPS spread and 0–100 consistency score) in the `batches` list of `benchmarks\results.json`, scene-aware A/B comparison suggestions and mismatch warning, schema-2 results file preserving batches on result saves;
- Core 8: Updates tab **Install update** button after download and SHA-256 verification; re-verifies the downloaded ZIP SHA-256, extracts into a unique secure staging folder (rejects `..`/absolute/empty entries, handles single top-level folder), validates required version files and release tag; saves pre-update copy under `recovery\pre-update-*`, refreshes current healthy snapshot before replacing; replaces only version items (engine, build/release info, shader sets, scripts, launcher files/folder, F10 theme) and verifies each by SHA-256 against the staging package; automatically restores pre-update files/removes new items on copy/verification failure; reloads the launcher by starting the updated instance and closing the old window; leaves saves, settings.ini, shader cache and unrelated mods untouched;
- Core 9: Recovery tab **Automatic backup** interval selector (1/3/7 days, default 3) persisted as `autoBackupDays` in the launcher `config.json`; on launcher start and game exit Run game creates a full backup ZIP (`recovery-auto-<timestamp>.zip` with `"auto": true` manifest flag) when no automatic backup exists or more than the selected interval passed; keeps only the newest 5 automatic backups (`recovery-auto-*.zip`) and never deletes or counts manual backups (`recovery-*.zip`); displays selected interval, last automatic backup time and kept automatic count / 5 in the Recovery tab;
- Core 10: RDNA 2 visual quality profile row `rdna2_quality` (`auto`/`on`/`off`; default `auto`, on for AMD RX 6000 with 12 GiB+ dedicated memory) applied raise-only at the title's first settings apply after the existing presets, targeting leaf-capable shadows (alpha see-through shadow quality ultra, high directional/local/soft/grass/screen-space/height-map shadows), face textures (ped texture ultra, subsurface scattering high), water (surface/lighting/simulation/wave/tessellation high, SSR on, 1024x512 reflection buffer), buildings/streaming (building and distant texture distance 1.5x, texture streaming high, 10 upgrades per frame, imposter ultra, tree/POM high), leaving written rows, FPS mode rows, upscaler/resolution/frame-generation rows, RT shadow rows and known-trouble/heavy CPU rows untouched; source-level review of FSR/Frame Generation Core 2/4 fixes with no new risky change;
- Core 11: launcher setting coverage of `rdna2_quality`, every Core 10 RDNA 2 profile field and major graphics/video rows (`fsr_fg_generated`, `fg_own_multi`, `antilag2`, `texture_preset`, `resolution`, `display_mode`, `hdr`, `vsync`, `frame_rate`, `fps_mode`, `exposure`, `vram_target`, `mip_bias`, `mip_bias_static`, `first_person`) with scrollable Upscale/Quality columns and full EN/FA labels; Updates tab release-file list and separate SHA-256-verified downloads for package ZIP, source ZIP, standalone launcher ZIP and `SHA256SUMS.txt` (package/install state kept separate); bootstrap `Install-UpdateFromZip` over an empty launcher root; standalone launcher-only ZIP packaged and published under its own `cyberpunk-rdna2-launcher-standalone` release tag as well as the main Core 11 release;
- Core 12: stronger RDNA 2 visual quality profile (ultra raster shadows including directional/local/soft/grass/screen-space/height/alpha-transmission, high/ultra lighting, subsurface scattering, decals, POM, particles, tessellation, fur, deep surfaces and hair, ultra character/prop/weapon/vehicle texture limits, vehicle HD count/LOD bias, closer global/building/distant/HD/object texture distances, texture streaming ultra, 20 texture upgrades per frame, imposter/tree ultra, `motion_blur = off` and `vrs_enabled = off` for FG driving ghosting, async compute/transfer queues on, and an 85% card memory target when the row is unwritten); RX 6800 XT RT presets updated for visible RT shadows with lower memory (ps5 positions pool 512→384 MiB and vram target 88→80%, ps5-pro 1024→512 MiB and 90→85%, series-s target 80→75%, RT sun/local shadows on for ps5/ps5-pro, raster shadows ultra on ps5/ps5-pro); RT build-stage barrier default-on when an RX 6800 XT RT preset is active; launcher version/fallback label Core 12, assembly version 12.0.0.0, brand hint CORE 12, and launcher rows/EN+FA labels for the new profile fields;
- packaging an installable Windows x64 (x86-64-v3) build with install/rollback guides and test report.

## Core 12: ultra shadows, visible RT, lower memory and FG ghosting

### What was added

- `patches/crates/bogdy-game/src/settings.rs`:
  - `RDNA2_QUALITY_SETS` expanded for Core 12: ultra raster shadows (`directional_shadow_quality`, `local_shadow_quality`, `shadow_soft_shadows`, `shadow_grass_shadows`, `directional_screen_space_shadow_quality`, `world_height_shadow_quality`, `alpha_transmission` = 3), `lighting_quality = ultra`, `subsurface_scatter_quality = ultra`, `global_illumination_quality = high`, `reflection_quality = high`, `particle_quality = high`, `decal_quality = ultra`, `tessellation = high`, `fur_display_quality = high`, `deepsurface_quality = high`, `pom_quality = ultra`, `hair_simulation_quality = high`, `weapon_max_texture_quality`/`vehicle_max_texture_quality`/`vehicle_hd_count`/`vehicle_lod_bias`, `tex_lod_scale_global`/`hd`/`objects`, `texture_streaming_quality = ultra`, `max_tex_upgrades_per_frame = 20`, `imposter_quality`/`tree_quality = ultra`, `motion_blur = AtMost(0)`, `vrs_enabled = AtMost(0)`, `async_compute_enabled = 1`, `transfer_queues_enabled = 1`; `RDNA2_VRAM_TARGET_PCT = 85`.
  - RX 6800 XT RT presets tuned: series-s RT sun/distant/moving shadows on, vram 75%; ps5 RT directional/local shadows medium, raster shadows ultra, positions 384 MiB, vram 80%; ps5-pro RT directional/local shadows high, raster shadows ultra, positions 512 MiB, vram 85%. Tests `rdna2_rt_profiles_deliver_visible_ray_tracing_with_lower_memory`, `rdna2_quality_profile_is_default_auto_and_raises_only_real_fields` and `rdna2_rt_profiles_are_selectable_and_tune_real_rows` updated for AtMost/AtLeast lowering and the new values.
- `patches/crates/bogdy-hle/src/settings.rs`:
  - `apply_rdna2_quality` takes the active RT preset and skips rows owned by it (`rt_profile_owns`), so the RT preset's shadow/RT/vram tuning wins while lighting/faces/streaming/FG rows still apply; after applying, when the profile is enabled and `vram_target` is unwritten, asks `bogdy_gpu::cardmem::ask_vram_target(Some(85))`. Tests updated for the new expectations and the RT-owned skip.
- `patches/crates/bogdy-gpu/src/rt.rs`:
  - `build_stage_barrier` is on by default when an RX 6800 XT RT profile is active (`rdna2_profile_tuning().is_some()`), with explicit `BOGDY_RT_BUILD_STAGE_BARRIER` values still winning; pure `build_stage_barrier_value` helper and unit test `build_stage_barrier_follows_the_rdna2_profile_unless_set`.
- `launcher/cyberpunk-rdna2-launcher.ps1` / `.cs` / `launcher/lang/{en,fa}.json`: version/fallback label Core 12, assembly version 12.0.0.0, brand hint CORE 12, SelfTest fallback check updated, new launcher rows and EN/FA labels/descriptions for the new Core 12 profile fields (`lighting_quality`, `global_illumination_quality`, `reflection_quality`, `particle_quality`, `tessellation`, `fur_display_quality`, `deepsurface_quality`, `hair_simulation_quality`, `weapon_max_texture_quality`, `vehicle_max_texture_quality`, `vehicle_hd_count`, `vehicle_lod_bias`, `tex_lod_scale_global`, `tex_lod_scale_hd`, `tex_lod_scale_objects`, `vrs_enabled`, `async_compute_enabled`, `transfer_queues_enabled`).
- `tools/package-core.ps1`: Core 12 tag/zip/source/launcher names.
- `.github/workflows/build-core.yml` and `.github/workflows/launcher-check.yml`: Core 12 release/launcher titles and file names.
- `docs/RELEASE-NOTES.md`, `CYBERPUNK-RDNA2-README.md`, `QUALITY-RDNA2.md`, `RT-PRESETS.md`, `FSR-FG-RDNA2.md`, `ROLLBACK.md`, `LAUNCHER.md`, `BENCHMARK-RECOVERY-UPDATES.md`, `TEST-REPORT.md` updated for Core 12.

### Validation

- Windows CI runs the same `cargo test` suites as Core 11 (`bogdy-gpu` including `rt::lite_tests`, `bogdy-game` including `settings::`, `bogdy-hle` including `settings::rdna2_quality_tests` and `settings::rdna2_rt_profile_tests`), builds `victory-amd.exe` and packages Core 12 with `release-info.json`, the Core 12 source archive, the standalone launcher ZIP and `SHA256SUMS.txt`.
- Launcher SelfTest on Windows PowerShell 5.1 validates all previous checks plus the high number of new setting rows, their EN/FA labels and descriptions, and the Core 12 version/fallback labels; `csc.exe` compiles the launcher stub (version 12.0.0.0); the launcher smoke test still requires `window-ready`, background tasks and maintenance to complete without errors.

### Limit

No physical RX 6800 XT/Windows desktop was available in the build environment, so the real visual/FPS/VRAM effect of the Core 12 profile (ultra shadows, lighting/face/character texture detail, visible RT shadows, lower RT memory target, motion blur/VRS off against driving ghosting) was not observed on hardware; it is grounded in the engine's real settings rows and covered by unit tests and the Windows CI build. FSR 3.1 frame-interpolation ghosting inside AMD's runtime (upstream issue #250 in fast driving) is reduced by the settings-side levers (motion blur off, VRS off, HUDless, pause reset, exact-size motion-vector copies) but cannot be completely removed from this overlay. The profile can be disabled with `rdna2_quality = off` or `VICTORY_FORCE_RDNA2_QUALITY=off`.

### Core 12 addendum: launcher rewritten as a compiled C# WPF application

- `launcher/src/{Program,Core,Bench,Recovery,Updates,MainWindow,UiTabs,SelfTest}.cs` and `launcher/cyberpunk-rdna2-launcher.xaml`: the whole Windows launcher is now a C# WPF app (.NET Framework 4.x, compiled to `cyberpunk-rdna2-launcher.exe` with `csc.exe` by `tools/build-launcher.ps1`), replacing the PowerShell launcher script and the PowerShell-spawning stub. No Windows PowerShell is started for the launcher UI; PowerShell is only used for the engine's own `scripts\PLAY_AMD.ps1` / `PREPARE_AMD.ps1`.
- Ported: Controls/Advanced/Benchmark/Recovery/Updates tabs, 140+ setting rows and presets, settings INI update/backup/restore with comment preservation, game folder detection, F10 theme default init, animated neon background, FA/EN languages and RTL, shader prepare/run through `pwsh` with `Shaders:` status parsing and auto-minimize, benchmark CSV stats/scene labels/3-run auto batch with sustained close/relaunch, crash/DRED scan and reports, recovery backup ZIP/restore, healthy snapshot/rollback, automatic backup intervals (1/3/7 days, keep 5), GitHub Releases check, per-file SHA-256 verified downloads, install update with staging/pre-update backup/rollback/bootstrap, background `--maintenance` process and `--selftest`.
- Packaging/tests: `tools/package-core.ps1`, `tools/repack-core.ps1`, `launcher-check.yml` (builds the exe, runs `--selftest`, smoke-tests the window and packages the standalone launcher ZIP) and `build-core.yml` (builds and runs `--selftest`) updated; the old `launcher/cyberpunk-rdna2-launcher.ps1` and `launcher/cyberpunk-rdna2-launcher.cs` stub are removed.
- Validation: the compiled self-test covers language parity, theme/assets, start scripts, game folder detection, settings INI/backup/restore/restore-failure, setting definitions/presets, theme default init, XAML parse and required controls/styles, benchmark CSV stats/preset recommendation/batch summary/persistence, crash markers/report, backup ZIP/restore, healthy snapshot/rollback, update staging/install/SHA/tag/unsafe-path/bootstrap/rollback, release file selection, auto backup normalization/retention and release tags. Not verified on a real Windows desktop here: visual layout of the C#-built rows/background and live game launch/benchmark against the game.

### Core 12 addendum: live colour grade (F10 row `color_grade`, `BOGDY_COLOR_GRADE`)

- `tools/patch-upstream.py`: patches the engine's present shader (`crates/bogdy-gpu/src/planes.rs`): the root-constant block grows from 3 to 7 dwords (`paper_white_nits`, `flags`, `exposure_mul`, `grade_sat`, `grade_con`, `grade_temp`, `grade_vib`; `Num32BitValues: 7`), a new HLSL `colour_grade(float3 lin)` applies white balance (`1 +/- 0.5*temperature` on R/B), vibrance/saturation around luma (0.2126/0.7152/0.0722) and contrast around mid grey (`pow(lin/0.18, contrast)*0.18`), and the texel path runs it in linear light when `flags & 4` is set (HDR after `pq_to_linear(...) * exposure_mul` and before `linear_to_pq`; SDR inside the linear block before the shoulder and encode). Overlays (`blend`) pass `ColourGrade::OFF` and no flag 4. Rust side: `ColourGrade`, `parse_colour_grade` (`vivid`/`neon`/`cinematic`|`film`/`cool`/`warm`, anything else `OFF`), `colour_grade()`, `colour_grade_active()`, `colour_grade_status()`; unit test `planes::tests::should_parse_colour_grade_presets` asserts the shader contains `float3 colour_grade(` and the preset values.
- `crates/bogdy-gpu/src/host.rs` (patched): `exposed` is also true when `colour_grade_active() && !read_now`, so the scene plane is drawn through `planes` instead of copied.
- `crates/bogdy-hle/src/menu.rs` (patched): `ORDERED[3]` (the F10 Image page) lists `color_grade` first, so the row appears in F10.
- `patches/crates/bogdy-game/src/settings.rs`: new `Switch::ColourGrade` (`BOGDY_COLOR_GRADE`, `layer_default = "off"`) and `Setting { key: "color_grade", page: Page::Picture, choices: off/vivid/neon/cinematic/cool/warm, when: When::Now, env: Some("BOGDY_COLOR_GRADE") }`.
- `patches/crates/bogdy-hle/src/settings.rs`: `ours_status` returns `bogdy_gpu::colour_grade_status()` (empty string: the chosen preset shows in the row itself; no new i18n keys).
- `patches/crates/bogdy-gpu/src/lib.rs`: exports `colour_grade_status`.
- `launcher/cyberpunk-rdna2-launcher.ps1` and `launcher/lang/{en,fa}.json`: new Quality row `color_grade` (`default/off/vivid/neon/cinematic/cool/warm`), localized labels (`value_vivid`, `value_neon`, `value_cinematic`, `value_cool`, `value_warm`), SelfTest requires the row; EN/FA key parity holds.
- `scripts/engine-switches.txt`: `BOGDY_COLOR_GRADE` added so `ENV_AMD.ps1` passes a caller's variable through to the engine. `scripts/default-settings.ini`: documented `color_grade = default` row. `tools/package-core.ps1` / `tools/repack-core.ps1`: overlay both files into the package `scripts\` folder.
- `.github/workflows/build-core.yml`: adds `cargo test -p bogdy-gpu --lib planes::`; clone step falls back to the published patched source archive when the upstream host is unreachable; `tools/package-core.ps1` falls back to the published package ZIP for the base parts (checked for a ZIP magic header, since the down host redirects to a web page); the package step gets `GH_TOKEN`.
- Validation: the unit tests above plus the launcher SelfTest run on Windows CI, and the patched engine builds and packages. Not verified on a real RX 6800 XT: the visual look of each grade preset and its GPU cost (the grade is a few ALU ops per pixel on the scene plane, drawn only while a preset other than off is selected), and it does not run with XeSS frame generation (`xefg`) and does not grade menu overlays.

### Core 12 addendum: native shader preparation before play (auto-prepare)

- `scripts/ENV_AMD.ps1`: new shared helpers `Get-BogdyPrepareFingerprint` (SHA-256 over the engine file identity, cache/data/game folders, the pipeline-shaping switches and the newest `settings.ini`), `Test-BogdyPreparedCache`, `Save-BogdyPreparedCache` (writes `<cache>\auto-prepare.json`) and `Invoke-BogdyAutoPrepare`, which runs the engine's own prepare mode (`victory-amd.exe prepare`, same executable, cache and environment as the start) before the game when the cache does not match this start, printing `Shaders:` progress lines (heartbeat every 20 s, log in `%LOCALAPPDATA%\VIctoryBogdy\amd-preload-v1\logs\<stamp>-auto-prepare.log`); `VICTORY_AUTO_PREPARE=0` turns it off; a failed preparation never stops the game.
- `scripts/PLAY_AMD.ps1`: calls `Invoke-BogdyAutoPrepare` right before building the `run` arguments; the existing `-SkipPreparation` switch now skips it; the ENV function-presence list (mixed-install check) includes the new helpers.
- `scripts/PREPARE_AMD.ps1`: after a manual prepare that exits 0, writes the same `auto-prepare.json` marker so the next start skips its automatic pass.
- `tools/package-core.ps1`: overlays the three edited start scripts (`PLAY_AMD.ps1`, `PREPARE_AMD.ps1`, `ENV_AMD.ps1`) into the package `scripts\` folder (the rest of the official scripts stay as shipped). `.github/workflows/build-core.yml`: `scripts/**` added to the push/pull_request path triggers.
- `launcher/cyberpunk-rdna2-launcher.ps1` and `launcher/lang/{en,fa}.json`: new statuses `status_shaders_preparing`/`status_shaders_ready`/`status_shaders_failed` mapped from the script's `Shaders:` lines (`Get-PlayStatusKey`); the window is no longer minimized when Run is pressed — it stays visible showing the preparation status and minimizes once the engine/game process appears (`AutoMinimized` flag, restored on exit as before); SelfTest now checks that the four start scripts ship with one script-set version and that the auto-prepare parts exist in `ENV_AMD.ps1`/`PLAY_AMD.ps1`/`PREPARE_AMD.ps1`, and that the three new UI keys exist in EN and FA.
- Validation: launcher SelfTest + smoke test on Windows CI (`launcher-check.yml`), engine unit suites and the patched build + package (`build-core.yml`, which now also triggers on `scripts/**`). Not verified on a real RX 6800 XT: the first-time `victory-amd.exe prepare` duration with an existing cache and its observed effect on in-game pipeline hitching; the engine's prepare mode and cache identity are upstream behaviour, and the scripts reuse the exact environment `PLAY_AMD.ps1` sets.

## Core 11: launcher settings coverage, standalone launcher and release file downloads

### What was added

- `launcher/cyberpunk-rdna2-launcher.ps1`:
  - `ChoiceQuality`/`ChoiceSwitch`/`ChoiceSize`/`ChoiceExposure` choice arrays; `SettingDefs` expanded with `fsr_fg_generated`, `fg_own_multi`, `antilag2`, `rdna2_quality`, `texture_preset`, `resolution`, `display_mode`, `hdr`, `vsync`, `frame_rate`, `fps_mode`, `exposure`, `vram_target`, `mip_bias`, `mip_bias_static`, `first_person` and every RDNA 2 quality profile field (shadows, faces, water, buildings/streaming), with matching label/description keys in `launcher/lang/en.json` and `fa.json` and localized `value_*` choice labels for `auto/low/medium/high/ultra/windowed/borderless/unlimited/max`.
  - Upscale and Quality panels wrapped in scrollable viewers; Quality column keeps the log fixed at the bottom.
  - Version/fallback release label Core 11; `launcher/cyberpunk-rdna2-launcher.cs` assembly/file version 11.0.0.0; brand hint CORE 11.
  - `Get-ReleaseFileEntry` / `Get-ReleaseFiles`: collects release assets (package ZIP preferring the tag matching the best Core release, fallback largest non-source/non-launcher ZIP; source ZIP; launcher ZIP; `SHA256SUMS.txt`), parses optional `sha256:` asset digest, searches all returned releases (including the standalone launcher release) with the best release first.
  - `Check-Updates` / `Refresh-UpdateUi`: shows the available files with sizes and enables per-file download buttons; package state (`UpdDest`, `UpdDownloadedVerified`, `UpdDownloadExpectedSha`) is tracked separately from other downloads.
  - `Start-ReleaseFileDownload($Kind)` generalizes the background download job (package/source/launcher/sums) with destination `%LOCALAPPDATA%\VIctoryBogdy\cyberpunk-rdna2-launcher\updates\`, SHA-256 verification against asset digest or `SHA256SUMS.txt`, and logs; `Start-UpdateDownload` is a wrapper for `package`.
  - Updates XAML: `UpdFilesTitle`, `UpdFilesText`, `UpdDownloadSourceBtn`, `UpdDownloadLauncherBtn`, `UpdDownloadSumsBtn`.
  - `Install-UpdateFromZip`: when no previous version files exist (bare standalone launcher folder), creates an empty `recovery\pre-update-*` copy and skips `Save-HealthySnapshot` instead of failing, while still installing, verifying per file and rolling back on failure.
  - `Get-CurrentSettingsSummary` includes `rdna2_quality`.
  - SelfTest: settings update/restore with `rdna2_quality = auto`, `shadow_alpha_shadow_quality = ultra`, `water_reflection_ssr = on`; every `SettingDefs` label/desc exists in `en.json`, required setting rows exist, no duplicate rows, new UI keys exist and EN/FA key parity holds; `Get-ReleaseFiles` fake-release checks for package/source/launcher/sums, digest parsing and fallback package/launcher; bootstrap `Install-UpdateFromZip` over an empty root; Core 11 release-tag/fallback checks; WPF XAML parsed with `XamlReader` (Windows PowerShell 5.1 `-STA`) verifying `NeonButton` style and key controls.
  - Launcher startup fix: removed the invalid `Foreground` trigger setter on the template `Border` (moved to a `Style.Triggers` setter on the `Button`), removed `FontFamily` assignment on Grid panels in `Update-LanguageUi` (set on the Window instead — Grid has no `FontFamily` and the Loaded handler aborted after a few seconds with no window), replaced the transparent layered window with an opaque `#05030B` background and forced `RenderOptions.ProcessRenderMode = SoftwareOnly` to avoid all-black WPF rendering on some GPU/HDR setups, moved healthy snapshot/crash scan/automatic backup (at startup and after game exit) into a separate hidden `-Maintenance` process launched and polled by a `DispatcherTimer` so the UI thread never blocks zipping a large shader cache, wrapped the Loaded handler, added startup stage logging with stack traces, updated `Resolve-LauncherRoot` to trim stray quotes and fall back to the script folder, trimmed a trailing backslash from the `-GameDirectory` argument, and updated the `.exe` stub to quote paths with a trailing backslash correctly (`QuoteArg`), resolve `%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe`, log its launch, and show a message box and append to `launcher.log` when the script is missing or PowerShell cannot start.
  - `launcher-check.yml` smoke test: starts the launcher under Windows PowerShell 5.1 `-STA`, waits 12 seconds, requires the process to stay alive and `launcher.log` to contain `startup: window-ready`, `startup: background-tasks-done` and `maintenance: done` without `ERROR loaded`/`FATAL`/failed maintenance lines.
- `tools/package-core.ps1`: retries each upstream base-package chunk download up to 4 times on transport errors.
- `.github/workflows/build-core.yml`: retries the upstream git clone up to 4 times; SelfTest runs with `-STA` so WPF XAML parsing works.
- `tools/package-core.ps1`: Core 11 tag/zip/source names; builds `cyberpunk-rdna2-launcher-standalone-core11.zip` containing only the launcher exe/ps1/cmd, `launcher\lang`, `launcher\assets`, `launcher\theme` and its own `release-info.json`; `SHA256SUMS.txt` covers package, source, standalone launcher and `victory-amd.exe`; `release-meta.json` adds `launcher_zip` / `launcher_zip_sha256`.
- `.github/workflows/build-core.yml`: Core 11 release title `cyberpunk-rdna2 Core 11 - Launcher Settings, Standalone Launcher and File Downloads (3.1.1)`; uploads the standalone launcher ZIP to the Core 11 release and creates/updates the separate prerelease tag `cyberpunk-rdna2-launcher-standalone` with only the bare launcher ZIP.
- `docs/RELEASE-NOTES.md`, `CYBERPUNK-RDNA2-README.md`, `ROLLBACK.md`, `LAUNCHER.md`, `BENCHMARK-RECOVERY-UPDATES.md`, `TEST-REPORT.md` updated for Core 11.

### Validation

- Windows CI runs the same `cargo test` suites as Core 10 (`bogdy-gpu`, `bogdy-game`, `bogdy-hle` including `settings::rdna2_quality_tests`), builds `victory-amd.exe` and packages Core 11 with `release-info.json`, the Core 11 source archive, the standalone launcher ZIP and `SHA256SUMS.txt`.
- Launcher SelfTest on Windows PowerShell 5.1 validates all previous checks plus the new setting rows and EN/FA labels, the Core 11 version/fallback labels, the release-file helper and bootstrap install, and parses the WPF XAML with `XamlReader`; `csc.exe` compiles the launcher stub (version 11.0.0.0).

### Limit

No physical RX 6800 XT/Windows desktop was available in the build environment, so the new scrollable launcher layout, real downloads from GitHub Releases (digest or `SHA256SUMS.txt`), installing the full package from a standalone launcher folder, and the published GitHub releases were not observed on a real desktop. The logic is covered by the Windows PowerShell 5.1 SelfTest and the Windows CI packaging/publish steps.

## Core 10: RDNA 2 visual quality profile and FSR/FG review

### What was added

- `patches/crates/bogdy-game/src/settings.rs`:
  - New `Switch::Rdna2Quality` (`rdna2_quality`, env `BOGDY_RDNA2_QUALITY`, default `auto`; choices `off`/`on`/`auto`), `Target::layer_default` `auto`, video settings row on the Picture page.
  - `RDNA2_QUALITY_SETS` raise-only table (shadows/faces/water/buildings/streaming) with values validated against the existing choices; `rdna2_quality_mode`, `is_rdna2_radeon` (RX 6000 / PRO W6000 4-digit model), `rdna2_quality_enabled` (auto: AMD + RDNA 2 + >= 12 GiB; on: any AMD; off: never), `rdna2_quality_value` (raise-only, skips FPS mode's own rows).
  - Tests `rdna2_quality_profile_is_default_auto_and_raises_only_real_fields`, `rdna2_quality_is_auto_on_rx6000_with_room_and_respects_fps_mode` covering row/defaults, choices, field existence, choice values, raise-only, name detection, memory threshold, off/on/auto rules, FPS mode rows and exclusions.
- `patches/crates/bogdy-hle/src/settings.rs`:
  - `apply_rdna2_quality` called from `applying` after the PS5/highest presets: reads the `rdna2_quality` row, checks card (AMD, RDNA 2 name, memory), raises unwritten block fields, records `o.layer = ("RDNA 2 quality", value)`, logs raised fields; included in the first-apply `ours` line and `values_in_force` (called before the log line).
  - `settings::rdna2_quality_tests`: apply path raises expected shadow/face/water/building fields and label, leaves written rows, does nothing for off/non-AMD/non-RDNA2/small card, honors forced `on`, keeps FPS mode rows, checks every profile key is a real title field.
- `docs/QUALITY-RDNA2.md`: full profile/field explanation, mapping from Cyberpunk 2077 / Modern Warfare settings principles, exclusions kept for FPS/artifact safety, FSR/FG review result, opt-out/rollback; copied into the package by `tools/package-core.ps1`.
- `launcher/cyberpunk-rdna2-launcher.ps1` / `launcher.cs` / `launcher/lang/{en,fa}.json`: version/fallback release label Core 10, assembly/file version 10.0.0.0, brand hint CORE 10, SelfTest release-tag/fallback checks updated to Core 10.
- `tools/package-core.ps1`: Core 10 tag/zip/source names and `QUALITY-RDNA2.md` copied into the package; source archive `cyberpunk-rdna2-source-v3.1.1-core10.zip`; `SHA256SUMS.txt` for package/source/exe.
- `.github/workflows/build-core.yml`: release title `cyberpunk-rdna2 Core 10 - RDNA 2 Visual Quality and FSR/FG Review (3.1.1)`; adds `cargo test -p bogdy-hle --lib settings::rdna2_quality_tests`.
- `docs/RELEASE-NOTES.md`, `CYBERPUNK-RDNA2-README.md`, `ROLLBACK.md`, `FSR-FG-RDNA2.md`, `TEST-REPORT.md` updated for Core 10.

### Validation

- Windows CI runs `cargo test` for `bogdy-gpu` (`overlay::`, `descriptor::slothold`, `branding::`, `shader_replace::`, `fsr_inputs::`, `fsr_masks::`, `fsr_rdna2::`, `hudless::`, `fsr::history_tests`, `fsrfg::tests`, `rt::lite_tests`), `bogdy-game` (`settings::`, `preset_ps5::`, `highest::`) and `bogdy-hle` (`settings::rdna2_rt_profile_tests`, `settings::rdna2_quality_tests`, `settings::preset_ps5_tests`), then builds `victory-amd.exe` and packages Core 10 with `release-info.json`, source archive and `SHA256SUMS.txt`.
- Launcher SelfTest on Windows PowerShell 5.1 validates all previous checks with Core 10 version/fallback labels; `csc.exe` compiles the launcher stub.

### Limit

No physical RX 6800 XT/Windows desktop was available in the build environment. Real visual improvement (leaf shadow silhouettes, face texture sharpness, water reflections, building texture detail) and real FPS/VRAM impact of the RDNA 2 quality profile were not measured on hardware; they are source-grounded and unit-tested only. The profile can be disabled with `rdna2_quality = off` or `VICTORY_FORCE_RDNA2_QUALITY=off` if a scene shows a performance cost.

## Core 9: scheduled automatic backup with limited retention

### What was added

- `launcher/cyberpunk-rdna2-launcher.ps1`:
  - `Normalize-AutoBackupDays`: accepts 1, 3 or 7 (else default 3).
  - `Read-LauncherConfig` / `Write-LauncherConfig`: read/write `autoBackupDays` alongside `language` and `gameDir` in `config.json` (missing/invalid values normalize to 3).
  - `New-RecoveryBackup`: new `-Auto` switch; automatic backups use filename `recovery-auto-<timestamp>.zip` and manifest field `"auto": true`, manual backups keep `recovery-<timestamp>.zip` with `"auto": false`; return object includes `Auto`.
  - `Get-AutoBackupFiles`: lists `recovery-auto-*.zip` only, newest `LastWriteTime` first.
  - `Remove-OldAutoBackups`: deletes automatic backups beyond the newest `Keep` (default 5); manual backup files are not matched/deleted.
  - `Test-AutoBackupDue`: returns true when no last backup exists or elapsed days since last backup is greater than the selected interval.
  - `Get-AutoBackupState`: returns count of automatic backups and the newest automatic backup time (from manifest `created`, fallback file time).
  - `Format-AutoBackupDays` / `Get-AutoBackupIntervalDays`: localized interval label and normalized config interval.
  - `Step-AutoBackupInterval`: cycles 1→3→7, saves `autoBackupDays` via `Write-LauncherConfig`, logs/status, refreshes Recovery UI.
  - `Invoke-AutoBackup`: checks due state against `Get-AutoBackupState`/`Test-AutoBackupDue`, creates an automatic full backup with `-Auto`, prunes with `Remove-OldAutoBackups ... 5`, logs success/failure and updates Recovery tab; called on launcher Loaded and after Run game process exit in `Update-ProcessWatch` (not for benchmark auto-runs).
  - UI: new `RecAutoTitle`/`RecAutoLabel`/`RecAutoPrevBtn`/`RecAutoText`/`RecAutoNextBtn`/`RecAutoInfoText` controls in the Recovery tab; interval selector saved to config; info shows last automatic backup time (or `Never`) and kept count / 5 with manual-backup note; stepper labels set in `Update-LanguageUi`; controls disabled while busy in `Set-Busy`/`Refresh-RecoveryUi`.
  - `SelfTest` additions: interval normalization and config round-trip (default 3, saved 7 with language/gameDir), `Get-AutoBackupIntervalDays` valid/invalid config values, interval display string, `Test-AutoBackupDue` boundaries for never-run/1d/3d/7d, empty auto state, seven automatic backups with `recovery-auto-*` names + auto manifest flag versus manual backup filename/flag, state count/last time, retention removing exactly two oldest of seven while keeping newest five, manual backup preserved.
  - Version label / fallback release tag Core 9; EN/FA keys for automatic backup section/status/log added.
- `launcher/cyberpunk-rdna2-launcher.cs`: assembly/file version 9.0.0.0.
- `tools/package-core.ps1`: Core 9 tag/zip/source names and `release-info.json` version Core 9; copies `BENCHMARK-RECOVERY-UPDATES.md`; creates `cyberpunk-rdna2-source-v3.1.1-core9.zip`; `SHA256SUMS.txt` for package/source/exe.
- `.github/workflows/build-core.yml`: release title `cyberpunk-rdna2 Core 9 - Scheduled Automatic Backup (3.1.1)`; uploads package ZIP, source ZIP and `SHA256SUMS.txt` to `cyberpunk-rdna2-core-9`.
- `docs/BENCHMARK-RECOVERY-UPDATES.md`, `LAUNCHER.md`, `CYBERPUNK-RDNA2-README.md`, `ROLLBACK.md`, `RELEASE-NOTES.md`, `TEST-REPORT.md` updated for Core 9 automatic backups and retention.

### Validation

- `powershell.exe -NoProfile -ExecutionPolicy Bypass -File launcher\cyberpunk-rdna2-launcher.ps1 -SelfTest -Root <repo>` (Windows PowerShell 5.1): all previous checks plus the Core 9 config/interval/due/retention/auto-vs-manual checks listed above.
- `csc.exe` compiles the launcher stub with icon into the packaged exe during packaging; all Core 1–4 engine unit tests run; packaging produces the Core 9 package with `release-info.json`, the Core 9 source archive and `SHA256SUMS.txt`.

### Limit

No physical RX 6800 XT/Windows desktop was available in the build environment. Real startup/game-exit automatic backup execution in the WPF launcher (especially duration with a large shader cache), the new Automatic backup selector/info rendering, and config persistence on a real install were not observed on hardware; they are validated by SelfTest, XAML/JSON checks and Windows CI packaging. Real hardware confirmation of the in-launcher scheduled backup flow is still required.

## Core 8: automatic update install with pre-update rollback

### What was added

- `launcher/cyberpunk-rdna2-launcher.ps1`:
  - `Copy-VersionFiles` gained an optional `-IncludeLegacy` switch so the pre-update copy captures all existing version items while normal snapshots keep the legacy `mods\BogdyMunu` skip rule.
  - `Get-PathFileHashes` / `Compare-PathHash`: recursive SHA-256 comparison of files/folders (single file hashes too) used for post-install verification.
  - `Restore-VersionItems`: restores the given version item paths from a backup directory to the install root, removing newly added items that did not exist in the backup.
  - `Expand-UpdateStagingZip`: opens the package ZIP read-only, extracts files into a unique staging folder under `updates\staging` with traversal/absolute/drive/NUL path rejection and target-root containment checks, skips directory entries, rejects empty packages, and resolves a single top-level package folder when present.
  - `Test-UpdateStagingRoot`: requires `victory-amd.exe`, `cyberpunk-rdna2-launcher.ps1` (both non-empty) and `release-info.json` or `build-info.json`.
  - `Install-UpdateFromZip`: optional expected SHA-256 re-verification of the package; staging extraction; package/tag validation; pre-update copy (`recovery\pre-update-<time>` with `-IncludeLegacy`); `Save-HealthySnapshot` of the current version before replacement (old healthy kept as `recovery\healthy-old-*`); replacement of only `$script:VersionItems` present in the package (skipping legacy `BogdyMunu` when package has `BogdyMenu`), touching each item before copy so partial failures roll back; post-copy SHA-256 verification of every touched item plus required engine/launcher existence checks; on any copy/verification failure `Restore-VersionItems` rolls back all touched items and reports `"Update install failed and was rolled back: ..."`; staging cleanup in `finally`.
  - Updates UI: new `UpdInstallBtn` ("Install update") in the Updates panel; state `UpdDownloadedVerified`/`UpdDownloadedSha`/`UpdDownloadExpectedSha`/`UpdInstallBusy`; `Update-UpdateDownload` records verified state only on SHA-256 match (mismatch/unverified reset it); `Refresh-UpdateUi` enables Install only when a verified downloaded ZIP exists and no download/install is running; `Install-UpdateUi` refuses while launcher/game/benchmark is busy, re-verifies and installs, logs/statuses, starts a fresh launcher instance (`cyberpunk-rdna2-launcher.exe` or updated PowerShell script) via `Start-UpdatedLauncher` and closes the old window on success, or shows failure/rollback/restart error statuses.
  - `SelfTest` additions: `Test-UpdateStagingRoot` rejects a package missing the launcher; secure staging extraction and single-folder resolution; SHA-256 mismatch and release-tag mismatch rejected before changes; full install from a synthetic ZIP into a fake root (new engine/build/release/launcher/scripts/theme content, new script inside replaced `scripts`, unrelated mod and save file preserved, directory contents replaced); pre-update backup contains old files; healthy snapshot refreshed with old files and previous healthy moved to `healthy-old-*`; staging folder cleaned; `Compare-PathHash` equal/different checks; unsafe `../` zip entry rejected; partial replacement failure triggered via an unrelated file blocking a path rolls back old engine/scripts, removes new `launcher` dir and `release-info.json`, keeps the unrelated file, and returns a rolled-back error message.
  - Core 8 version label / fallback release tag updated; EN/FA keys for install button/status/log added (`upd_install`, `upd_install_need_download`, `upd_install_busy`, `upd_installing`, `upd_install_done`, `upd_install_failed`, `upd_install_restart_failed`, `log_update_installed`, `log_update_install_failed`).
- `launcher/cyberpunk-rdna2-launcher.cs`: assembly/file version 8.0.0.0.
- `tools/package-core.ps1`: Core 8 tag/zip/source names and `release-info.json` version Core 8; copies `BENCHMARK-RECOVERY-UPDATES.md`; creates `cyberpunk-rdna2-source-v3.1.1-core8.zip`; `SHA256SUMS.txt` for package/source/exe.
- `.github/workflows/build-core.yml`: release title `cyberpunk-rdna2 Core 8 - Automatic Update Install (3.1.1)`; uploads package ZIP, source ZIP and `SHA256SUMS.txt` to `cyberpunk-rdna2-core-8`.
- `docs/BENCHMARK-RECOVERY-UPDATES.md`, `LAUNCHER.md`, `CYBERPUNK-RDNA2-README.md`, `ROLLBACK.md`, `RELEASE-NOTES.md`, `TEST-REPORT.md` updated for Core 8 automatic update install.

### Validation

- `powershell.exe -NoProfile -ExecutionPolicy Bypass -File launcher\cyberpunk-rdna2-launcher.ps1 -SelfTest -Root <repo>` (Windows PowerShell 5.1): all previous checks plus the Core 8 staging/hash/update-install/rollback checks listed above.
- `csc.exe` compiles the launcher stub with icon into the packaged exe during packaging; all Core 1–4 engine unit tests run; packaging produces the Core 8 package with `release-info.json`, the Core 8 source archive and `SHA256SUMS.txt`.

### Limit

No physical RX 6800 XT/Windows desktop was available in the build environment. Installing a real downloaded update from the WPF UI (including starting the updated launcher instance and closing the old window), the new Install update button rendering, and rollback against a real locked/large game install were not observed on hardware; they are validated by SelfTest, XAML/JSON checks and Windows CI packaging. Real hardware confirmation of the in-launcher update/restart flow is still required.

## Core 7: benchmark scene labels and multi-run

### What was added

- `launcher/cyberpunk-rdna2-launcher.ps1`:
  - **Scene selector:** `$script:BenchScenes = @('city','driving','interior')`; UI selector (`BenchScenePrevBtn`/`BenchSceneText`/`BenchSceneNextBtn`) in the Benchmark tab; `Get-BenchSceneKey` (missing/legacy scene → `unlabeled`) and `Get-BenchSceneDisplay`; each saved result now includes `scene`, `batch_id`, `run_index` and `run_total`; saved-result labels show the scene (`bench_result_line_scene`).
  - **Run mode selector:** `$script:BenchRunChoices = @(1,3)`; UI selector (`BenchRunsPrevBtn`/`BenchRunsText`/`BenchRunsNextBtn`) with Single run / 3 runs (auto). `Start-Benchmark` initializes `$script:BenchBatch` for multi-run; `Start-BenchmarkRun` starts each run with a fresh CSV; `Complete-Benchmark` appends the individual result to the batch and, while runs remain, sets `PendingNext` + `AutoClosing`; `Close-BenchGameForNextRun` requests the game window to close (and `Update-BenchCloseTimer` kills the game process after 5 s if it did not exit); `Update-ProcessWatch` keeps the launcher busy while `PendingNext`, starts `$script:BenchNextTimer` (2 s) and suppresses exit-code-only crash reports for intentional auto-closes (log marker crash detection still runs); `Start-BenchNextRunFromBatch` relaunches the next run with the same scene, duration and settings. A failed run aborts the batch with a localized reason; completed individual runs stay saved. Launcher window stays minimized between runs and restores after the final run.
  - **Multi-run summary:** `Get-BenchBatchSummary` computes `runs`, `avg_fps` (mean of run average FPS), `low1_fps` (mean of run 1% lows), `worst_low1_fps`, `vram_peak_mb` (max), `temp_peak_c` (max), `avg_fps_spread` and `consistency_score = clamp(0,100, 100 × (1 − spread ÷ mean avg FPS))`; `Format-BenchBatchSummary` renders it; `Save-BenchBatch` stores it in the `batches` array of `benchmarks\results.json` (schema 2, last 20 batches); `Refresh-BenchBatchUi` shows the latest batch or in-progress state; `Load-BenchBatches`/`Read-BenchData`/`Write-BenchData` replace the old results-only reader/writer and `Save-BenchResults` preserves existing batches when saving a result.
  - **Scene-aware comparison:** `Get-BenchSceneNeighborIndex` finds same-scene neighbors in either direction with an excluded index; `Get-BenchInitialIndices` picks the newest result as A and a same-scene partner as B when available (else previous result); `Move-BenchSelection` cycles A across all results, snaps B to a same-scene neighbor, and cycles B only through same-scene results when one exists (falling back to other results otherwise); `Get-BenchComparisonText` adds a localized warning with both scene labels when A and B have different scenes.
  - **Related selector fix:** stepper button labels (`<`, `>`) are now set for all benchmark/recovery selectors in `Update-LanguageUi`.
  - **SelfTest additions:** scene key/legacy display, same-scene neighbor search (forward/backward/exclusion/none/empty), initial A/B selection preferring same scene and fallback, scene-mismatch comparison warning present on different scenes and absent on same scene, result label contains scene, batch summary math (synthetic runs 100/90/110 avg FPS → avg 100, avg 1% low 70, worst 1% low 65, peak VRAM 8500, peak temp 74, spread 20, consistency 80.0%), single-run consistency 100, batch format text, `Save-BenchBatch`/`Load-BenchBatches`, preserving batches across `Save-BenchResults`; fallback release info/compare tests updated to Core 7; new EN/FA key presence and parity.
- `launcher/lang/en.json` + `launcher/lang/fa.json`: new scene (city/driving/interior/unlabeled), run mode, multi-run status/log/summary and scene-mismatch keys; `brand_hint` updated to Core 7; benchmark intro updated to mention scene and multi-run.
- `launcher/cyberpunk-rdna2-launcher.cs`: assembly/file version 7.0.0.0.
- `tools/package-core.ps1`: Core 7 tag/zip/source names, `release-info.json` version Core 7, copies `BENCHMARK-RECOVERY-UPDATES.md`, source archive `cyberpunk-rdna2-source-v3.1.1-core7.zip`, `SHA256SUMS.txt` for package/source/exe.
- `.github/workflows/build-core.yml`: release title `cyberpunk-rdna2 Core 7 - Benchmark Scenes & Multi-Run (3.1.1)`; uploads package ZIP, source ZIP and `SHA256SUMS.txt` to `cyberpunk-rdna2-core-7`.
- `docs/BENCHMARK-RECOVERY-UPDATES.md`, `LAUNCHER.md`, `CYBERPUNK-RDNA2-README.md`, `ROLLBACK.md`, `RELEASE-NOTES.md`, `TEST-REPORT.md` updated for Core 7 scenes/multi-run.

### Validation

- `powershell.exe -NoProfile -ExecutionPolicy Bypass -File launcher\cyberpunk-rdna2-launcher.ps1 -SelfTest -Root <repo>` (Windows PowerShell 5.1): all previous checks plus the Core 7 scene helper, neighbor selection, comparison warning, batch summary math, batch persistence and key/parity checks.
- `csc.exe` compiles the launcher stub with icon into the packaged exe during packaging; all Core 1–4 engine unit tests run; packaging produces the Core 7 package with `release-info.json`, the Core 7 source archive and `SHA256SUMS.txt`.

### Limit

No physical RX 6800 XT/Windows desktop was available in the build environment. The real 3-run engine benchmark (automatic game close and relaunch between runs, in-world recording, timing of the 2 s restart delay, sensor values), the new WPF scene/run selectors and batch summary rendering, and a live in-launcher GitHub release check/download were not observed on hardware; they are validated by SelfTest, XAML/JSON well-formedness checks and Windows CI packaging. Real hardware confirmation of the automatic game close/relaunch behavior on the user's setup is still required.

## Core 6: benchmark, recovery and update center

### What was added

- `launcher/cyberpunk-rdna2-launcher.ps1`: navigation tabs (`Controls`, `Benchmark`, `Recovery`, `Updates`) and new backend/UI logic (bilingual EN/FA strings in `launcher/lang/{en,fa}.json`):
  - **Benchmark:** `Read-FrameCsv` / `Get-CsvBenchmarkStats` parse the engine's `frame,t_us,frame_ms,fg,in_world` CSV (`crates/bogdy-gpu/src/framecsv.rs`), ignore pre-world frames, apply the selected 30/60/90 s window from the first `in_world=1` frame, and compute Average FPS, 1% low, 0.1% low, minimum FPS, P99/max frame ms, FG share and frames/world seconds. `Get-PresetRecommendation` returns `series-s` (avg < 55 or 1% low < 40 or peak temperature ≥ 84 °C or VRAM peak ≥ 90% of GPU memory), `ps5-pro` (avg ≥ 85, 1% low ≥ 60, temperature < 80 °C or unavailable, VRAM < 85% or unavailable), otherwise `ps5`. `Start-Benchmark` temporarily sets `BOGDY_FRAME_CSV` for the launched `scripts\PLAY_AMD.ps1` process only and restores the previous value after start; `Update-BenchmarkTimer` polls the CSV and samples sensors every 3 s (`Get-SensorSample`: Windows `\GPU Adapter Memory(*)\Dedicated Usage`, optional LibreHardwareMonitor WMI sensors, ACPI thermal zone / Thermal Zone counter, LibreHardwareMonitor / Power Meter counter; unavailable sensors stay `N/A` with source `N/A`); `Complete-Benchmark` saves results to `benchmarks\results.json` (last 40) with GPU/driver/settings snapshot and recommended preset/reason. Saved results A/B selectors compare avg FPS, 1% low, VRAM, temperature and power.
  - **Recovery:** `Find-LatestCrash` / `Get-CrashMarkers` inspect the last 5 `*-runtime.log` files (last 2 MB) and sibling `.exit.json` under `%LOCALAPPDATA%\VIctoryBogdy\amd-preload-v1\logs` for `DXGI_ERROR_DEVICE_REMOVED/HUNG/RESET`, `0x887A0005/0006`, `host GPU device removed`, `stall: no frame begun`, `PageFault`/`page fault`, `DRED`, `DEVICE_HUNG`, `MAKE_RESIDENT`, `breadcrumb`, `DeviceRemovedReason` and non-zero exit codes except `0xC000013A` (`Test-CrashExitCode`). `Invoke-CrashScan` runs after Run game/Benchmark exits, on launcher startup and from the Scan button; `New-CrashReport` writes `recovery\reports\crash-<log>.txt` and `.json` (idempotent per log). `New-RecoveryBackup` writes `recovery\backups\recovery-<time>.zip` containing `data/` (`%LOCALAPPDATA%\VIctoryBogdy\data`: saves and `settings.ini`), `cache/` (resolved cache directory: `bogdy-cache` or `launcher-cache-dir.txt`) and `backup.json`; `Restore-RecoveryBackup` renames current data/cache folders to `.before-restore-<time>`, extracts with path-traversal checks and rolls back the renames on error. `Save-HealthySnapshot` copies `VersionItems` (`victory-amd.exe`, build/release info, shader sets, `scripts`, launcher files/folder, F10 theme files) into `healthy\files` with `manifest.json`, keeping previous snapshots under `recovery\healthy-old-*`, and is auto-created on first run when `victory-amd.exe` exists; `Restore-HealthySnapshot` keeps a `recovery\pre-rollback-*` copy and replaces only those version items (unrelated mods, saves, settings and cache untouched).
  - **Updates:** `Check-Updates` calls `https://api.github.com/repos/SajadEthan/victory-bogdy_beter/releases?per_page=10` (public repo), picks the non-draft release with the highest `core-N` tag, compares it with `Get-CurrentReleaseInfo` (reads package `release-info.json`, fallback `build-info.json` commit and tag `cyberpunk-rdna2-core-6` / `Core 6`) via `Compare-ReleaseTags` (`update`/`newer`/`different`/`current`), and selects the package ZIP asset (excluding source archives) with size/digest and optional `SHA256SUMS.txt`. `Start-UpdateDownload` downloads the asset with a background PowerShell job (`Invoke-WebRequest`) into `updates\`, polling progress; the job verifies SHA-256 from the asset `digest` (`sha256:...`) or by parsing `SHA256SUMS.txt`, and the UI reports verified/unverified/mismatch. Release page and downloads folder can be opened.
  - **SelfTest additions:** synthetic frame CSV (pre-world frames ignored, world frame count, Average FPS, 1% low, FG share, duration window, missing-world/invalid CSV handling), recommendation thresholds (PS5 Pro, Series S thermal, Series S VRAM, PS5, Series S low FPS), `Save-BenchResults`/`Load-BenchResults`, release tag comparison and release-info defaults/file read, crash marker + DRED detection, txt/json report creation, clean-log rejection, exit-code filter, full backup ZIP + manifest read + restore preserving `settings.ini` and cache with `.before-restore-*` copies, healthy snapshot + manifest + rollback preserving unrelated mod files with pre-rollback copy, new EN/FA key presence and parity.
- `launcher/lang/en.json` + `launcher/lang/fa.json`: new bilingual keys for tabs, benchmark metrics/reasons/status, recovery backup/crash/healthy texts and update statuses; `brand_hint` updated to Core 6.
- `tools/package-core.ps1`: Core 6 tag/zip name, writes `release-info.json` into the package (tag, version, commit, package/source names, timestamp), copies `BENCHMARK-RECOVERY-UPDATES.md`, creates `cyberpunk-rdna2-source-v3.1.1-core6.zip` via `git -C <upstream> archive --format=zip HEAD`, includes package ZIP, source ZIP and `victory-amd.exe` in `SHA256SUMS.txt`, and records source/zip hashes in `release-meta.json`.
- `.github/workflows/build-core.yml`: release title `cyberpunk-rdna2 Core 6 - Benchmark, Recovery & Update Center (3.1.1)`; uploads package ZIP, source ZIP and `SHA256SUMS.txt` to the `cyberpunk-rdna2-core-6` release.
- `docs/BENCHMARK-RECOVERY-UPDATES.md` (Persian guide with sensor sources, thresholds, paths, backup/rollback behavior, update verification and limitations); README/LAUNCHER/ROLLBACK/RELEASE-NOTES/TEST-REPORT updated for Core 6.

### Validation

- `powershell.exe -NoProfile -ExecutionPolicy Bypass -File launcher\cyberpunk-rdna2-launcher.ps1 -SelfTest -Root <repo>` (Windows PowerShell 5.1): validates all previous checks plus the Core 6 synthetic benchmark statistics, recommendation thresholds, results save/load, release info/comparison, crash/DRED report generation, backup ZIP restore and healthy snapshot rollback.
- `csc.exe` compiles `launcher/cyberpunk-rdna2-launcher.cs` with the generated icon into the packaged exe during packaging.
- All Core 1–4 engine unit tests still run; the Windows build compiles `victory-amd.exe`; packaging produces the Core 6 package with `release-info.json`, the Core 6 source archive and `SHA256SUMS.txt`.

### Limit

No physical RX 6800 XT/Windows desktop was available in the build environment. The real game writing `BOGDY_FRAME_CSV` during an in-world session, actual FPS/VRAM/temperature/power readings, availability of LibreHardwareMonitor/ACPI/Power Meter sensors, visual rendering/animations of the new WPF tabs, actual window interactions and a live in-launcher GitHub download were not observed on hardware; they are validated by script parse, SelfTest, XAML well-formedness/name checks and Windows CI packaging. Benchmark metric values and sensor readings on a real RX 6800 XT still need the user's confirmation; a benchmark with no supported sensor honestly records `N/A` and its source.

## Core 5: cyberpunk-rdna2 launcher and F10 theme

### What was added

- `launcher/cyberpunk-rdna2-launcher.ps1`: WPF launcher written for Windows PowerShell 5.1 (ASCII-only script; localized strings loaded as UTF-8 JSON):
  - Custom borderless neon window, animated background (image + skyline bars, glow pulse, moving scanlines, neon particles), glass panels, digital `< value >` selectors, brand logo/icon/window title `cyberpunk-rdna2`.
  - Language switch EN/FA at runtime (full RTL layout for Persian); all labels/descriptions/status/log strings in `launcher/lang/{en,fa}.json`.
  - Game folder detection (`Find-GameFolder`) using saved config, `VICTORY_GAME_DIR`, `game-folder.txt`, official launcher `config.json`, package/parent folders, common drive/Epic/Steam paths, plus Browse folder dialog; saves only the launcher's own `config.json`.
  - Settings INI helpers (`Read-IniValues`, `Update-SettingsFile`, `Backup-SettingsFile`, `Restore-SettingsFile`) that preserve comments/sections/unrelated rows, support CRLF, write UTF-8 without BOM and back up before every write.
  - Presets `series-s`, `ps5`, `ps5-pro` mapping to `ray_tracing` Core 3 profiles plus coherent FSR/FG/image/texture/motion blur/anisotropy rows; individual controls for upscaler, FSR version, upscaler mode/sharpening, frame generation/generator/HUDless, ray tracing, image preset, texture detail, motion blur and anisotropy.
  - Backup list navigation, restore with safety backup, safe shader prepare (`scripts\PREPARE_AMD.ps1`) and game run (`scripts\PLAY_AMD.ps1 -GameDirectory ...`) with process output/log capture; PowerShell 7 discovery including portable `START_DEPS_PS51.ps1` fallback.
  - Default theme bootstrap: writes/sets `theme_file=cyberpunk-rdna2.ini` in `mods\BogdyMenu\settings.ini` (and legacy `mods\BogdyMunu` if present) when missing or when the current theme is empty or a previous shipped default (`bogdy_neon_rosa.ini`/`victory_deluxe.ini`), with `settings.ini.bak-cyberpunk-rdna2`; a player-chosen theme is kept.
  - `-SelfTest` mode: checks EN/FA key parity, theme ini keys, generated assets, game folder validation, settings path resolution, INI update/comment preservation/backup/restore, preset choices/keys and theme default/idempotence/chosen-theme preservation in a temporary directory.
- `launcher/cyberpunk-rdna2-launcher.cs`: tiny .NET Framework WinExe stub with assembly metadata (`cyberpunk-rdna2` product/title) and icon, launching the PowerShell WPF script; compiled by `tools/package-core.ps1` with `csc.exe` into `cyberpunk-rdna2-launcher.exe`.
- `launcher/CYBERPUNK-RDNA2-LAUNCHER.cmd`: fallback launcher without the exe stub.
- `launcher/lang/en.json` + `launcher/lang/fa.json`: complete bilingual UI strings.
- `brand/make_launcher_assets.py`: generates launcher/F10 theme artwork from the supplied Cyberpunk-Rdna 2 mark: wide logo (`logo.png`), multi-size `icon.ico`/`icon.png`, neon city `banner.jpg`, glass `select.png`, dark city `background.jpg`; copies theme images under `launcher/theme/cyberpunk-rdna2/`.
- `launcher/theme/cyberpunk-rdna2.ini`: complete Bogdy Menu theme named `cyberpunk-rdna2` using black/violet + neon magenta/violet/warm pink/cyan palette, frosted glass panels/backdrop/description, neon frame/glow, selection image, banner/logo images, rain particles (`particle_area=screen`, `particle_count=56`, `animation_fps=30`), selection/open animation; all menu parts styled (menu/banner/logo/title/crumb/panel/row/row_alt/select/indicator/heading/disabled/arrow/toggle/slider/list/badge/scrollbar/thumb/desc/footer/search/notify/backdrop).
- `tools/package-core.ps1` + `.github/workflows/build-core.yml`: generate launcher/theme assets, run launcher SelfTest on Windows PowerShell 5.1, compile launcher exe with icon, package launcher files/lang/assets/theme, copy theme into `mods\BogdyMenu\themes` (with fallback to a legacy `mods\BogdyMunu` folder if present; packaging fails if no Bogdy Menu folder exists) and set shipped default theme `theme_file=cyberpunk-rdna2.ini` with backup when the shipped value is `bogdy_neon_rosa.ini`; package `LAUNCHER.md`; Core 5 tag/zip/release title.
- **Original upstream comparison:** `apps/bogdy/src/menu_theme.rs` and the original package's `mods\ViceHook.log` / `licenses\THIRD-PARTY.txt` confirm the menu lives in `mods\BogdyMenu` (the launcher and package now target that path, with the legacy `BogdyMunu` fallback); the original `packaging/bogdy-menu-theme/victory_deluxe.ini` and theme keys/README were used as the healthy reference for the `cyberpunk-rdna2` theme keys, and `scripts\ENV_AMD.ps1` confirms the `7952987A` settings folder.
- `docs/LAUNCHER.md`, README, RELEASE-NOTES, ROLLBACK updated for the launcher/theme/usage/rollback.

### Validation

- `powershell.exe -NoProfile -ExecutionPolicy Bypass -File launcher\cyberpunk-rdna2-launcher.ps1 -SelfTest -Root <repo>`: validates localization parity, theme/asset presence, INI update/backup/restore preserving comments, preset choices, game folder detection and default theme behavior on PowerShell 5.1.
- `csc.exe` compiles `launcher/cyberpunk-rdna2-launcher.cs` with the generated icon into the packaged exe during packaging.
- All Core 1–4 engine unit tests still run; the Windows build compiles `victory-amd.exe`; packaging produces the Core 5 ZIP with launcher, theme, docs and `SHA256SUMS.txt`.

### Limit

No physical RX 6800 XT/Windows desktop was available in the build environment, so the actual rendered WPF window/animations and F10 theme layout/artwork were not visually inspected on hardware; they are validated by script parse/SelfTest, asset generation, icon/exe compilation and Windows CI packaging. Game launch/prepare paths use the existing official `scripts\PLAY_AMD.ps1`/`PREPARE_AMD.ps1` unchanged.

## Core 4: FSR 4.1.2 / Frame Generation fixes for RDNA 2

### What was changed

- `crates/bogdy-gpu/src/fsr_rdna2.rs` (new, overlaid by `patches/`): pure policy helpers with unit tests:
  - `switch` / `fsr_hudless_enabled` / `pause_reset_enabled` / `pool_trim_enabled`: explicit `0/off/false/no` and `1/on/true/yes` honoured; unset/empty/auto/default follows the AMD default (`HUDless` on, pause reset on, pool trim on; non-AMD off for HUDless/trim).
  - `copy_region`, `vectors_size`, `whole_source`: clamp copy regions to source dimensions and compute the motion-vector region (render size, or upscale size with display-resolution MVs).
  - `FgPath` / `fg_path`: separates native FSR 4 FG (`4.x`) from the FSR 3.1 frame-interpolation fallback (`3.x`) for logging/documentation.
- `crates/bogdy-gpu/src/fsr_inputs.rs`: replaced the per-dispatch `Vec` with a fixed 3-slot `Oversized` buffer; same counting/fitting behaviour and tests.
- `crates/bogdy-gpu/src/hudless.rs` (via `tools/patch-upstream.py`): `BOGDY_FSR_HUDLESS` now defaults on for AMD when unset (explicit `off`/`0` respected); ring trim uses the AMD `BOGDY_FG_POOL_TRIM` default. Tests updated/added.
- `crates/bogdy-gpu/src/fsr.rs` (via `tools/patch-upstream.py`):
  - `BOGDY_UPSCALER_PAUSE_RESET` defaults on for AMD when unset (explicit `off`/`0` respected), using the shared helper.
  - Dispatch uses fixed arrays for host resources, moves/transitions and missing-resource checks instead of three `Vec` allocations per frame.
- `crates/bogdy-gpu/src/dlssfg.rs` (via `tools/patch-upstream.py`):
  - `InputCopies` records `vectors_region` / `vectors_whole`; `input_copies` creates the motion-vector copy at the used region size (clamped to source), and `dispatched` copies with `CopyTextureRegion` for a partial region or `CopyResource` for the whole texture; depth copy remains whole-subresource and is fitted in the runtime description.
  - `BOGDY_FG_POOL_TRIM` defaults on for AMD via the shared helper.
  - `present` computes `fresh_feature` and includes it in the FG `reset` flag so a newly created context starts with `reset=true`.
  - Context creation log includes `path = native FSR 4 frame generation` or `FSR 3.1 frame interpolation fallback ...`.
- `crates/bogdy-gpu/src/fsrfg.rs` (via `tools/patch-upstream.py`):
  - `Frame` gains `vectors_size`; `generate` validates it with `unfit_vectors` and passes fitted resource descriptions (`render` for depth, `vectors_size` for motion vectors) to `PrepareV2` (FSR 4.1.2 #218 guard extended to FG).
  - Provider selection logs `path` via `fg_path`; unit test added for vector-size validation.
- `crates/bogdy-game/src/settings.rs`: updated `fsr_hudless` about text (default on AMD, off switch).

### Measurements: FPS, VRAM, quality and latency

**Hardware measurement was not possible in this environment:** no physical RX 6800 XT/Windows desktop is available, so real FPS, VRAM, FG latency and visual output were not recorded on hardware. All numbers below are **source-based estimates/calculations**, detailed in `FSR-FG-RDNA2.md`:

- VRAM estimate (4-byte textures): 12 full-size depth+MV copy pairs = ~354 MiB at 2560×1440 and ~796 MiB at 3840×2160; motion-vector copy shrink saves up to ~44% of that copy's VRAM/bandwidth at Ultra Quality; HUDless ring 6 textures = ~88 MiB at 1440p / ~199 MiB at 4K, trimmed to start at 2 textures (~29/66 MiB) and released when idle; total estimated saving ~100–500+ MiB depending on resolution/mode. Pool trim frees idle copies (max 4 kept while FG on, 0 after FG off).
- FPS estimate: engine-side overhead removed is ~1–4% for the FSR dispatch path (no render-scale/sharpness change) and ~3–8% average for the FG path, up to 10–30% in VRAM-bound scenes (4K/heavy RT) from reduced VRAM pressure/copy bandwidth. This 10–30% target range is **estimated, not measured on RX 6800 XT**.
- FSR FG on RX 6800 XT: native FSR 4 FG is not offered on RDNA 2; the runtime's FSR 3.1 frame interpolation provider is used on the layer pacer (`BOGDY_FSR_FG_PROXY=0`), documented with its quality limitations and estimated latency (~one display interval to a few ms GPU cost).

### Validation

- `cargo test -p bogdy-gpu --lib fsr_rdna2::` — switch parsing/defaults, AMD-only HUDless/trim defaults, copy region/vector sizing, FSR 4 vs FSR 3.1 provider path.
- `cargo test -p bogdy-gpu --lib hudless::` — HUDless default follows AMD card, switch parsing, ring sizes and AMD defaults.
- `cargo test -p bogdy-gpu --lib fsr::history_tests` — temporal reset/pause/gap tests still pass with the new default.
- `cargo test -p bogdy-gpu --lib fsrfg::tests` — context/frame size validation plus new motion-vector region validation test.
- Existing `fsr_inputs::`, `fsr_masks::`, `rt::lite_tests`, `bogdy-game settings::/preset_ps5::/highest::`, `bogdy-hle settings::rdna2_rt_profile_tests`, `settings::preset_ps5_tests` remain in the CI test step.
- The Windows CI build compiles the patched engine (`scripts/BUILD_AMD.ps1`) and packages the Core 4 ZIP.

### Limit

No physical RX 6800 XT run was available to measure actual FPS/VRAM/FG latency or inspect HUDless/ghosting on hardware. Hardware validation of the 10–30% target, FSR 3.1 FG quality/latency and visual output is still required; `BOGDY_FSR_HUDLESS`, `BOGDY_UPSCALER_PAUSE_RESET`, `BOGDY_FG_POOL_TRIM`, `BOGDY_FSR_VERSION` and `BOGDY_FSR_FG_PROXY` allow A/B without editing files.

## Core 3: RX 6800 XT RT presets

### What was added

- `crates/bogdy-game/src/settings.rs`: new `Rdna2RtPreset` table (`RDNA2_RT_PRESETS`) and helpers `rdna2_rt_profile`, `rt_preset_text`, `rt_profile_owns`. The `ray_tracing` row now offers `series-s` (value 3), `ps5` (4) and `ps5-pro` (5) after `off`/`lite`/`full`.
  - `series-s`: `bvh_quality` low, RT sun/local/distant/dynamic shadows low/off, shadow map quality medium, `ssro_sample_count` 2, `frame_rate` 60, `vram_target` 80%, host refit every 4 frames, 256 MiB positions pool, serial builds on, `BOGDY_TITLE_DENOISERS=histories`.
  - `ps5`: `bvh_quality` high, RT distant lights/dynamic shadows on while RT sun/local stay low, shadow map quality high, `ssro_sample_count` 4, `frame_rate` 120, `vram_target` 88%, host refit every 2 frames, 512 MiB pool, serial builds on, full title denoiser (`on`).
  - `ps5-pro`: `bvh_quality` ultra, RT sun medium and local low, RT distant/dynamic on, shadow map quality ultra, `ssro_sample_count` 8, `frame_rate` unlimited (240), `vram_target` 90%, host refit every frame, 1024 MiB pool, serial builds on, full title denoiser (`on`).
- `crates/bogdy-game/src/preset_ps5.rs`: the PS5 quality preset and 3.1.1 "Highest quality" leave rows owned by an active RX 6800 XT RT profile alone (`rt_profile_owns`).
- `crates/bogdy-hle/src/settings.rs`:
  - `apply_rt_profile_defaults`: applies profile rows at startup where `settings.ini`/environment/launcher leave them at default; respects explicit player rows, leaves FPS mode's `local_shadow_quality` to FPS mode, and treats the shipped `frame_rate = unlimited` as the file's own default while a different player pick wins.
  - `Target::RtPreset` host wiring: selects the profile's refit interval, positions pool and serial builds (`bogdy_gpu::rt_set_rdna2_profile`) and sets `BOGDY_TITLE_DENOISERS` through `bogdy_core::switches` (environment still wins). `off`/`lite`/`full` clear the profile tuning and behave as before.
  - `apply_rt_preset`: returns profiles without overwriting their rows; a `BOGDY_RT=off` overruled host still forces its off values over profile RT fields unless the player explicitly wrote the row.
- `crates/bogdy-gpu/src/rt.rs` + `crates/bogdy-gpu/src/lib.rs`: runtime profile tuning (`set_rdna2_profile`, `clear_rdna2_profile`, `rdna2_profile_tuning` re-exported as `rt_*`), read by `refit_every`, `pool_bytes` and `serial_builds` only when the corresponding `BOGDY_RT_*` environment variable is not set.
- `apps/bogdy/src/run.rs` (applied by `tools/patch-upstream.py`): `BOGDY_TITLE_DENOISERS` is read through `bogdy_core::switches::var` (so settings.ini can set it) and the new `histories` mode patches only `denoiser_histories` while leaving the spatial reflection/shadow filters intact.
- `tools/package-core.ps1`: Core 3 tag/archive name and generated `PLAY-RT-SERIES-S.cmd`, `PLAY-RT-PS5.cmd`, `PLAY-RT-PS5-PRO.cmd` launcher entries; `RT-PRESETS.md` is copied into the package.

### Artifact / crash safety choices

- `rt_local_shadows` stays `low` in all three presets to avoid the known blocky/glass/shadow artifacts from raising RT local shadows; only `ps5-pro` raises RT sun shadows to medium.
- `reflection_quality`/`mirror_quality` are not touched (upstream crash reports around reflection changes; also excluded from the PS5 quality preset).
- Since disabling the spatial reflection denoiser was measured upstream (PR #930) to cause car-window red/salmon artifacts and reflective-scene regressions, `series-s` disables only temporal histories (`histories`), while `ps5`/`ps5-pro` keep the full title denoiser.
- Serial BVH builds are on in all presets (upstream RX 6800 XT `BuildRaytracingAccelerationStructure` mitigation).
- Core 2 FSR 4 input-fit and mask fixes and the RDNA 2 LOD depth-reject tree shaders remain unchanged and active.

### Measurements: FPS, quality and VRAM

**Hardware measurement was not possible in this environment:** there is no physical RX 6800 XT/Windows desktop here, so real FPS and VRAM were not recorded. The following deterministic differences are verified by unit tests on the preset tables; the relative performance/VRAM effects are source-based estimates, clearly labelled in `RT-PRESETS.md`:

| Metric | series-s | ps5 | ps5-pro |
|---|---:|---:|---:|
| BVH refit rate | 1 per 4 frames (15 per 60 frames) | 1 per 2 frames (30 per 60) | every frame (60 per 60) |
| Positions pool cap | 256 MiB | 512 MiB | 1024 MiB |
| `bvh_quality` | low | high | ultra |
| RT sun / local / distant / dynamic | low / low / off / off | low / low / on / on | medium / low / on / on |
| Shadow sampling (`ssro_sample_count`) | 2 | 4 | 8 |
| VRAM target | 80% | 88% | 90% |
| Frame budget | 60 | 120 | unlimited (240) |
| Denoiser switch | `histories` | `on` | `on` |

`RT-PRESETS.md` also contains the full row-by-row table, the estimated quality direction of each preset, and a repeatable measurement procedure for collecting real FPS/VRAM numbers on an RX 6800 XT.

### Validation

- `cargo test -p bogdy-game --lib settings::`, `preset_ps5::`, `highest::` — profile table validation (all rows exist and accept the values, values are distinct, refit/pool bounds, `rt_local_shadows` low in all presets) and PS5/Highest precedence.
- `cargo test -p bogdy-hle --lib settings::rdna2_rt_profile_tests` and `settings::preset_ps5_tests` — profile application where rows are default, shipped `frame_rate=unlimited` handling, explicit row precedence, FPS mode interaction, PS5/Highest ownership, overruled `BOGDY_RT=off`, host tuning/denoiser switch wiring (child process, isolated environment).
- `cargo test -p bogdy-gpu --lib rt::lite_tests` — profile host tuning readback and environment precedence.
- Existing bogdy-gpu tests (`overlay::`, `descriptor::slothold`, `branding::`, `shader_replace::`, `fsr_inputs::`, `fsr_masks::`) still run.
- The Windows CI build compiles the patched engine (`scripts/BUILD_AMD.ps1`) and packages the Core 3 ZIP.

### Limit

No physical RX 6800 XT run was available to measure actual FPS, VRAM or inspect glass/RT shadows under each preset. `PLAY-RT-*.cmd` and the F10/settings.ini rows select the presets, but hardware validation is still required; the environment overrides (`BOGDY_RT_REFIT_EVERY`, `BOGDY_RT_POSITIONS_MB`, `BOGDY_RT_SERIAL_BUILDS`, `BOGDY_TITLE_DENOISERS`) allow A/B testing without editing files.

## Core 2: Glass and tree changes

### Likely causes found in source

- `crates/bogdy-gpu/src/fsr_inputs.rs` documents FidelityFX-SDK #218: FSR 4.1.2 draws a corrupt picture when colour, depth or motion-vector inputs are larger than `renderSize`, showing as incorrect/black spots on transparent and lit surfaces. The engine had `BOGDY_FSR_INPUT_FIT` off by default; on RDNA 2 the corrupted picture was therefore reachable.
- `crates/bogdy-gpu/src/fsr_masks.rs` documents that FSR 4 needs neither the reactive mask nor the transparency/composition mask, while the layer still passed the title's masks by default, which can feed glass artifacts.
- `crates/bogdy-gpu/src/shader_replace.rs` has the 13 `lod-depth` crossfade shaders (PR #403 / #303) that replace the tree/foliage LOD dither `discard` with a depth reject. They were opt-in on RDNA 2; upstream issue #490 names `271a87c54ac648a5` (trees/log piles) and records the visible tree LOD pop with the original programs.

### Code changes

- `crates/bogdy-gpu/src/fsr_inputs.rs`: `BOGDY_FSR_INPUT_FIT` is now on by default with FSR 4 (on any card); `0`/`off`/`false`/`no` disables it.
- `crates/bogdy-gpu/src/fsr_masks.rs`: with FSR 4 and no explicit `BOGDY_AMD_FSR_MASKS` value, neither mask is passed; FSR 3.1 and explicit `on`/`off`/mask variants behave as before.
- `crates/bogdy-gpu/src/shader_replace.rs`: `wanted_added_set` now receives AMD/RDNA3 state. `BOGDY_LOD_DEPTH_REJECT` defaults to `lod-depth` on RDNA 2 AMD when unset; explicit `0` disables it; RDNA 3 keeps `lod-whole` default and accepts explicit `1` for `lod-depth`.

### Limit

The glass fix is based on the engine's own documented FSR 4.1.2 corruption and mask paths; no physical RX 6800 XT run was available to photograph the cups/glasses before and after. Tree LOD is validated by the shader selection tests and upstream reports; visual validation on hardware is still required. Both defaults have an environment switch for A/B testing.

## Root-cause investigation (reported RDNA 2 crash)

- User report #591 / #618: `DXGI_ERROR_DEVICE_REMOVED` (`0x887A0005`), DRED summary says `DXGI_ERROR_DEVICE_HUNG` during an `ExecuteIndirect` compute command while switching to Lucia.
- DRED stopped at command 31 of 114: indirect compute program `a41f0b553a07e79d` (`RTShadowTrace32TemporalHQ_OneOver2RPP_TiledFarOnly`).
- Page fault at `0x5217e0708000`: no live allocation and no recently freed allocation; the view and sampler heaps showed the address past their ends.
- The hang report also logged: `descriptor slots: the last 256 of 2790623 ranges given back, 233 of them at once while submissions ran, 0 held for them (BOGDY_SLOT_HOLD_INFLIGHT)`.
- Source inspection (`crates/bogdy-gpu/src/descriptor/slothold.rs`): a dynamic descriptor slot was returned to the ring as soon as CPU-side lists finished, while GPU submissions could still read it. The existing opt-in fix holds the slot until all submissions in flight at release time finish. The RDNA 2 stable build enables that hold by default on AMD.

### Code change

- `crates/bogdy-gpu/src/descriptor/slothold.rs`
  - `decide(None, amd)` now returns `true` on AMD; `0`/`off`/`false`/`no` disables it; non-AMD stays off.
  - Updated the unit test to cover default-on and explicit off.

### Limit

This addresses the descriptor-lifetime bug shown in the DRED report. It is not a claim that every possible RDNA 2 hang is gone. Physical RX 6800 XT validation is still required; `BOGDY_SLOT_HOLD_INFLIGHT=0` is available for A/B testing.

## UI/theme changes

- `crates/bogdy-gpu/src/overlay/theme.rs`
  - Replaced the dark-red/metal palette with cyberpunk-rdna2 tokens: near-black violet ground, neon magenta accent, electric cyan, hot pink, neon yellow and violet.
  - Kept WCAG AA contrast tests; added no layout or behavioral changes.
- `crates/bogdy-gpu/src/overlay.rs`
  - Default `BOGDY` overlay palette now points at the cyberpunk tokens; updated comments.
- `crates/bogdy-gpu/src/overlay/splash.rs`
  - Start picture byline is `CYBERPUNK-RDNA2`; bar track uses the new theme ground; no change to shader counting, timing, or pipeline stages.
- `crates/bogdy-gpu/src/overlay/scene.rs`
  - Wordmark metadata is `CYBERPUNK-RDNA2`; embedded sprite width is 1020 for the new 1020×80 overlay wordmark.
- `crates/bogdy-gpu/src/overlay/card.rs`, `overlay/perf.rs`
  - Updated tests for the new wordmark; F9 metrics and layout logic untouched.
- `crates/bogdy-gpu/src/branding.rs`
  - Window title: `cyberpunk-rdna2`; product name: `CYBERPUNK-RDNA2`.
- `brand/make_assets.py` + `brand/Orbitron-Bold.ttf`
  - Generates `splash-emblem.png` (1914×1190), `splash-wordmark.png` (height 140), `bogdy-vi-logo-128.rgba` (128×128), `bogdy-vi-wordmark.rgba` (1020×80) and multi-size `bogdy-vi.ico`.
  - Emblem: neon V frame, sunset disc, city skyline with lit windows, palm silhouettes, magenta/cyan glow.
  - Wordmark: Orbitron text with cyan-white-magenta-violet gradient.
  - Orbitron is used under SIL OFL 1.1 (`brand/OFL-Orbitron.txt`).

## Validation

### Automated (GitHub Actions, windows-latest)

- Runs `cargo test -p bogdy-gpu --lib` for the changed modules: all `overlay::` tests (theme, scene, card, perf, splash/art), `descriptor::slothold`, `branding::`, `shader_replace::`, `fsr_inputs::`, `fsr_masks::` and `rt::lite_tests`; plus Core 3 preset tests in `bogdy-game` (`settings::`, `preset_ps5::`, `highest::`) and `bogdy-hle` (`settings::rdna2_rt_profile_tests`, `settings::preset_ps5_tests`).
- The upstream `cargo test -p bogdy-gpu --lib` includes an existing `cardmem` test that assumes the AMD 88% target; on a non-AMD GitHub runner it fails without touching the changed code, so the CI step targets the modules changed here and records the full-suite result separately.
- Builds `victory-amd.exe` with the repository's `scripts/BUILD_AMD.ps1` (amd profile, x86-64-v3). CI sets `CARGO_PROFILE_AMD_LTO=thin` and `CARGO_PROFILE_AMD_CODEGEN_UNITS=16` so the build fits the hosted runner; local release builds keep the upstream fat-LTO profile by running the script without those variables.
- Packages the official 3.1.1 runtime files with the new engine binary and shaders.
- Records SHA-256 for the ZIP and `victory-amd.exe` in `SHA256SUMS.txt`.
- Results are attached to the workflow run and the GitHub release.

**Final CI result for this build:** see the GitHub Actions run and the release page; this report is committed before the build and may be updated after a run.

### Not tested here

- No physical RX 6800 XT / Windows desktop is available in this environment. Actual frame rate, VRAM behaviour, the Lucia transition, RT preset FPS/VRAM numbers, and visual inspection of F9/splash/glass/RT shadows were not run on hardware.
- No test on 8 GB cards or RX 7000.
- The supplied logo was recreated as procedural art; the exact bitmap was not a project file at build time.
- The Core 6 benchmark hardware values, sensor availability, new WPF tabs/animations and live GitHub download were not tested on a physical RX 6800 XT/Windows desktop (see Core 6 Limit above).
- Glass black spots and tree popping were not reproduced on a physical RX 6800 XT in this environment.

## Files modified in upstream source (cumulative)

- `crates/bogdy-game/src/settings.rs`
- `crates/bogdy-game/src/preset_ps5.rs`
- `crates/bogdy-hle/src/settings.rs`
- `crates/bogdy-gpu/src/rt.rs`
- `crates/bogdy-gpu/src/lib.rs`
- `apps/bogdy/src/run.rs` (two targeted edits by `tools/patch-upstream.py`)
- `crates/bogdy-gpu/src/descriptor/slothold.rs`
- `crates/bogdy-gpu/src/branding.rs`
- `crates/bogdy-gpu/src/overlay.rs`
- `crates/bogdy-gpu/src/overlay/theme.rs`
- `crates/bogdy-gpu/src/overlay/splash.rs`
- `crates/bogdy-gpu/src/overlay/scene.rs`
- `crates/bogdy-gpu/src/overlay/card.rs`
- `crates/bogdy-gpu/src/overlay/perf.rs`
- `crates/bogdy-gpu/src/shader_replace.rs`
- `crates/bogdy-gpu/src/fsr_inputs.rs`
- `crates/bogdy-gpu/src/fsr_masks.rs`
- `crates/bogdy-gpu/src/fsr_rdna2.rs`
- `crates/bogdy-gpu/src/hudless.rs` (targeted edits by `tools/patch-upstream.py`)
- `crates/bogdy-gpu/src/fsr.rs` (targeted edits by `tools/patch-upstream.py`)
- `crates/bogdy-gpu/src/dlssfg.rs` (targeted edits by `tools/patch-upstream.py`)
- `crates/bogdy-gpu/src/fsrfg.rs` (targeted edits by `tools/patch-upstream.py`)

Generated at build time: the five `crates/bogdy-gpu/assets/` branding files listed above.
