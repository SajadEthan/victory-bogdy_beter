using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Threading;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Threading;

namespace CyberpunkRdna2
{
    public sealed partial class UiController
    {
        // benchmark state
        int benchDurationIndex = 1;
        int benchSceneIndex = 0;
        int benchRunsIndex = 0;
        List<Dictionary<string, object>> benchResults = new List<Dictionary<string, object>>();
        List<Dictionary<string, object>> benchBatches = new List<Dictionary<string, object>>();
        bool benchSelectionInit = false;
        int benchIndexA = 0;
        int benchIndexB = 0;
        string benchRecPreset = "";
        string benchRecReason = "";
        string benchProgressKey = "bench_status_idle";
        object[] benchProgressArgs = new object[0];
        bool benchActive = false;
        bool benchFinalized = false;
        string benchCsv = "";
        DateTime benchStartedAt;
        double benchPeakVram = 0.0, benchPeakTemp = 0.0, benchPeakPower = 0.0;
        double benchVramSum = 0.0;
        int benchVramSamples = 0;
        string benchVramSource = "N/A", benchTempSource = "N/A", benchPowerSource = "N/A";
        DateTime? benchLastSample = null;
        string benchScene = "";
        int benchRunIndex = 0, benchRunTotal = 0;
        string benchBatchId = "";
        bool benchBatchActive = false;
        string benchBatchScene = "";
        int benchBatchTarget = 0, benchBatchCompleted = 0;
        double benchBatchDuration = 0.0;
        List<Dictionary<string, object>> benchBatchRunResults = new List<Dictionary<string, object>>();
        bool benchBatchPendingNext = false;
        bool benchBatchAutoClosing = false;
        int benchBatchClosingTicks = 0;
        DispatcherTimer benchTimer;
        DispatcherTimer benchCloseTimer;
        DispatcherTimer benchNextTimer;

        // recovery state
        List<string> recBackups = new List<string>();
        int recIndex = 0;
        Dictionary<string, object> lastCrash = null;
        string lastReport = "";

        // updates state
        UpdateReleaseInfo updRelease = null;
        string updStatusKey = "";
        object[] updStatusArgs = new object[0];
        bool updDownloadBusy = false;
        bool updInstallBusy = false;
        bool updDownloadedVerified = false;
        string updDest = "";
        string updDownloadedSha = "";
        string updDownloadExpectedSha = "";
        string updActiveDest = "";
        string updDownloadKind = "package";
        long updAssetSize = 0;
        string updAssetName = "";
        bool updCheckBusy = false;
        bool updChecked = false;
        Thread updThread;
        DownloadOutcome updOutcome = null;
        bool updThreadDone = false;
        long updGotBytes = 0;
        long updTotalBytes = 0;
        DispatcherTimer updTimer;

        void InitBenchmarkState()
        {
            benchDurationIndex = 1;
            benchSceneIndex = 0;
            benchRunsIndex = 0;
            benchProgressKey = "bench_status_idle";
            benchProgressArgs = new object[0];
        }

        void InitUpdatesState()
        {
            updStatusKey = "";
            updStatusArgs = new object[0];
        }

        void BindBenchmarkEvents()
        {
            Button durPrev = C<Button>("BenchDurPrevBtn");
            if (durPrev != null) { durPrev.Click += delegate { benchDurationIndex = (benchDurationIndex - 1 + Core.BenchDurations.Length) % Core.BenchDurations.Length; RefreshBenchmarkUi(); }; }
            Button durNext = C<Button>("BenchDurNextBtn");
            if (durNext != null) { durNext.Click += delegate { benchDurationIndex = (benchDurationIndex + 1) % Core.BenchDurations.Length; RefreshBenchmarkUi(); }; }
            Button scenePrev = C<Button>("BenchScenePrevBtn");
            if (scenePrev != null) { scenePrev.Click += delegate { benchSceneIndex = (benchSceneIndex - 1 + Core.BenchScenes.Length) % Core.BenchScenes.Length; RefreshBenchmarkUi(); }; }
            Button sceneNext = C<Button>("BenchSceneNextBtn");
            if (sceneNext != null) { sceneNext.Click += delegate { benchSceneIndex = (benchSceneIndex + 1) % Core.BenchScenes.Length; RefreshBenchmarkUi(); }; }
            Button runsPrev = C<Button>("BenchRunsPrevBtn");
            if (runsPrev != null) { runsPrev.Click += delegate { benchRunsIndex = (benchRunsIndex - 1 + Core.BenchRunChoices.Length) % Core.BenchRunChoices.Length; RefreshBenchmarkUi(); }; }
            Button runsNext = C<Button>("BenchRunsNextBtn");
            if (runsNext != null) { runsNext.Click += delegate { benchRunsIndex = (benchRunsIndex + 1) % Core.BenchRunChoices.Length; RefreshBenchmarkUi(); }; }
            Button startBtn = C<Button>("BenchStartBtn");
            if (startBtn != null) { startBtn.Click += delegate { StartBenchmark(); }; }
            Button applyRec = C<Button>("BenchApplyRecBtn");
            if (applyRec != null)
            {
                applyRec.Click += delegate
                {
                    if (busy && !benchFinalized) { return; }
                    if (string.IsNullOrEmpty(benchRecPreset) || !presets.ContainsKey(benchRecPreset)) { return; }
                    ApplyPreset(benchRecPreset);
                    RefreshBenchmarkUi();
                    PresetDef preset = presets[benchRecPreset];
                    SetStatus(Core.FormatText(Core.T("bench_status_applied"), Core.T(preset.LabelKey)));
                };
            }
            Button prevA = C<Button>("BenchPrevABtn");
            if (prevA != null) { prevA.Click += delegate { MoveBenchSelection("A", -1); }; }
            Button nextA = C<Button>("BenchNextABtn");
            if (nextA != null) { nextA.Click += delegate { MoveBenchSelection("A", 1); }; }
            Button prevB = C<Button>("BenchPrevBBtn");
            if (prevB != null) { prevB.Click += delegate { MoveBenchSelection("B", -1); }; }
            Button nextB = C<Button>("BenchNextBBtn");
            if (nextB != null) { nextB.Click += delegate { MoveBenchSelection("B", 1); }; }
        }

        void BindRecoveryEvents()
        {
            Button recPrev = C<Button>("RecPrevBtn");
            if (recPrev != null)
            {
                recPrev.Click += delegate
                {
                    if (recBackups.Count > 0) { recIndex = (recIndex - 1 + recBackups.Count) % recBackups.Count; RefreshRecoveryUi(); }
                };
            }
            Button recNext = C<Button>("RecNextBtn");
            if (recNext != null)
            {
                recNext.Click += delegate
                {
                    if (recBackups.Count > 0) { recIndex = (recIndex + 1) % recBackups.Count; RefreshRecoveryUi(); }
                };
            }
            Button createBtn = C<Button>("RecCreateBtn");
            if (createBtn != null) { createBtn.Click += delegate { NewRecoveryBackupUi(); }; }
            Button restoreBtn = C<Button>("RecRestoreBtn");
            if (restoreBtn != null) { restoreBtn.Click += delegate { RestoreRecoveryBackupUi(); }; }
            Button openFolder = C<Button>("RecOpenFolderBtn");
            if (openFolder != null)
            {
                openFolder.Click += delegate
                {
                    try { Core.OpenFolderPath(Path.Combine(Core.StateDir, "recovery", "backups")); }
                    catch (Exception ex)
                    {
                        string m = Core.FormatText(Core.T("status_error"), ex.Message);
                        TextBlock rt = C<TextBlock>("RecStatusText");
                        if (rt != null) { rt.Text = m; }
                        SetStatus(m);
                    }
                };
            }
            Button autoPrev = C<Button>("RecAutoPrevBtn");
            if (autoPrev != null) { autoPrev.Click += delegate { StepAutoBackupInterval(-1); }; }
            Button autoNext = C<Button>("RecAutoNextBtn");
            if (autoNext != null) { autoNext.Click += delegate { StepAutoBackupInterval(1); }; }
            Button scanBtn = C<Button>("RecScanBtn");
            if (scanBtn != null) { scanBtn.Click += delegate { ScanCrashUi(DateTime.MinValue, null, false); }; }
            Button openReport = C<Button>("RecOpenReportBtn");
            if (openReport != null)
            {
                openReport.Click += delegate
                {
                    try { Core.OpenFolderPath(Path.Combine(Core.StateDir, "recovery", "reports")); }
                    catch (Exception ex)
                    {
                        string m = Core.FormatText(Core.T("status_error"), ex.Message);
                        TextBlock rt = C<TextBlock>("RecStatusText");
                        if (rt != null) { rt.Text = m; }
                        SetStatus(m);
                    }
                };
            }
            Button saveHealthy = C<Button>("RecSaveHealthyBtn");
            if (saveHealthy != null) { saveHealthy.Click += delegate { SaveHealthyUi(); }; }
            Button rollback = C<Button>("RecRollbackBtn");
            if (rollback != null) { rollback.Click += delegate { RollbackHealthyUi(); }; }
        }

