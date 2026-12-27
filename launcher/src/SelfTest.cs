using System;
using System.Collections.Generic;
using System.IO;
using System.IO.Compression;
using System.Text;
using System.Text.RegularExpressions;

namespace CyberpunkRdna2
{
    public static class SelfTest
    {
        static void Check(bool condition, string message)
        {
            if (!condition) { throw new Exception(message); }
        }

        static void WriteFile(string path, string content)
        {
            string parent = Path.GetDirectoryName(path);
            if (!string.IsNullOrEmpty(parent)) { Directory.CreateDirectory(parent); }
            File.WriteAllText(path, content, new UTF8Encoding(false));
        }

        public static bool Run()
        {
            string originalLocal = Core.LocalAppData;
            string tempBase = Path.Combine(Path.GetTempPath(), "cyberpunk-rdna2-selftest-" + Guid.NewGuid().ToString("N"));
            try
            {
                Core.LocalAppData = tempBase;
                Core.UpdateStatePaths();
                Directory.CreateDirectory(tempBase);
                RunChecks(tempBase);
                Console.WriteLine("cyberpunk-rdna2 launcher self-test OK");
                return true;
            }
            catch (Exception ex)
            {
                Console.Error.WriteLine("SELFTEST FAILED: " + ex.Message);
                return false;
            }
            finally
            {
                Core.LocalAppData = originalLocal;
                Core.UpdateStatePaths();
                Recovery.RemovePath(tempBase);
            }
        }