        void BindUpdateEvents()
        {
            Button checkBtn = C<Button>("UpdCheckBtn");
            if (checkBtn != null) { checkBtn.Click += delegate { CheckUpdates(); }; }
            Button downloadBtn = C<Button>("UpdDownloadBtn");
            if (downloadBtn != null) { downloadBtn.Click += delegate { StartReleaseFileDownload("package"); }; }
            Button sourceBtn = C<Button>("UpdDownloadSourceBtn");
            if (sourceBtn != null) { sourceBtn.Click += delegate { StartReleaseFileDownload("source"); }; }
            Button launcherBtn = C<Button>("UpdDownloadLauncherBtn");
            if (launcherBtn != null) { launcherBtn.Click += delegate { StartReleaseFileDownload("launcher"); }; }
            Button sumsBtn = C<Button>("UpdDownloadSumsBtn");
            if (sumsBtn != null) { sumsBtn.Click += delegate { StartReleaseFileDownload("sums"); }; }
            Button installBtn = C<Button>("UpdInstallBtn");
            if (installBtn != null) { installBtn.Click += delegate { InstallUpdateUi(); }; }
            Button openRelease = C<Button>("UpdOpenReleaseBtn");
            if (openRelease != null)
            {
                openRelease.Click += delegate
                {
                    if (updRelease == null) { SetUpdateStatus("upd_need_check"); return; }
                    try { Process.Start(new ProcessStartInfo(updRelease.HtmlUrl) { UseShellExecute = true }); }
                    catch (Exception ex) { SetUpdateStatus("upd_status_error", ex.Message); }
                };
            }
            Button openFolder = C<Button>("UpdOpenFolderBtn");
            if (openFolder != null)
            {
                openFolder.Click += delegate
                {
                    try { Core.OpenFolderPath(Path.Combine(Core.StateDir, "updates")); }
                    catch (Exception ex) { SetUpdateStatus("upd_status_error", ex.Message); }
                };
            }
        }

        // ---- benchmark ----

        public void SetBenchProgress(string key, params object[] values)
        {
            benchProgressKey = key;
            benchProgressArgs = values ?? new object[0];
            TextBlock progress = C<TextBlock>("BenchProgressText");
            if (progress != null) { progress.Text = Core.FormatText(Core.T(key), benchProgressArgs); }
        }

        string BenchProgressText()
        {
            TextBlock progress = C<TextBlock>("BenchProgressText");
            return progress != null ? (progress.Text ?? "") : "";
        }

        void UpdateBenchMetrics(Dictionary<string, object> result)
        {
            TextBlock avg = C<TextBlock>("BenchAvgText");
            TextBlock low = C<TextBlock>("BenchLowText");
            TextBlock min = C<TextBlock>("BenchMinText");
            TextBlock p99 = C<TextBlock>("BenchP99Text");
            TextBlock vram = C<TextBlock>("BenchVramText");
            TextBlock temp = C<TextBlock>("BenchTempText");
            TextBlock power = C<TextBlock>("BenchPowerText");
            TextBlock frames = C<TextBlock>("BenchFramesText");
            TextBlock detail = C<TextBlock>("BenchDetailText");
            TextBlock sensor = C<TextBlock>("BenchSensorNote");
            TextBlock recText = C<TextBlock>("BenchRecText");
            Button applyRec = C<Button>("BenchApplyRecBtn");
            if (result == null)
            {
                foreach (TextBlock tb in new TextBlock[] { avg, low, min, p99, vram, temp, power, frames })
                {
                    if (tb != null) { tb.Text = "--"; }
                }
                if (detail != null) { detail.Text = ""; }
                if (sensor != null) { sensor.Text = Core.T("bench_sensor_note"); }
                if (recText != null) { recText.Text = Core.T("bench_rec_none"); }
                if (applyRec != null) { applyRec.IsEnabled = false; }
                benchRecPreset = ""; benchRecReason = "";
                return;
            }
            if (avg != null) { avg.Text = Core.FormatBenchValue(Core.Prop(result, "avg_fps", 0), 1, "", true); }
            if (low != null) { low.Text = Core.FormatBenchValue(Core.Prop(result, "low1_fps", 0), 1, "", true); }
            if (min != null) { min.Text = Core.FormatBenchValue(Core.Prop(result, "min_fps", 0), 1, "", true); }
            if (p99 != null) { p99.Text = Core.FormatBenchValue(Core.Prop(result, "p99_ms", 0), 2, " ms", true); }
            if (vram != null) { vram.Text = Core.FormatBenchValue(Core.Prop(result, "vram_peak_mb", 0), 0, " MB", false); }
            if (temp != null) { temp.Text = Core.FormatBenchValue(Core.Prop(result, "temp_peak_c", 0), 1, " C", false); }
            if (power != null) { power.Text = Core.FormatBenchValue(Core.Prop(result, "power_peak_w", 0), 1, " W", false); }
            string frameCount = Convert.ToString(Core.Prop(result, "frames", 0), CultureInfo.InvariantCulture);
            string seconds = Core.FormatInv(Core.Prop(result, "seconds", 0), 1);
            if (frames != null) { frames.Text = Core.FormatText(Core.T("bench_frames_value"), frameCount, seconds); }
            string gpuName = Core.GetString(result, "gpu_name", "Unknown GPU");
            string gpuMem = Core.FormatBenchValue(Core.Prop(result, "gpu_memory_mb", 0), 0, " MB", false);
            string driver = Core.GetString(result, "gpu_driver", "-");
            if (string.IsNullOrEmpty(driver)) { driver = "-"; }
            string fgPct = Core.FormatInv(Core.ToDouble(Core.Prop(result, "fg_share", 0)) * 100.0, 0);
            string currentPreset = Core.GetString(result, "preset_current", "default");
            string recommended = Core.GetString(result, "preset_recommended", "ps5");
            if (string.IsNullOrEmpty(recommended)) { recommended = "ps5"; }
            string recLabel = FormatPresetLabel(recommended);
            if (detail != null)
            {
                detail.Text = Core.FormatText(Core.T("bench_detail_format"), gpuName, gpuMem, driver, fgPct, currentPreset, recLabel);
            }
            string vSrc = Core.GetString(result, "vram_source", "N/A");
            string tSrc = Core.GetString(result, "temp_source", "N/A");
            string pSrc = Core.GetString(result, "power_source", "N/A");
            if (sensor != null)
            {
                sensor.Text = Core.T("bench_sensor_note") + "\n" + Core.FormatText(Core.T("bench_sensor_sources"), vSrc, tSrc, pSrc);
            }
            string reason = Core.GetString(result, "reason_key", "");
            if (string.IsNullOrEmpty(reason)) { reason = "bench_reason_ps5"; }
            benchRecPreset = recommended;
            benchRecReason = reason;
            if (recText != null) { recText.Text = Core.T("bench_rec_prefix") + " " + recLabel + " - " + Core.T(reason); }
            if (applyRec != null) { applyRec.IsEnabled = presets.ContainsKey(recommended) && ((!busy) || benchFinalized); }
        }

        void RefreshBenchBatchUi()
        {
            TextBlock batchText = C<TextBlock>("BenchBatchText");
            if (batchText == null) { return; }
            if (benchBatchActive && benchBatchTarget > 1)
            {
                batchText.Text = Core.FormatText(Core.T("bench_batch_in_progress"), benchBatchCompleted.ToString(CultureInfo.InvariantCulture), benchBatchTarget.ToString(CultureInfo.InvariantCulture), Bench.SceneDisplay(benchBatchScene));
                return;
            }
            List<Dictionary<string, object>> batches = new List<Dictionary<string, object>>();
            try { batches = Bench.LoadBenchBatches(Core.StateDir); } catch { }
            benchBatches = batches;
            if (batches.Count == 0) { batchText.Text = Core.T("bench_batch_none"); return; }
            batchText.Text = Bench.FormatBatchSummary(batches[batches.Count - 1]);
        }

        void MoveBenchSelection(string which, int step)
        {
            int count = benchResults.Count;
            if (count == 0) { return; }
            if (which == "A")
            {
                benchIndexA = (benchIndexA + step + count) % count;
                string scene = Bench.SceneKey(benchResults[benchIndexA]);
                int neighbor = Bench.SceneNeighborIndex(benchResults, benchIndexA, scene, step, benchIndexA);
                if (neighbor >= 0) { benchIndexB = neighbor; }
                else if (benchIndexB == benchIndexA && count > 1) { benchIndexB = (benchIndexA + step + count) % count; }
            }
            else
            {
                string sceneA = Bench.SceneKey(benchResults[benchIndexA]);
                int neighbor = Bench.SceneNeighborIndex(benchResults, benchIndexB, sceneA, step, benchIndexA);
                if (neighbor >= 0) { benchIndexB = neighbor; }
                else if (count > 1)
                {
                    int idx = benchIndexB;
                    int tries = 0;
                    while (tries < count)
                    {
                        idx = (idx + step + count) % count;
                        tries++;
                        if (idx != benchIndexA) { break; }
                    }
                    benchIndexB = idx;
                }
            }
            RefreshBenchmarkUi();
        }

        void RefreshBenchmarkUi()
        {
            if (benchDurationIndex < 0 || benchDurationIndex >= Core.BenchDurations.Length) { benchDurationIndex = 1; }
            TextBlock durText = C<TextBlock>("BenchDurText");
            if (durText != null) { durText.Text = Core.FormatText(Core.T("bench_dur_value"), Core.BenchDurations[benchDurationIndex].ToString(CultureInfo.InvariantCulture)); }
            benchSceneIndex = Math.Max(0, Math.Min(Core.BenchScenes.Length - 1, benchSceneIndex));
            TextBlock sceneText = C<TextBlock>("BenchSceneText");
            if (sceneText != null) { sceneText.Text = Bench.SceneDisplay(Core.BenchScenes[benchSceneIndex]); }
            benchRunsIndex = Math.Max(0, Math.Min(Core.BenchRunChoices.Length - 1, benchRunsIndex));
            TextBlock runsText = C<TextBlock>("BenchRunsText");
            if (runsText != null) { runsText.Text = Core.T(Core.BenchRunChoices[benchRunsIndex] > 1 ? "bench_runs_multi" : "bench_runs_single"); }
            TextBlock progressText = C<TextBlock>("BenchProgressText");
            if (progressText != null) { progressText.Text = Core.FormatText(Core.T(benchProgressKey), benchProgressArgs); }
            benchResults = new List<Dictionary<string, object>>();
            try { benchResults = Bench.LoadBenchResults(Core.StateDir); } catch { benchResults = new List<Dictionary<string, object>>(); }
            if (!benchSelectionInit && benchResults.Count > 0)
            {
                int a, b;
                Bench.InitialIndices(benchResults, out a, out b);
                benchIndexA = a; benchIndexB = b;
                benchSelectionInit = true;
            }
            TextBlock savedCount = C<TextBlock>("BenchSavedCountText");
            TextBlock selAText = C<TextBlock>("BenchSelAText");
            TextBlock selBText = C<TextBlock>("BenchSelBText");
            TextBlock compareText = C<TextBlock>("BenchCompareText");
            if (benchResults.Count == 0)
            {
                benchIndexA = 0; benchIndexB = 0;
                if (savedCount != null) { savedCount.Text = Core.T("bench_saved_none"); }
                if (selAText != null) { selAText.Text = Core.T("bench_none"); }
                if (selBText != null) { selBText.Text = Core.T("bench_none"); }
                if (compareText != null) { compareText.Text = Core.T("bench_compare_same"); }
                UpdateBenchMetrics(null);
                RefreshBenchBatchUi();
                return;
            }
            benchIndexA = Math.Max(0, Math.Min(benchResults.Count - 1, benchIndexA));
            benchIndexB = Math.Max(0, Math.Min(benchResults.Count - 1, benchIndexB));
            if (savedCount != null) { savedCount.Text = Core.FormatText(Core.T("bench_saved_count"), benchResults.Count.ToString(CultureInfo.InvariantCulture), Bench.BenchmarkDir(Core.StateDir)); }
            if (selAText != null) { selAText.Text = Bench.FormatResultLabel(benchResults[benchIndexA], benchIndexA); }
            if (selBText != null) { selBText.Text = Bench.FormatResultLabel(benchResults[benchIndexB], benchIndexB); }
            if (compareText != null) { compareText.Text = Bench.ComparisonText(benchResults, benchIndexA, benchIndexB); }
            UpdateBenchMetrics(benchResults[benchIndexA]);
            RefreshBenchBatchUi();
        }

        bool StartBenchmarkRun(string scene, int runIndex, int runTotal, string batchId)
        {
            string benchDir = Bench.BenchmarkDir(Core.StateDir);
            Directory.CreateDirectory(benchDir);
            string stamp = DateTime.Now.ToString("yyyyMMdd-HHmmss-fff", CultureInfo.InvariantCulture);
            string csv = Path.Combine(benchDir, "bench-" + stamp + ".frames.csv");
            try { if (File.Exists(csv)) { File.Delete(csv); } } catch { }
            benchActive = true;
            benchFinalized = false;
            benchCsv = csv;
            benchStartedAt = DateTime.Now;
            benchPeakVram = 0.0; benchVramSum = 0.0; benchVramSamples = 0; benchVramSource = "N/A";
            benchPeakTemp = 0.0; benchTempSource = "N/A"; benchPeakPower = 0.0; benchPowerSource = "N/A";
            benchLastSample = null;
            benchScene = scene;
            benchRunIndex = runIndex;
            benchRunTotal = runTotal;
            benchBatchId = batchId;
            string oldEnv = Environment.GetEnvironmentVariable("BOGDY_FRAME_CSV");
            Environment.SetEnvironmentVariable("BOGDY_FRAME_CSV", csv);
            try { StartToolProcess("benchmark"); }
            finally
            {
                if (oldEnv == null) { Environment.SetEnvironmentVariable("BOGDY_FRAME_CSV", null); }
                else { Environment.SetEnvironmentVariable("BOGDY_FRAME_CSV", oldEnv); }
            }
            if (activeProcess == null)
            {
                benchActive = false;
                return false;
            }
            if (runTotal > 1)
            {
                SetBenchProgress("bench_status_waiting_world_multi", runIndex.ToString(CultureInfo.InvariantCulture), runTotal.ToString(CultureInfo.InvariantCulture));
                AddLog(Core.FormatText(Core.T("bench_log_started_multi"), runIndex.ToString(CultureInfo.InvariantCulture), runTotal.ToString(CultureInfo.InvariantCulture), csv));
            }
            else
            {
                SetBenchProgress("bench_status_waiting_world");
                AddLog(Core.FormatText(Core.T("bench_log_started"), csv));
            }
            if (benchTimer != null) { benchTimer.Start(); }
            SetStatus(Core.T("status_benchmark_started"));
            RefreshBenchBatchUi();
            return true;
        }

        void StartBenchmark()
        {
            if (busy || activeProcess != null) { SetStatus(Core.T("status_wait")); return; }
            if (!Core.TestGameFolder(Core.GameDir))
            {
                SetStatus(Core.T("status_no_game"));
                AddLog(Core.T("status_no_game"));
                return;
            }
            if (GameProcessesRunning())
            {
                SetStatus(Core.T("status_game_running"));
                AddLog(Core.T("status_game_running"));
                return;
            }
            string scene = Core.BenchScenes[benchSceneIndex];
            int runs = Core.BenchRunChoices[benchRunsIndex];
            if (runs < 1) { runs = 1; }
            if (runs > 1)
            {
                benchBatchActive = true;
                benchBatchId = DateTime.Now.ToString("yyyyMMdd-HHmmss-fff", CultureInfo.InvariantCulture);
                benchBatchScene = scene;
                benchBatchTarget = runs;
                benchBatchCompleted = 0;
                benchBatchRunResults = new List<Dictionary<string, object>>();
                benchBatchDuration = Core.BenchDurations[benchDurationIndex];
                benchBatchPendingNext = false;
                benchBatchAutoClosing = false;
                benchBatchClosingTicks = 0;
            }
            else
            {
                benchBatchActive = false;
                benchBatchId = "";
                benchBatchScene = "";
                benchBatchTarget = 0;
                benchBatchCompleted = 0;
                benchBatchRunResults = new List<Dictionary<string, object>>();
                benchBatchDuration = 0.0;
                benchBatchPendingNext = false;
                benchBatchAutoClosing = false;
                benchBatchClosingTicks = 0;
            }
            bool ok = false;
            try { ok = StartBenchmarkRun(scene, 1, runs, benchBatchId); } catch { ok = false; }
            if (!ok)
            {
                benchBatchActive = false;
                benchBatchPendingNext = false;
                benchBatchAutoClosing = false;
                benchBatchRunResults = new List<Dictionary<string, object>>();
                SetBenchProgress("bench_status_incomplete", Core.T("bench_incomplete_start"));
                RefreshBenchBatchUi();
            }
        }

        void CloseBenchGameForNextRun()
        {
            Process[] procs = Process.GetProcessesByName("victory-amd");
            if (procs.Length == 0) { procs = Process.GetProcessesByName("game_scarlett_master"); }
            if (procs.Length == 0) { return; }
            foreach (Process p in procs)
            {
                try { if (p.MainWindowHandle != IntPtr.Zero) { p.CloseMainWindow(); } } catch { }
            }
            benchBatchAutoClosing = true;
            benchBatchClosingTicks = 0;
            if (benchCloseTimer != null) { benchCloseTimer.Start(); }
        }