        static void RunChecks(string tempBase)
        {
            Core.UpdateStatePaths();
            Dictionary<string, string> en = Core.ReadLanguageFile("en");
            Dictionary<string, string> fa = Core.ReadLanguageFile("fa");
            Check(en.Count >= 50, "too few English strings");
            foreach (string k in en.Keys) { Check(fa.ContainsKey(k), "fa.json missing key: " + k); }
            foreach (string k in fa.Keys) { Check(en.ContainsKey(k), "en.json missing key: " + k); }
            Core.LoadLanguage("en");
            Check(Core.T("app_title").IndexOf("cyberpunk-rdna2", StringComparison.Ordinal) >= 0, "app title branding");
            Check(Core.VersionLabel == "Core 12", "version label");

            Check(File.Exists(Core.ThemeSource), "theme ini missing");
            string themeText = File.ReadAllText(Core.ThemeSource, Encoding.UTF8);
            foreach (string needle in new string[] { "name = cyberpunk-rdna2", "logo_image", "banner_image", "background_image", "selection_image", "particles", "particle_area", "particle_count", "animation_fps", "menu_radius", "select_style", "notify_color", "search_color", "toggle_on_color", "slider_fill_left", "badge_new", "footer_top", "desc_color", "crumb_color", "title_bar" })
            {
                Check(themeText.IndexOf(needle, StringComparison.Ordinal) >= 0, "theme missing: " + needle);
            }
            foreach (string asset in new string[] { "logo.png", "icon.ico", "icon.png", "banner.jpg", "background.jpg", "select.png" })
            {
                Check(File.Exists(Path.Combine(Core.AssetDir, asset)), "asset missing: " + asset);
            }

            // start-script overlay checks
            string scriptsRoot = Path.Combine(Core.Root, "scripts");
            string[] scriptNames = new string[] { "PLAY_AMD.ps1", "PREPARE_AMD.ps1", "ENV_AMD.ps1", "START_CHECKS_AMD.ps1" };
            string scriptSet = null;
            foreach (string name in scriptNames)
            {
                string file = Path.Combine(scriptsRoot, name);
                Check(File.Exists(file), "scripts\\" + name + " missing");
                string found = null;
                string[] lines = File.ReadAllLines(file);
                int limit = Math.Min(lines.Length, 80);
                for (int i = 0; i < limit; i++)
                {
                    Match m = Regex.Match(lines[i], "^# VICTORY-SCRIPT-SET: (\\S+)\\s*$");
                    if (m.Success) { found = m.Groups[1].Value; break; }
                }
                Check(found != null, "scripts\\" + name + ": script-set line missing");
                if (scriptSet == null) { scriptSet = found; }
                else { Check(scriptSet == found, "start scripts have mixed script-set versions"); }
            }
            string envText = File.ReadAllText(Path.Combine(scriptsRoot, "ENV_AMD.ps1"), Encoding.UTF8);
            foreach (string needle in new string[] { "function Invoke-BogdyAutoPrepare", "function Get-BogdyPrepareFingerprint", "function Test-BogdyPreparedCache", "function Save-BogdyPreparedCache", "ArgumentList @('prepare')", "auto-prepare.json", "VICTORY_AUTO_PREPARE" })
            {
                Check(envText.IndexOf(needle, StringComparison.Ordinal) >= 0, "ENV_AMD.ps1 missing auto-prepare part: " + needle);
            }
            string playText = File.ReadAllText(Path.Combine(scriptsRoot, "PLAY_AMD.ps1"), Encoding.UTF8);
            foreach (string needle in new string[] { "Invoke-BogdyAutoPrepare", "-Skip:$SkipPreparation", "native shader preparation first" })
            {
                Check(playText.IndexOf(needle, StringComparison.Ordinal) >= 0, "PLAY_AMD.ps1 missing auto-prepare part: " + needle);
            }
            string prepareText = File.ReadAllText(Path.Combine(scriptsRoot, "PREPARE_AMD.ps1"), Encoding.UTF8);
            Check(prepareText.IndexOf("Save-BogdyPreparedCache", StringComparison.Ordinal) >= 0, "PREPARE_AMD.ps1 does not record the prepared marker");

            // game folder detection
            string game = Path.Combine(tempBase, "game");
            Directory.CreateDirectory(game);
            Check(!Core.TestGameFolder(game), "empty folder accepted as game folder");
            WriteFile(Path.Combine(game, "game_scarlett_master.exe"), "stub");
            Check(Core.TestGameFolder(game), "valid game folder rejected");

            // settings ini update / backup / restore
            string dataDir = Path.Combine(Core.LocalAppData, "VIctoryBogdy", "data", "7952987A");
            Directory.CreateDirectory(dataDir);
            string settings = Path.Combine(dataDir, "settings.ini");
            Check(Core.ResolveSettingsPath(Core.LocalAppData) == settings, "settings path resolve");
            WriteFile(settings, "[picture]\r\nupscaler = xess ; keep comment\r\n# keep\r\nresolution = 2560x1440\r\n");
            Dictionary<string, string> updates = new Dictionary<string, string>();
            updates["upscaler"] = "fsr"; updates["ray_tracing"] = "ps5"; updates["motion_blur"] = "off";
            updates["rdna2_quality"] = "auto"; updates["shadow_alpha_shadow_quality"] = "ultra";
            updates["water_reflection_ssr"] = "on"; updates["color_grade"] = "neon";
            string backup = Core.UpdateSettingsFile(settings, updates, Core.BackupDir);
            Check(backup != null && File.Exists(backup), "settings backup not created");
            Dictionary<string, string> vals = Core.ReadIniValues(settings);
            Check(vals["upscaler"] == "fsr", "settings update upscaler");
            Check(vals["ray_tracing"] == "ps5", "settings update ray_tracing");
            Check(vals["resolution"] == "2560x1440", "settings update preserved row");
            Check(vals["rdna2_quality"] == "auto", "settings update rdna2_quality");
            Check(vals["shadow_alpha_shadow_quality"] == "ultra", "settings update shadow alpha");
            Check(vals["water_reflection_ssr"] == "on", "settings update water ssr");
            Check(vals["color_grade"] == "neon", "settings update color_grade");
            Check(File.ReadAllText(settings).IndexOf("# keep", StringComparison.Ordinal) >= 0, "settings comments not preserved");
            Core.RestoreSettingsFile(settings, backup, Core.BackupDir);
            Check(Core.ReadIniValues(settings)["upscaler"] == "xess", "restore failed");

            // setting definitions and presets
            List<SettingDef> defs = Core.SettingDefs();
            HashSet<string> seenKeys = new HashSet<string>();
            Dictionary<string, SettingDef> defsByKey = new Dictionary<string, SettingDef>();
            foreach (SettingDef def in defs)
            {
                Check(en.ContainsKey(def.LabelKey), "missing label key: " + def.LabelKey);
                Check(en.ContainsKey(def.DescKey), "missing desc key: " + def.DescKey);
                Check(!string.IsNullOrWhiteSpace(def.Key), "empty setting key");
                int nonDefault = 0;
                foreach (string choice in def.Choices)
                {
                    if (choice == "default") { continue; }
                    Check(!string.IsNullOrWhiteSpace(choice), "empty choice for " + def.Key);
                    nonDefault++;
                }
                if (def.Section.StartsWith("adv_")) { Check(def.Choices.Length >= 2 && nonDefault >= 1, "advanced row needs choices: " + def.Key); }
                Check(seenKeys.Add(def.Key), "duplicate setting row: " + def.Key);
                defsByKey[def.Key] = def;
            }
            foreach (string section in new string[] { "adv_display", "adv_render", "adv_system" })
            {
                int count = 0;
                foreach (SettingDef def in defs) { if (def.Section == section) { count++; } }
                Check(count >= 1, "no advanced rows for section: " + section);
            }
            foreach (string key in new string[] { "rdna2_quality", "shadow_alpha_shadow_quality", "ped_max_texture_quality", "water_reflection_ssr", "water_reflection_res_x", "tex_lod_scale_buildings", "texture_streaming_quality", "imposter_quality", "resolution", "fps_mode", "texture_preset", "vram_target", "color_grade" })
            {
                Check(seenKeys.Contains(key), "missing setting row: " + key);
            }
            foreach (KeyValuePair<string, PresetDef> kv in Core.Presets())
            {
                foreach (KeyValuePair<string, string> val in kv.Value.Values)
                {
                    SettingDef def;
                    Check(defsByKey.TryGetValue(val.Key, out def), "preset " + kv.Key + " has unknown key " + val.Key);
                    Check(Array.IndexOf(def.Choices, val.Value) >= 0, "preset " + kv.Key + " value not allowed: " + val.Key + "=" + val.Value);
                }
            }

            // theme default behaviour
            string themeRoot = Path.Combine(tempBase, "theme-root");
            string mods = Path.Combine(themeRoot, "mods", "BogdyMenu");
            Directory.CreateDirectory(Path.Combine(mods, "themes"));
            WriteFile(Path.Combine(mods, "themes", "cyberpunk-rdna2.ini"), themeText);
            WriteFile(Path.Combine(mods, "settings.ini"), "language=en-US\r\ntheme_file=bogdy_neon_rosa.ini\r\n");
            Check(Core.InitializeCyberTheme(themeRoot) == "applied", "theme default not applied");
            Check(Core.ReadIniValues(Path.Combine(mods, "settings.ini"))["theme_file"] == "cyberpunk-rdna2.ini", "theme default row");
            Check(Core.InitializeCyberTheme(themeRoot) == "already", "theme default idempotent");
            WriteFile(Path.Combine(mods, "settings.ini"), "theme_file=midnight_gold.ini\r\n");
            Check(Core.InitializeCyberTheme(themeRoot) == "kept", "chosen theme overwritten");
            string legacyRoot = Path.Combine(tempBase, "theme-legacy");
            string legacyMods = Path.Combine(legacyRoot, "mods", "BogdyMunu");
            Directory.CreateDirectory(Path.Combine(legacyMods, "themes"));
            WriteFile(Path.Combine(legacyMods, "themes", "cyberpunk-rdna2.ini"), themeText);
            WriteFile(Path.Combine(legacyMods, "settings.ini"), "theme_file=bogdy_neon_rosa.ini\r\n");
            Check(Core.InitializeCyberTheme(legacyRoot) == "applied", "legacy theme folder fallback");
            string seedRoot = Path.Combine(tempBase, "theme-seed");
            string seedMods = Path.Combine(seedRoot, "mods", "BogdyMenu");
            Directory.CreateDirectory(Path.Combine(seedMods, "themes"));
            WriteFile(Path.Combine(seedMods, "themes", "cyberpunk-rdna2.ini"), themeText);
            Check(Core.InitializeCyberTheme(seedRoot) == "applied", "theme seed without settings.ini");
            Check(Core.ReadIniValues(Path.Combine(seedMods, "settings.ini"))["theme_file"] == "cyberpunk-rdna2.ini", "theme seed row");

            foreach (string k in new string[] { "nav_benchmark", "bench_title", "bench_start", "bench_rec_prefix", "bench_reason_ps5", "rec_backup_title", "rec_scan", "rec_rollback", "upd_check", "upd_download", "bench_scene_label", "bench_runs_label", "bench_batch_format", "bench_compare_scene_mismatch", "upd_install", "rec_auto_title", "rec_auto_info", "rec_auto_interval_3", "rdna2_quality", "desc_rdna2_quality", "upd_files_title", "upd_download_source", "upd_download_launcher", "upd_download_sums", "upd_file_package", "upd_file_source", "upd_file_launcher", "upd_file_sums", "upd_file_line", "upd_file_missing", "log_release_file_verified", "log_release_file_downloaded", "status_shaders_preparing", "status_shaders_ready", "status_shaders_failed", "advanced_title", "advanced_intro", "advanced_filter", "advanced_filter_clear", "adv_cat_display", "adv_cat_render", "adv_cat_system", "advanced_count_format", "maximize" })
            {
                Check(en.ContainsKey(k), "missing ui key: " + k);
            }

            // XAML parses and has the required controls
            string xamlPath = Program.FindXamlPath();
            Check(!string.IsNullOrEmpty(xamlPath), "launcher xaml file missing for self-test");
            System.Windows.Window parsed = null;
            try { parsed = (System.Windows.Window)System.Windows.Markup.XamlReader.Parse(File.ReadAllText(xamlPath, Encoding.UTF8)); }
            catch (Exception ex) { throw new Exception("launcher xaml parse failed: " + ex.Message); }
            Check(parsed != null, "launcher xaml parsed to nothing");
            foreach (string uiName in new string[] { "QualityRows", "UpscaleRows", "UpdDownloadLauncherBtn", "UpdFilesText", "LogBox", "AdvancedPanel", "NavAdvancedBtn", "AdvRows", "AdvFilterBox", "AdvCategoryList", "MaxBtn" })
            {
                Check(parsed.FindName(uiName) != null, "launcher xaml missing control: " + uiName);
            }
            Check(parsed.FindResource("NeonButton") != null, "launcher xaml missing NeonButton style");

            // benchmark CSV stats
            string benchCsv = Path.Combine(tempBase, "bench.frames.csv");
            List<string> csvLines = new List<string>();
            csvLines.Add("frame,t_us,frame_ms,fg,in_world");
            for (int i = 0; i < 5; i++) { csvLines.Add(string.Format(System.Globalization.CultureInfo.InvariantCulture, "pre-{0},{1},5.0,0,0", i, i * 10000)); }
            for (int i = 0; i < 100; i++)
            {
                string ms = i == 99 ? "50.0" : "10.0";
                string fg = i % 2 == 0 ? "1" : "0";
                csvLines.Add(string.Format(System.Globalization.CultureInfo.InvariantCulture, "{0},{1},{2},{3},1", i, 1000000 + i * 10000, ms, fg));
            }
            File.WriteAllText(benchCsv, string.Join("\r\n", csvLines.ToArray()) + "\r\n", Encoding.ASCII);
            Dictionary<string, object> stats = Bench.CsvBenchmarkStats(benchCsv, 1.0, true);
            Check(stats != null, "benchmark stats not computed");
            Check(Core.ToInt(stats["Frames"]) == 100, "benchmark frame count: " + stats["Frames"]);
            Check(Math.Abs(Core.ToDouble(stats["AvgFps"]) - 96.15) <= 0.05, "benchmark avg fps: " + stats["AvgFps"]);
            Check(Math.Abs(Core.ToDouble(stats["Low1Fps"]) - 20.0) <= 0.01, "benchmark 1% low: " + stats["Low1Fps"]);
            Check(Math.Abs(Core.ToDouble(stats["FgShare"]) - 0.5) <= 0.001, "benchmark fg share: " + stats["FgShare"]);
            Dictionary<string, object> shortStats = Bench.CsvBenchmarkStats(benchCsv, 0.5, true);
            Check(shortStats != null && Core.ToInt(shortStats["Frames"]) == 51, "benchmark duration window failed");
            string noWorldCsv = Path.Combine(tempBase, "bench-noworld.frames.csv");
            File.WriteAllText(noWorldCsv, "frame,t_us,frame_ms,fg,in_world\r\n0,0,10.0,0,0\r\n1,10000,10.0,0,0\r\n", Encoding.ASCII);
            Check(Bench.CsvBenchmarkStats(noWorldCsv, 0, true) == null, "benchmark world filter failed");
            Dictionary<string, object> recSlow = Bench.PresetRecommendation(stats, 0, 0, 0);
            Check((string)recSlow["Preset"] != "", "benchmark recommendation missing");
            Dictionary<string, object> hotStats = new Dictionary<string, object>(); hotStats["AvgFps"] = 70.0; hotStats["Low1Fps"] = 50.0;
            Dictionary<string, object> recHot = Bench.PresetRecommendation(hotStats, 0, 86.0, 16384);
            Check((string)recHot["Preset"] == "series-s", "preset recommendation temp threshold");
            Dictionary<string, object> fastStats = new Dictionary<string, object>(); fastStats["AvgFps"] = 100.0; fastStats["Low1Fps"] = 70.0;
            Dictionary<string, object> recFast = Bench.PresetRecommendation(fastStats, 4000.0, 70.0, 16384);
            Check((string)recFast["Preset"] == "ps5-pro", "preset recommendation high end");
            Dictionary<string, object> recNone = Bench.PresetRecommendation(null, 0, 0, 0);
            Check((string)recNone["ReasonKey"] == "bench_reason_no_data", "preset recommendation no data");

            List<Dictionary<string, object>> batchRuns = new List<Dictionary<string, object>>();
            for (int i = 0; i < 3; i++)
            {
                Dictionary<string, object> run = new Dictionary<string, object>();
                run["avg_fps"] = i == 0 ? 80.0 : 90.0;
                run["low1_fps"] = i == 2 ? 60.0 : 70.0;
                run["vram_peak_mb"] = 9000.0;
                run["temp_peak_c"] = 72.0;
                run["power_peak_w"] = 280.0;
                batchRuns.Add(run);
            }
            Dictionary<string, object> batch = Bench.BatchSummary(batchRuns, "city", "selftest-batch", 60.0);
            Check(batch != null && Core.ToInt(batch["runs"]) == 3, "batch summary runs");
            Check(Math.Abs(Core.ToDouble(batch["avg_fps"]) - 86.67) < 0.05, "batch summary avg");
            Check(Math.Abs(Core.ToDouble(batch["worst_low1_fps"]) - 60.0) < 0.01, "batch summary worst low");
            Check(Math.Abs(Core.ToDouble(batch["avg_fps_spread"]) - 10.0) < 0.01, "batch summary spread");
            Check(Math.Abs(Core.ToDouble(batch["consistency_score"]) - 88.5) < 0.2, "batch summary consistency");
            string summaryText = Bench.FormatBatchSummary(batch);
            Check(summaryText.IndexOf("city", StringComparison.OrdinalIgnoreCase) >= 0 || summaryText.Length > 0, "batch summary text");
            Check(Bench.FormatBatchSummary(null) == "", "batch summary null");

            List<Dictionary<string, object>> saveResults = new List<Dictionary<string, object>>();
            Dictionary<string, object> r1 = new Dictionary<string, object>(); r1["id"] = "selftest"; r1["date"] = DateTime.Now.ToString("o"); r1["avg_fps"] = 100.0; r1["low1_fps"] = 80.0;
            saveResults.Add(r1);
            Bench.SaveBenchResults(Core.StateDir, saveResults);
            Bench.SaveBenchBatch(Core.StateDir, batch);
            List<Dictionary<string, object>> r2 = new List<Dictionary<string, object>>();
            Dictionary<string, object> r2r = new Dictionary<string, object>(); r2r["id"] = "selftest2"; r2r["date"] = DateTime.Now.ToString("o"); r2r["scene"] = "driving"; r2r["avg_fps"] = 90.0; r2r["low1_fps"] = 70.0;
            r2.Add(r2r);
            Bench.SaveBenchResults(Core.StateDir, r2);
            List<Dictionary<string, object>> afterSave = Bench.LoadBenchResults(Core.StateDir);
            Check(afterSave.Count == 1 && Core.GetString(afterSave[0], "id", "") == "selftest2", "batch-preserving result save failed");
            Check(Bench.LoadBenchBatches(Core.StateDir).Count == 1, "batch not preserved on result save");
            Check(Bench.SceneKey(r1) == "unlabeled", "scene key unlabeled");
            Check(Bench.SceneKey(r2r) == "driving", "scene key driving");
            List<Dictionary<string, object>> compareList = new List<Dictionary<string, object>>();
            compareList.Add(r1); compareList.Add(r2r);
            string mismatch = Bench.ComparisonText(compareList, 0, 1);
            Check(mismatch.Length > 0, "comparison text empty");
            Check(mismatch.IndexOf(Core.T("bench_cmp_avg"), StringComparison.Ordinal) >= 0, "comparison missing avg row");

            // crash markers and report
            string logsDir = Path.Combine(Core.LocalAppData, "VIctoryBogdy", "amd-preload-v1", "logs");
            Directory.CreateDirectory(logsDir);
            string logPath = Path.Combine(logsDir, "20260101-000000-runtime.log");
            WriteFile(logPath, "line one\r\nDXGI_ERROR_DEVICE_REMOVED 0x887A0005\r\nDRED breadcrumb PageFault\r\n");
            WriteFile(logPath + ".exit.json", "{\"ExitCode\":-2005270523,\"ExitCodeHex\":\"0x887A0005\"}");
            CrashInfo crash = Recovery.FindLatestCrash(logsDir, DateTime.MinValue);
            Check(crash.Detected, "crash not detected");
            Check(crash.Dred, "crash DRED flag");
            Check(crash.Markers.Count > 0, "crash markers empty");
            Check(Recovery.TestCrashExitCode(-2005270523) && !Recovery.TestCrashExitCode(0) && !Recovery.TestCrashExitCode(3221225786), "crash exit code check");
            string report = Recovery.NewCrashReport(crash, Core.StateDir, game, Core.VersionLabel, Core.CurrentSettingsSummary(), "Test GPU");
            Check(report != null && File.Exists(report), "crash report not created");
            Check(File.Exists(Path.ChangeExtension(report, ".json")), "crash report json not created");
            Dictionary<string, object> scan = Recovery.CrashScan(DateTime.MinValue, 1, Core.StateDir, game, Core.VersionLabel);
            Check(scan != null && scan["Report"] != null, "crash scan exit code path");

            // recovery backup and restore
            string bkData = Path.Combine(tempBase, "rec-data");
            string bkCache = Path.Combine(tempBase, "rec-cache");
            string bkDir = Path.Combine(tempBase, "rec-backups");
            WriteFile(Path.Combine(bkData, "7952987A", "settings.ini"), "[picture]\r\nupscaler = fsr\r\n");
            WriteFile(Path.Combine(bkData, "7952987A", "save.dat"), "save");
            WriteFile(Path.Combine(bkCache, "cache.bin"), "cache");
            BackupResult bk = Recovery.NewRecoveryBackup(bkData, bkCache, bkDir, Core.VersionLabel, false);
            Check(Regex.IsMatch(Path.GetFileName(bk.Path), "^recovery-\\d{8}-\\d{6}-\\d{3}\\.zip$"), "manual backup filename");
            Check(bk.DataFiles == 2 && bk.CacheFiles == 1, "backup file counts");
            Check(Recovery.BackupInfo(bk.Path) != null, "backup manifest missing");
            string restoreData = Path.Combine(tempBase, "restore-data");
            string restoreCache = Path.Combine(tempBase, "restore-cache");
            int restored = Recovery.RestoreRecoveryBackup(bk.Path, restoreData, restoreCache);
            Check(restored == 3, "backup restore count: " + restored);
            Check(File.Exists(Path.Combine(restoreData, "7952987A", "save.dat")), "backup restore save missing");
            Check(File.Exists(Path.Combine(restoreCache, "cache.bin")), "backup restore cache missing");

            // healthy snapshot and rollback
            string fakeRoot = Path.Combine(tempBase, "healthy-root");
            WriteFile(Path.Combine(fakeRoot, "victory-amd.exe"), "old-exe");
            WriteFile(Path.Combine(fakeRoot, "build-info.json"), "{\"commit\":\"selftest\"}");
            WriteFile(Path.Combine(fakeRoot, "release-info.json"), "{\"tag\":\"cyberpunk-rdna2-core-12\",\"version\":\"Core 12\"}");
            WriteFile(Path.Combine(fakeRoot, "scripts", "PLAY_AMD.ps1"), "old-script");
            WriteFile(Path.Combine(fakeRoot, "mods", "BogdyMenu", "themes", "cyberpunk-rdna2.ini"), "theme");
            string stateDir = Core.StateDir;
            Recovery.SaveHealthySnapshot(fakeRoot, stateDir, "Core 12");
            Check(Recovery.GetHealthyInfo(stateDir) != null, "healthy info missing");
            WriteFile(Path.Combine(fakeRoot, "victory-amd.exe"), "broken-exe");
            string preRollback = Recovery.RestoreHealthySnapshot(fakeRoot, stateDir);
            Check(File.ReadAllText(Path.Combine(fakeRoot, "victory-amd.exe")) == "old-exe", "healthy rollback exe");
            Check(Directory.Exists(preRollback), "healthy pre-rollback copy missing");

            // update staging / install / rollback / bootstrap
            string pkgSrc = Path.Combine(tempBase, "update-src");
            WriteFile(Path.Combine(pkgSrc, "victory-amd.exe"), "new-exe");
            WriteFile(Path.Combine(pkgSrc, "build-info.json"), "{\"commit\":\"new\"}");
            WriteFile(Path.Combine(pkgSrc, "release-info.json"), "{\"tag\":\"cyberpunk-rdna2-core-8\",\"version\":\"Core 8\"}");
            WriteFile(Path.Combine(pkgSrc, "cyberpunk-rdna2-launcher.xaml"), "<Window/>");
            WriteFile(Path.Combine(pkgSrc, "cyberpunk-rdna2-launcher.exe"), "new-launcher-exe");
            WriteFile(Path.Combine(pkgSrc, "scripts", "PLAY_AMD.ps1"), "new-script");
            WriteFile(Path.Combine(pkgSrc, "scripts", "NEW_SCRIPT.ps1"), "new-extra-script");
            WriteFile(Path.Combine(pkgSrc, "launcher", "lang", "en.json"), "{}");
            WriteFile(Path.Combine(pkgSrc, "mods", "BogdyMenu", "themes", "cyberpunk-rdna2.ini"), "new-theme");
            string badPkg = Path.Combine(tempBase, "update-bad");
            WriteFile(Path.Combine(badPkg, "victory-amd.exe"), "x");
            WriteFile(Path.Combine(badPkg, "build-info.json"), "{}");
            Check(!Recovery.TestUpdateStagingRoot(badPkg), "staging validation accepted missing launcher");
            string updZip = Path.Combine(tempBase, "update-package.zip");
            ZipFile.CreateFromDirectory(pkgSrc, updZip);
            string probeStage = Path.Combine(tempBase, "probe-stage");
            Check(Recovery.TestUpdateStagingRoot(Recovery.ExpandUpdateStagingZip(updZip, probeStage)), "staging validation rejected valid package");
            string updZipSha = Recovery.FileSha256(updZip);
            string updRoot = Path.Combine(tempBase, "update-root");
            WriteFile(Path.Combine(updRoot, "victory-amd.exe"), "old-exe");
            WriteFile(Path.Combine(updRoot, "build-info.json"), "{\"commit\":\"old\"}");
            WriteFile(Path.Combine(updRoot, "scripts", "PLAY_AMD.ps1"), "old-script");
            WriteFile(Path.Combine(updRoot, "mods", "BogdyMenu", "other.ini"), "keep-mod");
            WriteFile(Path.Combine(updRoot, "user-save.txt"), "keep-save");
            string updState = Path.Combine(tempBase, "update-state");
            Recovery.SaveHealthySnapshot(updRoot, updState, "Core 6");
            UpdateInstallResult install = Recovery.InstallUpdateFromZip(updZip, updRoot, updState, "Core 7", "cyberpunk-rdna2-core-8", updZipSha);
            Check(install.Installed.Count >= 4, "update install count");
            Check(File.ReadAllText(Path.Combine(updRoot, "victory-amd.exe")) == "new-exe", "update install exe");
            Check(File.ReadAllText(Path.Combine(updRoot, "build-info.json")) == "{\"commit\":\"new\"}", "update install build-info");
            Check(File.ReadAllText(Path.Combine(updRoot, "release-info.json")) == "{\"tag\":\"cyberpunk-rdna2-core-8\",\"version\":\"Core 8\"}", "update install release-info");
            Check(File.Exists(Path.Combine(updRoot, "cyberpunk-rdna2-launcher.xaml")), "update install launcher xaml");
            Check(File.Exists(Path.Combine(updRoot, "cyberpunk-rdna2-launcher.exe")), "update install launcher exe");
            Check(File.ReadAllText(Path.Combine(updRoot, "scripts", "PLAY_AMD.ps1")) == "new-script", "update install scripts");
            Check(File.Exists(Path.Combine(updRoot, "scripts", "NEW_SCRIPT.ps1")), "update install new script");
            Check(File.ReadAllText(Path.Combine(updRoot, "mods", "BogdyMenu", "other.ini")) == "keep-mod", "update install touched unrelated mod");
            Check(File.ReadAllText(Path.Combine(updRoot, "user-save.txt")) == "keep-save", "update install touched save");
            Check(File.ReadAllText(Path.Combine(install.PreUpdateDir, "victory-amd.exe")) == "old-exe", "pre-update backup exe");
            Check(File.ReadAllText(Path.Combine(install.PreUpdateDir, "scripts", "PLAY_AMD.ps1")) == "old-script", "pre-update backup script");
            Dictionary<string, object> updHealthy = Recovery.GetHealthyInfo(updState);
            Check(updHealthy != null && Core.GetString(updHealthy, "version", "") == "Core 7", "update healthy snapshot not refreshed");
            Check(File.ReadAllText(Path.Combine(updState, "healthy", "files", "victory-amd.exe")) == "old-exe", "updated healthy snapshot content");
            Check(Directory.GetDirectories(Path.Combine(updState, "recovery"), "healthy-old-*").Length >= 1, "old healthy snapshot not kept");
            Check(!Directory.Exists(install.StagingDir), "staging not cleaned after install");
            Check(Recovery.ComparePathHash(Path.Combine(pkgSrc, "victory-amd.exe"), Path.Combine(updRoot, "victory-amd.exe")), "hash compare equal");
            Check(!Recovery.ComparePathHash(Path.Combine(pkgSrc, "victory-amd.exe"), Path.Combine(updRoot, "build-info.json")), "hash compare different");
            bool shaFailed = false;
            try { Recovery.InstallUpdateFromZip(updZip, updRoot, updState, "Core 8", "cyberpunk-rdna2-core-8", new string('0', 64)); }
            catch { shaFailed = true; }
            Check(shaFailed, "update sha mismatch not rejected");
            bool tagFailed = false;
            try { Recovery.InstallUpdateFromZip(updZip, updRoot, updState, "Core 8", "cyberpunk-rdna2-core-99", updZipSha); }
            catch { tagFailed = true; }
            Check(tagFailed, "update tag mismatch not rejected");
            string unsafeZip = Path.Combine(tempBase, "unsafe-update.zip");
            using (ZipArchive uz = ZipFile.Open(unsafeZip, ZipArchiveMode.Create))
            {
                ZipArchiveEntry entry = uz.CreateEntry("../evil.txt");
                using (StreamWriter writer = new StreamWriter(entry.Open(), new UTF8Encoding(false))) { writer.Write("evil"); }
            }
            bool unsafeBlocked = false;
            try { Recovery.ExpandUpdateStagingZip(unsafeZip, Path.Combine(tempBase, "unsafe-stage")); }
            catch { unsafeBlocked = true; }
            Check(unsafeBlocked, "unsafe zip entry accepted");
            string bootRoot = Path.Combine(tempBase, "bootstrap-root");
            string bootState = Path.Combine(tempBase, "bootstrap-state");
            Directory.CreateDirectory(bootRoot);
            UpdateInstallResult bootInstall = Recovery.InstallUpdateFromZip(updZip, bootRoot, bootState, "Core 11", "cyberpunk-rdna2-core-8", updZipSha);
            Check(bootInstall.Installed.Count >= 4, "bootstrap install count");
            Check(File.ReadAllText(Path.Combine(bootRoot, "victory-amd.exe")) == "new-exe", "bootstrap install exe");
            Check(File.Exists(Path.Combine(bootRoot, "cyberpunk-rdna2-launcher.xaml")), "bootstrap install launcher");
            Check(Directory.Exists(bootInstall.PreUpdateDir), "bootstrap pre-update dir");
            string rbRoot = Path.Combine(tempBase, "update-rollback-root");
            WriteFile(Path.Combine(rbRoot, "victory-amd.exe"), "old2-exe");
            WriteFile(Path.Combine(rbRoot, "scripts", "PLAY_AMD.ps1"), "old2-script");
            WriteFile(Path.Combine(rbRoot, "mods"), "mods-is-a-file");
            string rbState = Path.Combine(tempBase, "update-rollback-state");
            bool rbFailed = false;
            string rbErr = "";
            try { Recovery.InstallUpdateFromZip(updZip, rbRoot, rbState, "Core 7", "cyberpunk-rdna2-core-8", updZipSha); }
            catch (Exception ex) { rbFailed = true; rbErr = ex.Message; }
            Check(rbFailed, "update replacement failure not triggered");
            Check(rbErr.IndexOf("rolled back", StringComparison.Ordinal) >= 0, "update rollback message missing: " + rbErr);
            Check(File.ReadAllText(Path.Combine(rbRoot, "victory-amd.exe")) == "old2-exe", "update rollback exe");
            Check(File.ReadAllText(Path.Combine(rbRoot, "scripts", "PLAY_AMD.ps1")) == "old2-script", "update rollback scripts");
            Check(File.ReadAllText(Path.Combine(rbRoot, "mods")) == "mods-is-a-file", "update rollback altered unrelated file");
            Check(!Directory.Exists(Path.Combine(rbRoot, "launcher")), "update rollback left new launcher dir");
            Check(!File.Exists(Path.Combine(rbRoot, "release-info.json")), "update rollback left new release-info");

            // release file selection
            Dictionary<string, object> fakeBest = new Dictionary<string, object>();
            fakeBest["tag_name"] = "cyberpunk-rdna2-core-12";
            fakeBest["assets"] = new object[]
            {
                Asset("cyberpunk-rdna2-v3.1.1-windows-x64-x86-64-v3-core12.zip", 900000, "sha256:aa"),
                Asset("cyberpunk-rdna2-source-v3.1.1-core12.zip", 400000, ""),
                Asset("cyberpunk-rdna2-launcher-standalone-core12.zip", 200000, ""),
                Asset("SHA256SUMS.txt", 100, "")
            };
            List<Dictionary<string, object>> fakeReleases = new List<Dictionary<string, object>>();
            fakeReleases.Add(fakeBest);
            Dictionary<string, Dictionary<string, object>> files = Recovery.GetReleaseFiles(fakeReleases, fakeBest, 12);
            Check(files.ContainsKey("Package") && files.ContainsKey("Source") && files.ContainsKey("Launcher") && files.ContainsKey("Sums"), "release file classification");
            Check(Convert.ToString(files["Package"]["Name"]).Contains("core12"), "release package pick");
            Check(Convert.ToString(files["Package"]["Sha256"]) == "aa", "release digest parse");

            // current release info and tag comparison
            Dictionary<string, string> currentInfo = Recovery.CurrentReleaseInfo(Path.Combine(tempBase, "empty-root"));
            Check(currentInfo["Version"] == "Core 12" && currentInfo["Tag"] == "cyberpunk-rdna2-core-12", "fallback release labels");
            Check(Recovery.CompareReleaseTags("cyberpunk-rdna2-core-12", "cyberpunk-rdna2-core-12") == "current", "tag current");
            Check(Recovery.CompareReleaseTags("cyberpunk-rdna2-core-12", "cyberpunk-rdna2-core-13") == "update", "tag update");
            Check(Recovery.CompareReleaseTags("cyberpunk-rdna2-core-12", "cyberpunk-rdna2-core-11") == "newer", "tag newer");
            Check(Recovery.CompareReleaseTags("cyberpunk-rdna2-core-12", "cyberpunk-rdna2-core-12-hotfix") == "different", "tag different");

            // auto backup interval, config persistence, retention
            Check(Core.NormalizeAutoBackupDays("1") == 1 && Core.NormalizeAutoBackupDays("7") == 7 && Core.NormalizeAutoBackupDays("5") == 3 && Core.NormalizeAutoBackupDays("bad") == 3, "auto backup days normalization");
            LauncherConfig cfg = Core.ReadConfig();
            Check(cfg.AutoBackupDays == 3, "auto backup default config");
            cfg.Language = "en"; cfg.GameDir = "C:\\GameTest"; cfg.AutoBackupDays = 7;
            Core.WriteConfig(cfg);
            LauncherConfig cfgRead = Core.ReadConfig();
            Check(cfgRead.AutoBackupDays == 7 && cfgRead.GameDir == "C:\\GameTest" && cfgRead.Language == "en", "auto backup config persistence");
            DateTime dueNow = DateTime.Now;
            Check(Recovery.AutoBackupDue(null, 1, dueNow), "auto backup due when never run");
            Check(!Recovery.AutoBackupDue(dueNow.AddHours(-20), 1, dueNow), "auto backup due too early 1d");
            Check(Recovery.AutoBackupDue(dueNow.AddHours(-25), 1, dueNow), "auto backup not due after 1d");
            Check(!Recovery.AutoBackupDue(dueNow.AddDays(-2), 3, dueNow), "auto backup due too early 3d");
            Check(Recovery.AutoBackupDue(dueNow.AddDays(-4), 3, dueNow), "auto backup not due after 3d");
            Check(!Recovery.AutoBackupDue(dueNow.AddDays(-6), 7, dueNow), "auto backup due too early 7d");
            Check(Recovery.AutoBackupDue(dueNow.AddDays(-8), 7, dueNow), "auto backup not due after 7d");
            Dictionary<string, object> emptyAuto = Recovery.AutoBackupState(Path.Combine(tempBase, "no-auto-backups"));
            Check(Core.ToInt(emptyAuto["Count"]) == 0 && emptyAuto["LastTime"] == null, "empty auto backup state");
            string autoData = Path.Combine(tempBase, "auto-data");
            string autoCache = Path.Combine(tempBase, "auto-cache");
            string autoBackupDir = Path.Combine(tempBase, "auto-backups");
            WriteFile(Path.Combine(autoData, "7952987A", "settings.ini"), "[picture]\r\nupscaler = fsr\r\n");
            WriteFile(Path.Combine(autoCache, "cache.bin"), "cache");
            List<BackupResult> autoList = new List<BackupResult>();
            for (int i = 0; i < 7; i++)
            {
                BackupResult ab = Recovery.NewRecoveryBackup(autoData, autoCache, autoBackupDir, "Core 10", true);
                Check(Regex.IsMatch(Path.GetFileName(ab.Path), "^recovery-auto-\\d{8}-\\d{6}-\\d{3}\\.zip$"), "auto backup filename");
                autoList.Add(ab);
            }
            BackupResult manual = Recovery.NewRecoveryBackup(autoData, autoCache, autoBackupDir, "Core 10", false);
            Dictionary<string, object> autoInfo = Recovery.BackupInfo(autoList[0].Path);
            Check(autoInfo != null && Core.ToBool(Core.Prop(autoInfo, "auto", false)), "auto backup manifest flag");
            Dictionary<string, object> manualInfo = Recovery.BackupInfo(manual.Path);
            Check(manualInfo != null && !Core.ToBool(Core.Prop(manualInfo, "auto", false)), "manual backup manifest flag");
            for (int i = 0; i < autoList.Count; i++) { File.SetLastWriteTime(autoList[i].Path, DateTime.Now.AddMinutes(-i)); }
            Dictionary<string, object> autoStateBefore = Recovery.AutoBackupState(autoBackupDir);
            Check(Core.ToInt(autoStateBefore["Count"]) == 7 && autoStateBefore["LastTime"] != null, "auto backup state count");
            int autoRemoved = Recovery.RemoveOldAutoBackups(autoBackupDir, 5);
            Check(autoRemoved == 2, "auto backup prune count: " + autoRemoved);
            Dictionary<string, object> autoStateAfter = Recovery.AutoBackupState(autoBackupDir);
            Check(Core.ToInt(autoStateAfter["Count"]) == 5, "auto backup kept count");
            Check(File.Exists(manual.Path), "manual backup removed by retention");
            Check(!File.Exists(autoList[5].Path) && !File.Exists(autoList[6].Path), "old auto backups kept");
            Check(File.Exists(autoList[0].Path), "newest auto backup removed");
        }

        static Dictionary<string, object> Asset(string name, long size, string digest)
        {
            Dictionary<string, object> a = new Dictionary<string, object>();
            a["name"] = name;
            a["size"] = size;
            a["digest"] = digest;
            a["browser_download_url"] = "https://example.invalid/" + name;
            return a;
        }
    }
}