        void UpdateBenchCloseTimer()
        {
            if (!benchBatchActive || !benchBatchPendingNext)
            {
                if (benchCloseTimer != null) { benchCloseTimer.Stop(); }
                return;
            }
            benchBatchClosingTicks++;
            Process[] procs = Process.GetProcessesByName("victory-amd");
            if (procs.Length == 0) { procs = Process.GetProcessesByName("game_scarlett_master"); }
            if (procs.Length == 0)
            {
                if (benchCloseTimer != null) { benchCloseTimer.Stop(); }
                return;
            }
            if (benchBatchClosingTicks >= 5)
            {
                foreach (Process p in procs) { try { p.Kill(); } catch { } }
                if (benchCloseTimer != null) { benchCloseTimer.Stop(); }
            }
        }

        void StartBenchNextRunFromBatch()
        {
            if (benchNextTimer != null) { benchNextTimer.Stop(); }
            if (!benchBatchActive || !benchBatchPendingNext) { return; }
            benchBatchPendingNext = false;
            benchBatchAutoClosing = false;
            benchBatchClosingTicks = 0;
            int target = benchBatchTarget;
            int runIndex = benchBatchCompleted + 1;
            string scene = benchBatchScene;
            string batchId = benchBatchId;
            bool ok = false;
            try { ok = StartBenchmarkRun(scene, runIndex, target, batchId); } catch { ok = false; }
            if (!ok)
            {
                benchBatchActive = false;
                benchBatchPendingNext = false;
                benchBatchAutoClosing = false;
                benchBatchRunResults = new List<Dictionary<string, object>>();
                SetBenchProgress("bench_status_incomplete", Core.T("bench_incomplete_start"));
                RefreshBenchmarkUi();
                SetBusy(false);
                if (window.WindowState == WindowState.Minimized)
                {
                    window.WindowState = WindowState.Normal;
                    window.Activate();
                }
            }
        }

        void UpdateBenchmarkTimer()
        {
            if (!benchActive)
            {
                if (benchTimer != null) { benchTimer.Stop(); }
                return;
            }
            DateTime now = DateTime.Now;
            if (!benchLastSample.HasValue || (now - benchLastSample.Value).TotalSeconds >= 3)
            {
                benchLastSample = now;
                try
                {
                    SensorSample sample = Bench.GetSensorSample();
                    if (sample.VramMB.HasValue)
                    {
                        double v = sample.VramMB.Value;
                        if (v > benchPeakVram) { benchPeakVram = v; }
                        benchVramSum += v;
                        benchVramSamples++;
                        benchVramSource = sample.VramSource;
                    }
                    if (sample.TempC.HasValue)
                    {
                        double t = sample.TempC.Value;
                        if (t > benchPeakTemp)
                        {
                            benchPeakTemp = t;
                            benchTempSource = sample.TempSource;
                        }
                    }
                    if (sample.PowerW.HasValue)
                    {
                        double p = sample.PowerW.Value;
                        if (p > benchPeakPower)
                        {
                            benchPeakPower = p;
                            benchPowerSource = sample.PowerSource;
                        }
                    }
                }
                catch { }
            }
            List<FrameRow> rows = new List<FrameRow>();
            try { rows = Bench.ReadFrameCsv(benchCsv); } catch { }
            List<FrameRow> worldRows = new List<FrameRow>();
            foreach (FrameRow r in rows) { if (r.InWorld) { worldRows.Add(r); } }
            if (worldRows.Count == 0)
            {
                if (benchRunTotal > 1) { SetBenchProgress("bench_status_waiting_world_multi", benchRunIndex.ToString(CultureInfo.InvariantCulture), benchRunTotal.ToString(CultureInfo.InvariantCulture)); }
                else { SetBenchProgress("bench_status_waiting_world"); }
                return;
            }
            double startUs = worldRows[0].TUs;
            double lastUs = worldRows[worldRows.Count - 1].TUs;
            double elapsed = (lastUs - startUs) / 1000000.0;
            double duration = Core.BenchDurations[benchDurationIndex];
            if (elapsed >= duration)
            {
                CompleteBenchmark(null);
                return;
            }
            if (benchRunTotal > 1)
            {
                SetBenchProgress("bench_status_running_multi", benchRunIndex.ToString(CultureInfo.InvariantCulture), benchRunTotal.ToString(CultureInfo.InvariantCulture), Core.FormatInv(elapsed, 1), duration.ToString(CultureInfo.InvariantCulture));
            }
            else
            {
                SetBenchProgress("bench_status_running", Core.FormatInv(elapsed, 1), duration.ToString(CultureInfo.InvariantCulture));
            }
        }

        void CompleteBenchmark(object exitCode)
        {
            if (!benchActive || benchFinalized)
            {
                if (benchTimer != null) { benchTimer.Stop(); }
                return;
            }
            benchFinalized = true;
            benchActive = false;
            if (benchTimer != null) { benchTimer.Stop(); }
            double duration = Core.BenchDurations[benchDurationIndex];
            string csv = benchCsv;
            int runTotal = benchRunTotal;
            int runIndex = benchRunIndex;
            if (runTotal <= 0) { runTotal = 1; runIndex = 1; }
            string sceneKey = benchScene;
            bool sceneValid = false;
            foreach (string s in Core.BenchScenes) { if (s == sceneKey) { sceneValid = true; break; } }
            if (!sceneValid) { sceneKey = Core.BenchScenes[benchSceneIndex]; }
            List<FrameRow> allRows = new List<FrameRow>();
            try { allRows = Bench.ReadFrameCsv(csv); } catch { }
            List<FrameRow> worldRows = new List<FrameRow>();
            foreach (FrameRow r in allRows) { if (r.InWorld) { worldRows.Add(r); } }
            Dictionary<string, object> stats = null;
            if (allRows.Count > 0 && worldRows.Count > 0)
            {
                try { stats = Bench.CsvBenchmarkStats(csv, duration, true); } catch { stats = null; }
            }
            if (stats == null)
            {
                string reason;
                if (allRows.Count == 0) { reason = Core.T("bench_incomplete_no_frames"); }
                else if (worldRows.Count == 0) { reason = Core.T("bench_incomplete_no_world"); }
                else { reason = Core.T("bench_incomplete_too_short"); }
                if (runTotal > 1)
                {
                    SetBenchProgress("bench_status_incomplete_multi", runIndex.ToString(CultureInfo.InvariantCulture), runTotal.ToString(CultureInfo.InvariantCulture), reason);
                    benchBatchActive = false;
                    benchBatchPendingNext = false;
                    benchBatchAutoClosing = false;
                    benchBatchRunResults = new List<Dictionary<string, object>>();
                    if (benchCloseTimer != null) { benchCloseTimer.Stop(); }
                    if (benchNextTimer != null) { benchNextTimer.Stop(); }
                }
                else
                {
                    SetBenchProgress("bench_status_incomplete", reason);
                }
                string msg = BenchProgressText();
                AddLog(msg);
                SetStatus(msg);
                RefreshBenchBatchUi();
                if (window.WindowState == WindowState.Minimized)
                {
                    window.WindowState = WindowState.Normal;
                    window.Activate();
                }
                return;
            }
            GpuInfo gpu = Bench.GetGpuInfo();
            string pc = "default";
            try
            {
                Dictionary<string, string> vals = Core.ReadIniValues(Core.SettingsPath);
                if (vals.ContainsKey("ray_tracing") && !string.IsNullOrEmpty(vals["ray_tracing"])) { pc = vals["ray_tracing"]; }
            }
            catch { }
            Dictionary<string, object> rec = Bench.PresetRecommendation(stats, benchPeakVram, benchPeakTemp, gpu.MemoryMB);
            double avgVram = 0.0;
            if (benchVramSamples > 0) { avgVram = Math.Round(benchVramSum / benchVramSamples, 1); }
            Dictionary<string, object> result = new Dictionary<string, object>();
            result["id"] = DateTime.Now.ToString("yyyyMMdd-HHmmss-fff", CultureInfo.InvariantCulture);
            result["date"] = DateTime.Now.ToString("o", CultureInfo.InvariantCulture);
            result["duration_s"] = duration;
            result["avg_fps"] = stats["AvgFps"];
            result["low1_fps"] = stats["Low1Fps"];
            result["low01_fps"] = stats["Low01Fps"];
            result["min_fps"] = stats["MinFps"];
            result["p99_ms"] = stats["P99Ms"];
            result["max_frame_ms"] = stats["MaxFrameMs"];
            result["seconds"] = stats["Seconds"];
            result["frames"] = stats["Frames"];
            result["fg_share"] = stats["FgShare"];
            result["vram_peak_mb"] = Math.Round(benchPeakVram, 1);
            result["vram_avg_mb"] = avgVram;
            result["vram_source"] = benchVramSource;
            result["temp_peak_c"] = Math.Round(benchPeakTemp, 1);
            result["temp_source"] = benchTempSource;
            result["power_peak_w"] = Math.Round(benchPeakPower, 1);
            result["power_source"] = benchPowerSource;
            result["gpu_name"] = gpu.Name;
            result["gpu_driver"] = gpu.Driver;
            result["gpu_memory_mb"] = gpu.MemoryMB;
            result["preset_current"] = pc;
            result["preset_recommended"] = rec["Preset"];
            result["reason_key"] = rec["ReasonKey"];
            result["settings"] = Core.CurrentSettingsSummary();
            result["csv"] = Path.GetFileName(csv);
            result["exit_code"] = exitCode;
            result["scene"] = sceneKey;
            result["batch_id"] = benchBatchId;
            result["run_index"] = runIndex;
            result["run_total"] = runTotal;
            List<Dictionary<string, object>> existing = new List<Dictionary<string, object>>();
            try { existing = Bench.LoadBenchResults(Core.StateDir); } catch { }
            existing.Add(result);
            if (existing.Count > 40) { existing.RemoveRange(0, existing.Count - 40); }
            try
            {
                Bench.SaveBenchResults(Core.StateDir, existing);
                benchSelectionInit = true;
                benchResults = Bench.LoadBenchResults(Core.StateDir);
                int a, b;
                Bench.InitialIndices(benchResults, out a, out b);
                benchIndexA = a; benchIndexB = b;
                string avgText = Core.FormatInv(Core.ToDouble(stats["AvgFps"]), 1);
                string lowText = Core.FormatInv(Core.ToDouble(stats["Low1Fps"]), 1);
                Dictionary<string, object> savedNewest = null;
                if (benchResults.Count > 0) { savedNewest = benchResults[benchResults.Count - 1]; }
                if (runTotal > 1 && benchBatchActive)
                {
                    if (savedNewest != null) { benchBatchRunResults.Add(savedNewest); }
                    benchBatchCompleted++;
                    int done = benchBatchCompleted;
                    int target = benchBatchTarget;
                    if (done < target)
                    {
                        benchBatchPendingNext = true;
                        benchBatchAutoClosing = true;
                        SetBenchProgress("bench_status_run_done_multi", done.ToString(CultureInfo.InvariantCulture), target.ToString(CultureInfo.InvariantCulture), avgText, lowText);
                        AddLog(Core.FormatText(Core.T("bench_log_saved_multi"), done.ToString(CultureInfo.InvariantCulture), target.ToString(CultureInfo.InvariantCulture), Convert.ToString(rec["Preset"]), avgText, lowText));
                        RefreshBenchmarkUi();
                        SetStatus(BenchProgressText());
                        if (activeProcess != null) { CloseBenchGameForNextRun(); }
                        return;
                    }
                    Dictionary<string, object> summary = Bench.BatchSummary(benchBatchRunResults, sceneKey, benchBatchId, duration);
                    if (summary != null)
                    {
                        try { Bench.SaveBenchBatch(Core.StateDir, summary); }
                        catch (Exception ex) { AddLog(Core.FormatText(Core.T("status_error"), ex.Message)); }
                    }
                    string summaryAvg = Core.FormatInv(Core.Prop(summary, "avg_fps", 0), 1);
                    string summaryLow = Core.FormatInv(Core.Prop(summary, "low1_fps", 0), 1);
                    string summaryWorst = Core.FormatInv(Core.Prop(summary, "worst_low1_fps", 0), 1);
                    string summaryScore = Core.FormatInv(Core.Prop(summary, "consistency_score", 0), 1);
                    SetBenchProgress("bench_status_batch_done", target.ToString(CultureInfo.InvariantCulture), summaryAvg, summaryLow, summaryWorst, summaryScore);
                    AddLog(Core.FormatText(Core.T("bench_log_batch_saved"), target.ToString(CultureInfo.InvariantCulture), Bench.SceneDisplay(sceneKey), summaryAvg, summaryLow, summaryWorst, summaryScore));
                    benchBatchActive = false;
                    benchBatchPendingNext = false;
                    benchBatchAutoClosing = false;
                    benchBatchRunResults = new List<Dictionary<string, object>>();
                    if (benchCloseTimer != null) { benchCloseTimer.Stop(); }
                }
                else
                {
                    SetBenchProgress("bench_status_done", avgText, lowText);
                    AddLog(Core.FormatText(Core.T("bench_log_saved"), Convert.ToString(rec["Preset"]), avgText, lowText));
                }
                RefreshBenchmarkUi();
                SetStatus(BenchProgressText());
            }
            catch (Exception ex)
            {
                if (benchBatchActive)
                {
                    benchBatchActive = false;
                    benchBatchPendingNext = false;
                    benchBatchAutoClosing = false;
                    benchBatchRunResults = new List<Dictionary<string, object>>();
                    if (benchCloseTimer != null) { benchCloseTimer.Stop(); }
                    if (benchNextTimer != null) { benchNextTimer.Stop(); }
                }
                SetBenchProgress("bench_status_incomplete", ex.Message);
                AddLog(BenchProgressText());
                SetStatus(BenchProgressText());
                RefreshBenchBatchUi();
            }
            if (window.WindowState == WindowState.Minimized)
            {
                window.WindowState = WindowState.Normal;
                window.Activate();
            }
        }

        // ---- recovery ----

        void RefreshRecoveryUi()
        {
            TextBlock backupInfo = C<TextBlock>("RecBackupInfo");
            if (backupInfo != null) { backupInfo.Text = Core.FormatText(Core.T("rec_backup_info"), Recovery.DataDirectory(Core.LocalAppData), Recovery.CacheDirectory(Core.LocalAppData)); }
            TextBlock crashInfo = C<TextBlock>("RecCrashInfo");
            if (crashInfo != null) { crashInfo.Text = Core.FormatText(Core.T("rec_crash_info"), Recovery.LogsDirectory(Core.LocalAppData)); }
            string backupRoot = Path.Combine(Core.StateDir, "recovery", "backups");
            recBackups = new List<string>();
            try
            {
                if (Directory.Exists(backupRoot))
                {
                    List<FileInfo> files = new List<FileInfo>();
                    foreach (string f in Directory.GetFiles(backupRoot, "recovery-*.zip")) { files.Add(new FileInfo(f)); }
                    files.Sort(delegate(FileInfo a, FileInfo b) { return b.LastWriteTime.CompareTo(a.LastWriteTime); });
                    foreach (FileInfo fi in files) { recBackups.Add(fi.FullName); }
                }
            }
            catch { }
            TextBlock nameText = C<TextBlock>("RecNameText");
            TextBlock detailsText = C<TextBlock>("RecBackupDetails");
            Button restoreBtn = C<Button>("RecRestoreBtn");
            if (recBackups.Count == 0)
            {
                recIndex = 0;
                if (nameText != null) { nameText.Text = Core.T("no_backups"); }
                if (detailsText != null) { detailsText.Text = Core.T("rec_no_backups"); }
                if (restoreBtn != null) { restoreBtn.IsEnabled = false; }
            }
            else
            {
                if (recIndex >= recBackups.Count) { recIndex = 0; }
                if (recIndex < 0) { recIndex = recBackups.Count - 1; }
                string file = recBackups[recIndex];
                FileInfo fi = new FileInfo(file);
                if (nameText != null) { nameText.Text = Path.GetFileName(file); }
                Dictionary<string, object> info = Recovery.BackupInfo(file);
                string size = Core.FormatInv(fi.Length / (1024.0 * 1024.0), 2);
                if (detailsText != null)
                {
                    if (info != null)
                    {
                        detailsText.Text = Core.FormatText(Core.T("rec_backup_details"), Core.FormatShortDate(Core.GetString(info, "created", "")), Core.GetString(info, "version", "-"), Convert.ToString(Core.Prop(info, "data_files", 0), CultureInfo.InvariantCulture), Convert.ToString(Core.Prop(info, "cache_files", 0), CultureInfo.InvariantCulture), size, fi.Name);
                    }
                    else
                    {
                        detailsText.Text = Core.T("rec_backup_no_manifest") + "\n" + Core.FormatText(Core.T("rec_backup_details_short"), size, fi.Name);
                    }
                }
                if (restoreBtn != null) { restoreBtn.IsEnabled = !busy; }
            }
            TextBlock crashDetails = C<TextBlock>("RecCrashDetails");
            if (crashDetails != null)
            {
                if (lastCrash != null && !string.IsNullOrEmpty(lastReport))
                {
                    List<string> details = new List<string>();
                    details.Add(Core.FormatText(Core.T("rec_crash_report"), lastReport));
                    CrashInfo ci = lastCrash.ContainsKey("Crash") ? lastCrash["Crash"] as CrashInfo : null;
                    if (ci != null)
                    {
                        if (ci.ExitCode.HasValue) { details.Add(Core.T("rec_crash_exit") + " " + ci.ExitCode.Value.ToString(CultureInfo.InvariantCulture) + " " + ci.ExitHex); }
                        if (!string.IsNullOrEmpty(ci.LogPath)) { details.Add(Core.T("rec_crash_log") + " " + ci.LogPath); }
                        foreach (string m in ci.Markers) { if (!string.IsNullOrEmpty(m)) { details.Add("  - " + m); } }
                    }
                    crashDetails.Text = string.Join("\n", details.ToArray());
                }
                else
                {
                    crashDetails.Text = Core.T("rec_crash_none");
                }
            }
            TextBlock healthyInfo = C<TextBlock>("RecHealthyInfo");
            Button rollbackBtn = C<Button>("RecRollbackBtn");
            Dictionary<string, object> healthy = null;
            try { healthy = Recovery.GetHealthyInfo(Core.StateDir); } catch { }
            if (healthy != null)
            {
                if (healthyInfo != null)
                {
                    healthyInfo.Text = Core.FormatText(Core.T("rec_healthy_info"), Core.GetString(healthy, "version", "-"), Core.FormatShortDate(Core.GetString(healthy, "created", "")), Convert.ToString(Core.Prop(healthy, "copied", 0), CultureInfo.InvariantCulture));
                }
                if (rollbackBtn != null) { rollbackBtn.IsEnabled = !busy; }
            }
            else
            {
                if (healthyInfo != null) { healthyInfo.Text = Core.T("rec_healthy_none"); }
                if (rollbackBtn != null) { rollbackBtn.IsEnabled = false; }
            }
            int autoDays = Core.NormalizeAutoBackupDays(Core.Config.AutoBackupDays);
            TextBlock autoText = C<TextBlock>("RecAutoText");
            if (autoText != null) { autoText.Text = Core.T("rec_auto_interval_" + autoDays.ToString(CultureInfo.InvariantCulture)); }
            Dictionary<string, object> autoState = Recovery.AutoBackupState(backupRoot);
            string lastAutoText = Core.T("rec_auto_never");
            if (autoState["LastTime"] is DateTime) { lastAutoText = ((DateTime)autoState["LastTime"]).ToString("yyyy-MM-dd HH:mm", CultureInfo.InvariantCulture); }
            TextBlock autoInfo = C<TextBlock>("RecAutoInfoText");
            if (autoInfo != null)
            {
                autoInfo.Text = Core.FormatText(Core.T("rec_auto_info"), lastAutoText, Convert.ToString(Core.Prop(autoState, "Count", 0), CultureInfo.InvariantCulture), "5");
            }
            Button autoPrev = C<Button>("RecAutoPrevBtn");
            Button autoNext = C<Button>("RecAutoNextBtn");
            Button createBtn = C<Button>("RecCreateBtn");
            Button scanBtn = C<Button>("RecScanBtn");
            Button openReportBtn = C<Button>("RecOpenReportBtn");
            Button saveHealthyBtn = C<Button>("RecSaveHealthyBtn");
            if (autoPrev != null) { autoPrev.IsEnabled = !busy; }
            if (autoNext != null) { autoNext.IsEnabled = !busy; }
            if (createBtn != null) { createBtn.IsEnabled = !busy; }
            if (scanBtn != null) { scanBtn.IsEnabled = !busy; }
            if (openReportBtn != null) { openReportBtn.IsEnabled = true; }
            if (saveHealthyBtn != null) { saveHealthyBtn.IsEnabled = !busy; }
        }

        void StepAutoBackupInterval(int step)
        {
            int[] choices = new int[] { 1, 3, 7 };
            int cur = Core.NormalizeAutoBackupDays(Core.Config.AutoBackupDays);
            int idx = Array.IndexOf(choices, cur);
            if (idx < 0) { idx = 1; }
            idx = (idx + step + choices.Length) % choices.Length;
            int newDays = choices[idx];
            Core.Config.AutoBackupDays = newDays;
            try { Core.WriteConfig(Core.Config); } catch { }
            string msg = Core.FormatText(Core.T("rec_auto_saved"), Core.T("rec_auto_interval_" + newDays.ToString(CultureInfo.InvariantCulture)));
            TextBlock recStatus = C<TextBlock>("RecStatusText");
            if (recStatus != null) { recStatus.Text = msg; }
            AddLog(msg);
            SetStatus(msg);
            RefreshRecoveryUi();
        }

        void NewRecoveryBackupUi()
        {
            try
            {
                BackupResult res = Recovery.NewRecoveryBackup(Recovery.DataDirectory(Core.LocalAppData), Recovery.CacheDirectory(Core.LocalAppData), Path.Combine(Core.StateDir, "recovery", "backups"), Core.VersionLabel, false);
                recIndex = 0;
                RefreshRecoveryUi();
                string msg = Core.FormatText(Core.T("rec_backup_created"), Path.GetFileName(res.Path), res.DataFiles.ToString(CultureInfo.InvariantCulture), res.CacheFiles.ToString(CultureInfo.InvariantCulture));
                TextBlock recStatus = C<TextBlock>("RecStatusText");
                if (recStatus != null) { recStatus.Text = msg; }
                AddLog(msg);
                SetStatus(msg);
            }
            catch (Exception ex)
            {
                string msg = Core.FormatText(Core.T("status_error"), ex.Message);
                TextBlock recStatus = C<TextBlock>("RecStatusText");
                if (recStatus != null) { recStatus.Text = msg; }
                AddLog(msg);
                SetStatus(msg);
            }
        }

        void RestoreRecoveryBackupUi()
        {
            if (recBackups.Count == 0)
            {
                TextBlock recStatus = C<TextBlock>("RecStatusText");
                if (recStatus != null) { recStatus.Text = Core.T("rec_no_backups"); }
                SetStatus(Core.T("rec_no_backups"));
                return;
            }
            string chosen = recBackups[recIndex];
            try
            {
                int restored = Recovery.RestoreRecoveryBackup(chosen, Recovery.DataDirectory(Core.LocalAppData), Recovery.CacheDirectory(Core.LocalAppData));
                string msg = Core.FormatText(Core.T("rec_backup_restored"), Path.GetFileName(chosen), restored.ToString(CultureInfo.InvariantCulture));
                TextBlock recStatus = C<TextBlock>("RecStatusText");
                if (recStatus != null) { recStatus.Text = msg; }
                AddLog(msg);
                LoadUiFromSettings();
                RefreshBackups();
                RefreshRecoveryUi();
                SetStatus(msg);
            }
            catch (Exception ex)
            {
                string msg = Core.FormatText(Core.T("status_error"), ex.Message);
                TextBlock recStatus = C<TextBlock>("RecStatusText");
                if (recStatus != null) { recStatus.Text = msg; }
                AddLog(msg);
                SetStatus(msg);
            }
        }

        Dictionary<string, object> ScanCrashUi(DateTime since, long? exitCode, bool silent)
        {
            try
            {
                Dictionary<string, object> found = Recovery.CrashScan(since, exitCode, Core.StateDir, Core.GameDir, Core.VersionLabel);
                TextBlock recStatus = C<TextBlock>("RecStatusText");
                if (found != null)
                {
                    lastCrash = found;
                    lastReport = Convert.ToString(found["Report"]);
                    string msg = Core.FormatText(Core.T("status_crash_report"), lastReport);
                    if (recStatus != null) { recStatus.Text = msg; }
                    AddLog(Core.FormatText(Core.T("log_crash_report"), lastReport));
                    if (!silent) { SetStatus(msg); }
                }
                else if (!silent)
                {
                    if (recStatus != null) { recStatus.Text = Core.T("rec_crash_none"); }
                    SetStatus(Core.T("rec_crash_none"));
                }
                RefreshRecoveryUi();
                return found;
            }
            catch (Exception ex)
            {
                if (!silent)
                {
                    string msg = Core.FormatText(Core.T("status_error"), ex.Message);
                    TextBlock recStatus = C<TextBlock>("RecStatusText");
                    if (recStatus != null) { recStatus.Text = msg; }
                    AddLog(msg);
                    SetStatus(msg);
                }
                return null;
            }
        }

        void SaveHealthyUi()
        {
            try
            {
                Dictionary<string, object> manifest = Recovery.SaveHealthySnapshot(Core.Root, Core.StateDir, Core.VersionLabel);
                string msg = Core.FormatText(Core.T("rec_healthy_saved"), Convert.ToString(Core.Prop(manifest, "copied", 0), CultureInfo.InvariantCulture), Core.VersionLabel);
                TextBlock recStatus = C<TextBlock>("RecStatusText");
                if (recStatus != null) { recStatus.Text = msg; }
                AddLog(msg);
                SetStatus(msg);
                RefreshRecoveryUi();
            }
            catch (Exception ex)
            {
                string msg = Core.FormatText(Core.T("status_error"), ex.Message);
                TextBlock recStatus = C<TextBlock>("RecStatusText");
                if (recStatus != null) { recStatus.Text = msg; }
                AddLog(msg);
                SetStatus(msg);
            }
        }

        void RollbackHealthyUi()
        {
            try
            {
                string pre = Recovery.RestoreHealthySnapshot(Core.Root, Core.StateDir);
                string msg = Core.FormatText(Core.T("rec_healthy_rolled"), pre);
                TextBlock recStatus = C<TextBlock>("RecStatusText");
                if (recStatus != null) { recStatus.Text = msg; }
                AddLog(msg);
                try { LoadUiFromSettings(); } catch { }
                RefreshBackups();
                RefreshRecoveryUi();
                SetStatus(msg);
            }
            catch (Exception ex)
            {
                string msg = Core.FormatText(Core.T("status_error"), ex.Message);
                TextBlock recStatus = C<TextBlock>("RecStatusText");
                if (recStatus != null) { recStatus.Text = msg; }
                AddLog(msg);
                SetStatus(msg);
            }
        }

        // ---- updates ----

        void SetUpdateStatus(string key, params object[] values)
        {
            updStatusKey = key ?? "";
            updStatusArgs = values ?? new object[0];
            TextBlock status = C<TextBlock>("UpdStatusText");
            if (status != null)
            {
                if (string.IsNullOrEmpty(updStatusKey)) { status.Text = ""; }
                else { status.Text = Core.FormatText(Core.T(updStatusKey), updStatusArgs); }
            }
        }

        void RefreshUpdateUi()
        {
            Dictionary<string, string> cur = Recovery.CurrentReleaseInfo(Core.Root);
            TextBlock repoText = C<TextBlock>("UpdRepoText");
            if (repoText != null) { repoText.Text = Core.FormatText(Core.T("upd_repo_text"), Core.GitHubRepo); }
            string commit = string.IsNullOrEmpty(cur["Commit"]) ? "-" : cur["Commit"];
            string zip = string.IsNullOrEmpty(cur["Zip"]) ? "-" : cur["Zip"];
            string sha = string.IsNullOrEmpty(cur["Sha256"]) ? "-" : cur["Sha256"];
            TextBlock currentText = C<TextBlock>("UpdCurrentText");
            if (currentText != null) { currentText.Text = Core.FormatText(Core.T("upd_current_format"), cur["Version"], cur["Tag"], commit, zip, sha); }
            TextBlock statusText = C<TextBlock>("UpdStatusText");
            if (statusText != null)
            {
                if (!string.IsNullOrEmpty(updStatusKey)) { statusText.Text = Core.FormatText(Core.T(updStatusKey), updStatusArgs); }
                else { statusText.Text = ""; }
            }
            TextBlock latestText = C<TextBlock>("UpdLatestText");
            TextBlock filesText = C<TextBlock>("UpdFilesText");
            if (updRelease != null)
            {
                string assetName = string.IsNullOrEmpty(updRelease.AssetName) ? "-" : updRelease.AssetName;
                string sizeText = "-";
                if (updRelease.AssetSize > 0) { sizeText = Core.FormatInv(updRelease.AssetSize / (1024.0 * 1024.0), 2); }
                string shaText = string.IsNullOrEmpty(updRelease.Sha256) ? "-" : updRelease.Sha256;
                if (latestText != null)
                {
                    latestText.Text = Core.FormatText(Core.T("upd_latest_format"), updRelease.Tag, updRelease.Name, Core.FormatShortDate(updRelease.Published), assetName, sizeText, shaText, updRelease.HtmlUrl);
                }
                List<string> fileLines = new List<string>();
                string[][] pairs = new string[][]
                {
                    new string[] { "Package", "upd_file_package" },
                    new string[] { "Source", "upd_file_source" },
                    new string[] { "Launcher", "upd_file_launcher" },
                    new string[] { "Sums", "upd_file_sums" }
                };
                foreach (string[] pair in pairs)
                {
                    if (updRelease.Files.ContainsKey(pair[0]))
                    {
                        Dictionary<string, object> f = updRelease.Files[pair[0]];
                        string fileSize = "-";
                        long sz = Core.ToInt64(f["Size"]);
                        if (sz > 0) { fileSize = Core.FormatInv(sz / (1024.0 * 1024.0), 2); }
                        fileLines.Add(Core.FormatText(Core.T("upd_file_line"), Core.T(pair[1]), Convert.ToString(f["Name"]), fileSize));
                    }
                }
                if (filesText != null) { filesText.Text = fileLines.Count > 0 ? string.Join("\n", fileLines.ToArray()) : Core.T("upd_files_none"); }
            }
            else
            {
                if (latestText != null) { latestText.Text = Core.T("upd_latest_unknown"); }
                if (filesText != null) { filesText.Text = Core.T("upd_files_unknown"); }
            }
            if (!updDownloadBusy && !updInstallBusy)
            {
                TextBlock progress = C<TextBlock>("UpdProgressText");
                if (progress != null) { progress.Text = ""; }
            }
            bool busyAny = updDownloadBusy || updInstallBusy;
            bool verified = updDownloadedVerified && !string.IsNullOrWhiteSpace(updDest) && File.Exists(updDest);
            Button checkBtn = C<Button>("UpdCheckBtn");
            Button openReleaseBtn = C<Button>("UpdOpenReleaseBtn");
            Button downloadBtn = C<Button>("UpdDownloadBtn");
            Button sourceBtn = C<Button>("UpdDownloadSourceBtn");
            Button launcherBtn = C<Button>("UpdDownloadLauncherBtn");
            Button sumsBtn = C<Button>("UpdDownloadSumsBtn");
            Button openFolderBtn = C<Button>("UpdOpenFolderBtn");
            Button installBtn = C<Button>("UpdInstallBtn");
            if (checkBtn != null) { checkBtn.IsEnabled = !busyAny && !updCheckBusy; }
            if (openReleaseBtn != null) { openReleaseBtn.IsEnabled = updRelease != null && !updInstallBusy; }
            if (downloadBtn != null) { downloadBtn.IsEnabled = !busyAny && updRelease != null && !string.IsNullOrEmpty(updRelease.AssetUrl); }
            if (sourceBtn != null) { sourceBtn.IsEnabled = !busyAny && updRelease != null && updRelease.Files.ContainsKey("Source"); }
            if (launcherBtn != null) { launcherBtn.IsEnabled = !busyAny && updRelease != null && updRelease.Files.ContainsKey("Launcher"); }
            if (sumsBtn != null) { sumsBtn.IsEnabled = !busyAny && updRelease != null && updRelease.Files.ContainsKey("Sums"); }
            if (openFolderBtn != null) { openFolderBtn.IsEnabled = !busyAny; }
            if (installBtn != null) { installBtn.IsEnabled = verified && !busyAny; }
        }

        void CheckUpdates()
        {
            if (updCheckBusy) { return; }
            updCheckBusy = true;
            string currentTag = Recovery.CurrentReleaseInfo(Core.Root)["Tag"];
            SetUpdateStatus("upd_status_checking");
            RefreshUpdateUi();
            Thread t = new Thread(delegate()
            {
                string error;
                List<Dictionary<string, object>> releases = Updates.FetchReleases(out error);
                window.Dispatcher.Invoke(new Action(delegate()
                {
                    updCheckBusy = false;
                    updChecked = true;
                    if (!string.IsNullOrEmpty(error))
                    {
                        SetUpdateStatus("upd_status_error", error);
                        RefreshUpdateUi();
                        return;
                    }
                    Dictionary<string, object> best;
                    int bestNum;
                    if (!Updates.SelectBestRelease(releases, out best, out bestNum))
                    {
                        updRelease = null;
                        SetUpdateStatus("upd_status_no_release", Core.GitHubRepo);
                        RefreshUpdateUi();
                        return;
                    }
                    updRelease = Updates.BuildReleaseInfo(releases, best, bestNum, currentTag);
                    string tag = updRelease.Tag;
                    string relation = updRelease.Relation;
                    if (relation == "update") { SetUpdateStatus("upd_status_available", tag, currentTag); }
                    else if (relation == "newer") { SetUpdateStatus("upd_status_newer", currentTag, tag); }
                    else if (relation == "different") { SetUpdateStatus("upd_status_different", tag, currentTag); }
                    else { SetUpdateStatus("upd_status_latest", tag); }
                    AddLog(Core.FormatText(Core.T("log_update_check"), tag));
                    RefreshUpdateUi();
                }));
            });
            t.IsBackground = true;
            t.Start();
        }

        void StartReleaseFileDownload(string kind)
        {
            if (updDownloadBusy) { return; }
            if (updRelease == null) { SetUpdateStatus("upd_need_check"); return; }
            Dictionary<string, object> entry = null;
            if (kind == "package")
            {
                if (string.IsNullOrEmpty(updRelease.AssetUrl)) { SetUpdateStatus("upd_need_check"); return; }
                entry = new Dictionary<string, object>();
                entry["Name"] = updRelease.AssetName;
                entry["Size"] = updRelease.AssetSize;
                entry["Url"] = updRelease.AssetUrl;
                entry["Sha256"] = updRelease.Sha256;
            }
            else
            {
                if (updRelease.Files.ContainsKey(kind)) { entry = updRelease.Files[kind]; }
                if (entry == null || string.IsNullOrEmpty(Convert.ToString(entry["Url"])))
                {
                    string key = "";
                    if (kind == "package") { key = "upd_file_package"; }
                    else if (kind == "source") { key = "upd_file_source"; }
                    else if (kind == "launcher") { key = "upd_file_launcher"; }
                    else if (kind == "sums") { key = "upd_file_sums"; }
                    SetUpdateStatus("upd_file_missing", Core.T(key));
                    return;
                }
            }
            string destDir = Path.Combine(Core.StateDir, "updates");
            Directory.CreateDirectory(destDir);
            string assetName = Path.GetFileName(Convert.ToString(entry["Name"]));
            if (string.IsNullOrEmpty(assetName)) { SetUpdateStatus("upd_need_check"); return; }
            string dest = Path.Combine(destDir, assetName);
            try { if (File.Exists(dest)) { File.Delete(dest); } } catch { }
            string url = Convert.ToString(entry["Url"]);
            string sha = Convert.ToString(Core.Prop(entry, "Sha256", ""));
            string sumsUrl = updRelease.SumsUrl;
            updActiveDest = dest;
            updDownloadKind = kind;
            updAssetSize = Core.ToInt64(Core.Prop(entry, "Size", 0));
            updAssetName = assetName;
            if (kind == "package")
            {
                updDest = dest;
                updDownloadedVerified = false;
                updDownloadedSha = "";
                updDownloadExpectedSha = "";
            }
            updDownloadBusy = true;
            updThreadDone = false;
            updOutcome = null;
            updGotBytes = 0;
            updTotalBytes = updAssetSize;
            updThread = new Thread(delegate()
            {
                DownloadOutcome outcome = Updates.DownloadFile(url, dest, sha, sumsUrl, assetName, delegate(long got, long total)
                {
                    updGotBytes = got;
                    if (total > 0) { updTotalBytes = total; }
                });
                updOutcome = outcome;
                updThreadDone = true;
            });
            updThread.IsBackground = true;
            updThread.Start();
            if (updTimer != null) { updTimer.Start(); }
            RefreshUpdateUi();
            SetUpdateStatus("upd_downloading", assetName, "0", "0.0", Core.FormatInv(updAssetSize / (1024.0 * 1024.0), 1));
            TextBlock progress = C<TextBlock>("UpdProgressText");
            if (progress != null) { progress.Text = Core.FormatText(Core.T("upd_downloading"), assetName, "0", "0.0", Core.FormatInv(updAssetSize / (1024.0 * 1024.0), 1)); }
        }

        void UpdateUpdateDownload()
        {
            if (updThread == null)
            {
                if (updTimer != null) { updTimer.Stop(); }
                return;
            }
            long got = updGotBytes;
            try { if (!string.IsNullOrEmpty(updActiveDest) && File.Exists(updActiveDest)) { got = new FileInfo(updActiveDest).Length; } } catch { }
            long size = updTotalBytes > 0 ? updTotalBytes : updAssetSize;
            string sizeMb = Core.FormatInv(size / (1024.0 * 1024.0), 1);
            TextBlock progress = C<TextBlock>("UpdProgressText");
            if (!updThreadDone)
            {
                double pct = 0.0;
                if (size > 0) { pct = Math.Min(99.0, got * 100.0 / size); }
                if (progress != null) { progress.Text = Core.FormatText(Core.T("upd_downloading"), updAssetName, Core.FormatInv(pct, 0), Core.FormatInv(got / (1024.0 * 1024.0), 1), sizeMb); }
                return;
            }
            updThread = null;
            if (updTimer != null) { updTimer.Stop(); }
            updDownloadBusy = false;
            string kind = updDownloadKind;
            DownloadOutcome outcome = updOutcome;
            string destName = Path.GetFileName(updActiveDest);
            if (outcome == null || !outcome.Ok)
            {
                string err = outcome != null && !string.IsNullOrEmpty(outcome.Error) ? outcome.Error : Core.T("upd_download_unknown_error");
                if (kind == "package")
                {
                    updDownloadedVerified = false;
                    updDownloadedSha = "";
                    updDownloadExpectedSha = "";
                }
                SetUpdateStatus("upd_download_failed", err);
                AddLog(Core.FormatText(Core.T("log_update_failed"), err));
                RefreshUpdateUi();
                if (progress != null) { progress.Text = Core.FormatText(Core.T("upd_download_failed"), err); }
                return;
            }
            string actual = outcome.Actual ?? "";
            string expected = outcome.Expected ?? "";
            if (!string.IsNullOrEmpty(expected))
            {
                if (actual == expected)
                {
                    if (kind == "package")
                    {
                        updDownloadedVerified = true;
                        updDownloadedSha = actual;
                        updDownloadExpectedSha = expected;
                        AddLog(Core.FormatText(Core.T("log_update_verified"), destName, actual));
                    }
                    else
                    {
                        AddLog(Core.FormatText(Core.T("log_release_file_verified"), destName, actual));
                    }
                    SetUpdateStatus("upd_download_done", destName);
                }
                else
                {
                    if (kind == "package")
                    {
                        updDownloadedVerified = false;
                        updDownloadedSha = actual;
                        updDownloadExpectedSha = expected;
                    }
                    SetUpdateStatus("upd_download_mismatch", destName, actual, expected);
                    AddLog(Core.FormatText(Core.T("log_update_failed"), "sha256 mismatch"));
                }
            }
            else
            {
                if (kind == "package")
                {
                    updDownloadedVerified = false;
                    updDownloadedSha = actual;
                    updDownloadExpectedSha = "";
                    AddLog(Core.FormatText(Core.T("log_update_downloaded"), destName));
                }
                else
                {
                    AddLog(Core.FormatText(Core.T("log_release_file_downloaded"), destName));
                }
                SetUpdateStatus("upd_download_done_unverified", destName);
            }
            RefreshUpdateUi();
            if (progress != null) { progress.Text = Core.FormatText(Core.T(updStatusKey), updStatusArgs); }
        }

        void StartUpdatedLauncher()
        {
            string exe = Path.Combine(Core.Root, "cyberpunk-rdna2-launcher.exe");
            if (File.Exists(exe))
            {
                Process.Start(new ProcessStartInfo(exe) { WorkingDirectory = Core.Root, UseShellExecute = true });
                return;
            }
            string scriptPath = Path.Combine(Core.Root, "cyberpunk-rdna2-launcher.ps1");
            if (!File.Exists(scriptPath)) { throw new Exception("Updated launcher is missing."); }
            string ps = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Windows), "System32", "WindowsPowerShell", "v1.0", "powershell.exe");
            if (!File.Exists(ps)) { ps = "powershell.exe"; }
            string args = "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File \"" + scriptPath + "\" -Root \"" + Core.Root + "\"";
            ProcessStartInfo psi = new ProcessStartInfo(ps, args);
            psi.WorkingDirectory = Core.Root;
            psi.UseShellExecute = false;
            psi.CreateNoWindow = true;
            Process.Start(psi);
        }

        void InstallUpdateUi()
        {
            if (updInstallBusy) { return; }
            if (!updDownloadedVerified || string.IsNullOrWhiteSpace(updDest) || !File.Exists(updDest))
            {
                SetUpdateStatus("upd_install_need_download");
                return;
            }
            if (busy || activeProcess != null)
            {
                SetUpdateStatus("upd_install_busy");
                return;
            }
            if (GameProcessesRunning())
            {
                SetUpdateStatus("upd_install_busy");
                return;
            }
            updInstallBusy = true;
            RefreshUpdateUi();
            SetUpdateStatus("upd_installing");
            TextBlock progress = C<TextBlock>("UpdProgressText");
            if (progress != null) { progress.Text = Core.T("upd_installing"); }
            Dictionary<string, string> cur = Recovery.CurrentReleaseInfo(Core.Root);
            string expectedTag = updRelease != null ? updRelease.Tag : "";
            try
            {
                UpdateInstallResult res = Recovery.InstallUpdateFromZip(updDest, Core.Root, Core.StateDir, cur["Version"], expectedTag, updDownloadExpectedSha);
                AddLog(Core.FormatText(Core.T("log_update_installed"), expectedTag, res.PreUpdateDir));
                SetUpdateStatus("upd_install_done", expectedTag);
                RefreshUpdateUi();
                if (progress != null) { progress.Text = Core.FormatText(Core.T("upd_install_done"), expectedTag); }
                try
                {
                    StartUpdatedLauncher();
                    updInstallBusy = false;
                    window.Close();
                    return;
                }
                catch (Exception ex)
                {
                    updInstallBusy = false;
                    SetUpdateStatus("upd_install_restart_failed", ex.Message);
                    AddLog(Core.FormatText(Core.T("log_update_install_failed"), ex.Message));
                    RefreshUpdateUi();
                    if (progress != null) { progress.Text = Core.FormatText(Core.T("upd_install_restart_failed"), ex.Message); }
                    return;
                }
            }
            catch (Exception ex)
            {
                updInstallBusy = false;
                string err = ex.Message;
                SetUpdateStatus("upd_install_failed", err);
                AddLog(Core.FormatText(Core.T("log_update_install_failed"), err));
                RefreshUpdateUi();
                if (progress != null) { progress.Text = Core.FormatText(Core.T("upd_install_failed"), err); }
            }
        }
    }
}
