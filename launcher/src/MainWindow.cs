using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Threading;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Media.Imaging;
using System.Windows.Threading;
using Ellipse = System.Windows.Shapes.Ellipse;
using Polygon = System.Windows.Shapes.Polygon;
using Rectangle = System.Windows.Shapes.Rectangle;
using Line = System.Windows.Shapes.Line;
using Shape = System.Windows.Shapes.Shape;

namespace CyberpunkRdna2
{
    public sealed partial class UiController
    {
        readonly Window window;
        readonly List<KeyValuePair<FrameworkElement, string>> textItems = new List<KeyValuePair<FrameworkElement, string>>();
        readonly Dictionary<string, TextBlock> uiValueBlocks = new Dictionary<string, TextBlock>();
        readonly Dictionary<string, TextBlock[]> rowLabels = new Dictionary<string, TextBlock[]>();
        readonly Dictionary<string, string> uiValues = new Dictionary<string, string>();
        readonly Dictionary<string, SettingDef> defsByKey = new Dictionary<string, SettingDef>();
        readonly Dictionary<string, List<KeyValuePair<string, string>>> presets = Core.Presets();
        readonly List<SettingDef> allDefs = Core.SettingDefs();
        readonly List<SettingDef> advDefs = new List<SettingDef>();
        readonly List<Border> advRowBorders = new List<Border>();
        readonly List<Button> busyControls = new List<Button>();
        readonly Dictionary<string, string> advCategoryKeys = new Dictionary<string, string>();
        List<Button> navButtons = new List<Button>();

        List<string> backups = new List<string>();
        int backupIndex = 0;
        bool busy = false;
        bool statusDirty = false;
        string logText = "";
        string activePanel = "main";
        int advCategoryIndex = 0;
        bool loaded = false;

        Process activeProcess;
        string activeMode = "";
        DateTime activeStartedAt;
        bool autoMinimized = false;
        readonly Queue<string> processQueue = new Queue<string>();
        DispatcherTimer procTimer;
        DispatcherTimer animTimer;
        DispatcherTimer startupTimer;
        Process maintenanceProc;
        bool maintenanceStarted = false;

        // background animation
        int animTick = 0;
        Ellipse sunGlow;
        Ellipse ringA;
        Ellipse ringB;
        Polygon hexShape;
        readonly List<Dictionary<string, object>> shards = new List<Dictionary<string, object>>();
        readonly List<Dictionary<string, object>> particles = new List<Dictionary<string, object>>();
        readonly List<Rectangle> scanLines = new List<Rectangle>();
        readonly List<Line> gridLines = new List<Line>();

        public UiController(Window w)
        {
            window = w;
            BuildController();
        }

        T C<T>(string name) where T : class
        {
            return window.FindName(name) as T;
        }

        Brush HexBrush(string hex)
        {
            BrushConverter conv = new BrushConverter();
            return (Brush)conv.ConvertFromString(hex);
        }

        void AddText(FrameworkElement ctrl, string key)
        {
            if (ctrl != null) { textItems.Add(new KeyValuePair<FrameworkElement, string>(ctrl, key)); }
        }

        void SetStatus(string text)
        {
            TextBlock tb = C<TextBlock>("StatusText");
            if (tb != null) { tb.Text = text ?? ""; }
        }

        void AddLog(string text)
        {
            if (string.IsNullOrEmpty(text)) { return; }
            string[] lines = text.Replace("\r", "").Split('\n');
            StringBuilder sb = new StringBuilder(logText);
            foreach (string raw in lines)
            {
                string line = raw;
                if (line.Trim().Length == 0) { continue; }
                string stamp = DateTime.Now.ToString("HH:mm:ss", CultureInfo.InvariantCulture);
                sb.Append("[" + stamp + "] " + line + "\r\n");
                Core.AppendLog(line);
            }
            logText = sb.ToString();
            if (logText.Length > 24000) { logText = logText.Substring(logText.Length - 24000); }
            TextBox logBox = C<TextBox>("LogBox");
            if (logBox != null) { logBox.Text = logText; logBox.ScrollToEnd(); }
        }

        void BuildController()
        {
            foreach (SettingDef def in allDefs) { defsByKey[def.Key] = def; }

            AddText(C<TextBlock>("HeaderBrand"), "brand_title");
            AddText(C<TextBlock>("HeaderHint"), "brand_hint");
            AddText(C<TextBlock>("ThemeBadge"), "f10_theme_badge");
            AddText(C<TextBlock>("GameSectionTitle"), "game_section");
            AddText(C<TextBlock>("GameFolderLabel"), "game_folder_label");
            AddText(C<Button>("DetectBtn"), "detect");
            AddText(C<Button>("BrowseBtn"), "browse");
            AddText(C<TextBlock>("PresetsSectionTitle"), "presets_section");
            AddText(C<Button>("PresetSeriesSBtn"), "preset_series_s");
            AddText(C<TextBlock>("PresetSeriesSDesc"), "preset_series_s_desc");
            AddText(C<Button>("PresetPS5Btn"), "preset_ps5");
            AddText(C<TextBlock>("PresetPS5Desc"), "preset_ps5_desc");
            AddText(C<Button>("PresetPS5ProBtn"), "preset_ps5_pro");
            AddText(C<TextBlock>("PresetPS5ProDesc"), "preset_ps5_pro_desc");
            AddText(C<TextBlock>("BackupsLabel"), "backups_label");
            AddText(C<Button>("BackupBtn"), "backup");
            AddText(C<Button>("RestoreBtn"), "restore");
            AddText(C<Button>("ApplyBtn"), "apply_settings");
            AddText(C<Button>("PrepareBtn"), "prepare_cache");
            AddText(C<Button>("RunBtn"), "run_game");
            AddText(C<TextBlock>("UpscaleSectionTitle"), "upscale_section");
            AddText(C<TextBlock>("QualitySectionTitle"), "quality_section");
            AddText(C<TextBlock>("LogTitle"), "status_section");
            AddText(C<Button>("NavMainBtn"), "nav_main");
            AddText(C<Button>("NavAdvancedBtn"), "nav_advanced");
            AddText(C<Button>("NavBenchBtn"), "nav_benchmark");
            AddText(C<Button>("NavRecoveryBtn"), "nav_recovery");
            AddText(C<Button>("NavUpdateBtn"), "nav_update");
            AddText(C<TextBlock>("NavHintRight"), "nav_hint_right");
            AddText(C<TextBlock>("AdvTitle"), "advanced_title");
            AddText(C<TextBlock>("AdvIntro"), "advanced_intro");
            AddText(C<TextBlock>("AdvFilterLabel"), "advanced_filter");
            AddText(C<Button>("AdvFilterClearBtn"), "advanced_filter_clear");
            AddText(C<TextBlock>("BenchTitle"), "bench_title");
            AddText(C<TextBlock>("BenchIntro"), "bench_intro");
            AddText(C<TextBlock>("BenchSceneLabel"), "bench_scene_label");
            AddText(C<TextBlock>("BenchRunsLabel"), "bench_runs_label");
            AddText(C<Button>("BenchStartBtn"), "bench_start");
            AddText(C<TextBlock>("BenchRecTitle"), "bench_rec_title");
            AddText(C<Button>("BenchApplyRecBtn"), "bench_apply_rec");
            AddText(C<TextBlock>("BenchSavedTitle"), "bench_saved_title");
            AddText(C<TextBlock>("BenchSelALabel"), "bench_sel_a");
            AddText(C<TextBlock>("BenchSelBLabel"), "bench_sel_b");
            AddText(C<TextBlock>("BenchMetricsTitle"), "bench_metrics_title");
            AddText(C<TextBlock>("BenchAvgLabel"), "bench_metric_avg");
            AddText(C<TextBlock>("BenchLowLabel"), "bench_metric_low1");
            AddText(C<TextBlock>("BenchMinLabel"), "bench_metric_min");
            AddText(C<TextBlock>("BenchP99Label"), "bench_metric_p99");
            AddText(C<TextBlock>("BenchVramLabel"), "bench_metric_vram");
            AddText(C<TextBlock>("BenchTempLabel"), "bench_metric_temp");
            AddText(C<TextBlock>("BenchPowerLabel"), "bench_metric_power");
            AddText(C<TextBlock>("BenchFramesLabel"), "bench_metric_frames");
            AddText(C<TextBlock>("BenchBatchTitle"), "bench_batch_title");
            AddText(C<TextBlock>("BenchSensorNote"), "bench_sensor_note");
            AddText(C<TextBlock>("RecBackupTitle"), "rec_backup_title");
            AddText(C<TextBlock>("RecBackupInfo"), "rec_backup_info");
            AddText(C<Button>("RecCreateBtn"), "rec_create");
            AddText(C<Button>("RecRestoreBtn"), "rec_restore_selected");
            AddText(C<Button>("RecOpenFolderBtn"), "rec_open_folder");
            AddText(C<TextBlock>("RecAutoTitle"), "rec_auto_title");
            AddText(C<TextBlock>("RecAutoLabel"), "rec_auto_label");
            AddText(C<TextBlock>("RecCrashTitle"), "rec_crash_title");
            AddText(C<TextBlock>("RecCrashInfo"), "rec_crash_info");
            AddText(C<Button>("RecScanBtn"), "rec_scan");
            AddText(C<Button>("RecOpenReportBtn"), "rec_open_report");
            AddText(C<TextBlock>("RecHealthyTitle"), "rec_healthy_title");
            AddText(C<Button>("RecSaveHealthyBtn"), "rec_save_healthy");
            AddText(C<Button>("RecRollbackBtn"), "rec_rollback");
            AddText(C<TextBlock>("RecHealthyNote"), "rec_healthy_note");
            AddText(C<TextBlock>("UpdTitle"), "upd_title");
            AddText(C<TextBlock>("UpdRepoText"), "upd_repo_text");
            AddText(C<TextBlock>("UpdCurrentTitle"), "upd_current_title");
            AddText(C<Button>("UpdCheckBtn"), "upd_check");
            AddText(C<Button>("UpdOpenReleaseBtn"), "upd_open_release");
            AddText(C<Button>("UpdDownloadBtn"), "upd_download");
            AddText(C<TextBlock>("UpdLatestTitle"), "upd_latest_title");
            AddText(C<TextBlock>("UpdFilesTitle"), "upd_files_title");
            AddText(C<Button>("UpdDownloadSourceBtn"), "upd_download_source");
            AddText(C<Button>("UpdDownloadLauncherBtn"), "upd_download_launcher");
            AddText(C<Button>("UpdDownloadSumsBtn"), "upd_download_sums");
            AddText(C<Button>("UpdInstallBtn"), "upd_install");
            AddText(C<Button>("UpdOpenFolderBtn"), "upd_open_folder");

            foreach (Button b in new Button[] { C<Button>("ApplyBtn"), C<Button>("PrepareBtn"), C<Button>("RunBtn"), C<Button>("BackupBtn"), C<Button>("RestoreBtn"), C<Button>("DetectBtn"), C<Button>("BrowseBtn"),
                C<Button>("PresetSeriesSBtn"), C<Button>("PresetPS5Btn"), C<Button>("PresetPS5ProBtn"), C<Button>("BackupPrevBtn"), C<Button>("BackupNextBtn"),
                C<Button>("BenchStartBtn"), C<Button>("BenchDurPrevBtn"), C<Button>("BenchDurNextBtn"), C<Button>("BenchScenePrevBtn"), C<Button>("BenchSceneNextBtn"),
                C<Button>("BenchRunsPrevBtn"), C<Button>("BenchRunsNextBtn"), C<Button>("BenchPrevABtn"), C<Button>("BenchNextABtn"), C<Button>("BenchPrevBBtn"), C<Button>("BenchNextBBtn"),
                C<Button>("RecCreateBtn"), C<Button>("RecRestoreBtn"), C<Button>("RecPrevBtn"), C<Button>("RecNextBtn"), C<Button>("RecAutoPrevBtn"), C<Button>("RecAutoNextBtn"), C<Button>("RecScanBtn"), C<Button>("RecSaveHealthyBtn"), C<Button>("RecRollbackBtn") })
            {
                if (b != null) { busyControls.Add(b); }
            }
            navButtons = new List<Button>(new Button[] { C<Button>("NavMainBtn"), C<Button>("NavAdvancedBtn"), C<Button>("NavBenchBtn"), C<Button>("NavRecoveryBtn"), C<Button>("NavUpdateBtn") });

            StackPanel upscaleRows = C<StackPanel>("UpscaleRows");
            StackPanel qualityRows = C<StackPanel>("QualityRows");
            StackPanel advRows = C<StackPanel>("AdvRows");
            foreach (SettingDef def in allDefs)
            {
                if (def.Section == "upscale") { if (upscaleRows != null) { upscaleRows.Children.Add(NewSettingRow(def)); } }
                else if (def.Section == "quality") { if (qualityRows != null) { qualityRows.Children.Add(NewSettingRow(def)); } }
                else if (def.Section.StartsWith("adv_"))
                {
                    Border row = NewSettingRow(def);
                    advDefs.Add(def);
                    advRowBorders.Add(row);
                    if (advRows != null) { advRows.Children.Add(row); }
                }
            }
            advCategoryKeys["adv_display"] = "adv_cat_display";
            advCategoryKeys["adv_render"] = "adv_cat_render";
            advCategoryKeys["adv_system"] = "adv_cat_system";

            InitBenchmarkState();
            InitUpdatesState();

            if (window != null)
            {
                window.Title = Core.T("app_title");
                window.Loaded += OnWindowLoaded;
                window.Closing += OnWindowClosing;
                window.Closed += delegate { Core.AppendLog("startup: window-closed"); };
                window.SizeChanged += delegate
                {
                    if (animTimer != null) { animTimer.Stop(); animTimer.Start(); }
                };
                window.MouseLeftButtonUp += delegate { try { window.Activate(); } catch { } };
                BindEvents();
                InitializeBackground();
                InitializeTimers();
                Core.AppendLog("startup: initialize-ui-done");
            }
        }

        void BindEvents()
        {
            Button minBtn = C<Button>("MinBtn");
            if (minBtn != null) { minBtn.Content = Core.T("minimize"); minBtn.Click += delegate { window.WindowState = WindowState.Minimized; }; }
            Button maxBtn = C<Button>("MaxBtn");
            if (maxBtn != null)
            {
                maxBtn.Click += delegate
                {
                    window.WindowState = window.WindowState == WindowState.Maximized ? WindowState.Normal : WindowState.Maximized;
                };
            }
            Button closeBtn = C<Button>("CloseBtn");
            if (closeBtn != null) { closeBtn.Content = Core.T("close"); closeBtn.Click += delegate { window.Close(); }; }
            Border titleBrand = C<Border>("TitleBrandPanel");
            StackPanel brandPanel = C<StackPanel>("TitleBrandPanel");            if (brandPanel != null)
            {
                brandPanel.MouseLeftButtonDown += delegate(object s, MouseButtonEventArgs e)
                {
                    try
                    {
                        if (e.ClickCount == 2)
                        {
                            window.WindowState = window.WindowState == WindowState.Maximized ? WindowState.Normal : WindowState.Maximized;
                        }
                        else { window.DragMove(); }
                    }
                    catch { }
                };
            }
            Button langEn = C<Button>("LangEnBtn");
            if (langEn != null) { langEn.Click += delegate { UpdateLanguage("en"); }; }
            Button langFa = C<Button>("LangFaBtn");
            if (langFa != null) { langFa.Click += delegate { UpdateLanguage("fa"); }; }
            Button navMain = C<Button>("NavMainBtn");
            if (navMain != null) { navMain.Click += delegate { SetPanel("main"); }; }
            Button navAdv = C<Button>("NavAdvancedBtn");
            if (navAdv != null) { navAdv.Click += delegate { SetPanel("advanced"); }; }
            Button navBench = C<Button>("NavBenchBtn");
            if (navBench != null) { navBench.Click += delegate { SetPanel("benchmark"); }; }
            Button navRec = C<Button>("NavRecoveryBtn");
            if (navRec != null) { navRec.Click += delegate { SetPanel("recovery"); }; }
            Button navUpd = C<Button>("NavUpdateBtn");
            if (navUpd != null) { navUpd.Click += delegate { SetPanel("update"); }; }
            System.Windows.Controls.ListBox advCat = C<System.Windows.Controls.ListBox>("AdvCategoryList");
            if (advCat != null)
            {
                advCat.SelectionChanged += delegate { advCategoryIndex = Math.Max(0, advCat.SelectedIndex); UpdateAdvCategory(); };
            }
            TextBox advFilter = C<TextBox>("AdvFilterBox");
            if (advFilter != null) { advFilter.TextChanged += delegate { UpdateAdvCategory(); }; }
            Button advClear = C<Button>("AdvFilterClearBtn");
            if (advClear != null)
            {
                advClear.Click += delegate
                {
                    if (advFilter != null) { advFilter.Clear(); advFilter.Focus(); }
                    UpdateAdvCategory();
                };
            }
            Button detect = C<Button>("DetectBtn");
            if (detect != null)
            {
                detect.Click += delegate
                {
                    string found = Core.FindGameFolder(Core.Root, "");
                    if (!string.IsNullOrEmpty(found)) { SaveGameDir(found); }
                    else { SetStatus(Core.T("status_no_game")); AddLog(Core.T("status_no_game")); }
                };
            }
            Button browse = C<Button>("BrowseBtn");
            if (browse != null)
            {
                browse.Click += delegate
                {
                    using (System.Windows.Forms.FolderBrowserDialog dlg = new System.Windows.Forms.FolderBrowserDialog())
                    {
                        dlg.Description = Core.T("dialog_choose_folder");
                        if (!string.IsNullOrEmpty(Core.GameDir) && Directory.Exists(Core.GameDir)) { dlg.SelectedPath = Core.GameDir; }
                        if (dlg.ShowDialog() == System.Windows.Forms.DialogResult.OK) { SaveGameDir(dlg.SelectedPath); }
                    }
                };
            }
            Button preS = C<Button>("PresetSeriesSBtn");
            if (preS != null) { preS.Click += delegate { ApplyPreset("series-s"); }; }
            Button pre5 = C<Button>("PresetPS5Btn");
            if (pre5 != null) { pre5.Click += delegate { ApplyPreset("ps5"); }; }
            Button preP = C<Button>("PresetPS5ProBtn");
            if (preP != null) { preP.Click += delegate { ApplyPreset("ps5-pro"); }; }
            Button apply = C<Button>("ApplyBtn");
            if (apply != null)
            {
                apply.Click += delegate
                {
                    Dictionary<string, string> updates = new Dictionary<string, string>();
                    foreach (SettingDef def in allDefs) { updates[def.Key] = uiValues.ContainsKey(def.Key) ? uiValues[def.Key] : "default"; }
                    AddLog(Core.FormatText(Core.T("log_apply"), updates.Count));
                    WriteCurrentSettings(updates);
                    statusDirty = false;
                };
            }
            Button backupBtn = C<Button>("BackupBtn");
            if (backupBtn != null)
            {
                backupBtn.Click += delegate
                {
                    if (!File.Exists(Core.SettingsPath))
                    {
                        SetStatus(Core.T("status_settings_missing"));
                        AddLog(Core.T("status_settings_missing"));
                        return;
                    }
                    string backup = Core.BackupSettingsFile(Core.SettingsPath, Core.BackupDir);
                    backupIndex = 0;
                    RefreshBackups();
                    if (backup != null)
                    {
                        SetStatus(Core.FormatText(Core.T("status_backup_done"), backup));
                        AddLog(Core.FormatText(Core.T("log_backup"), backup));
                    }
                };
            }
            Button restoreBtn = C<Button>("RestoreBtn");
            if (restoreBtn != null)
            {
                restoreBtn.Click += delegate
                {
                    if (backups.Count == 0) { SetStatus(Core.T("status_no_backups")); return; }
                    string chosen = backups[backupIndex];
                    try
                    {
                        Core.RestoreSettingsFile(Core.SettingsPath, chosen, Core.BackupDir);
                        AddLog(Core.FormatText(Core.T("log_restore"), chosen));
                        LoadUiFromSettings();
                        backupIndex = 0;
                        RefreshBackups();
                        SetStatus(Core.FormatText(Core.T("status_restore_done"), Path.GetFileName(chosen)));
                    }
                    catch (Exception ex)
                    {
                        SetStatus(Core.FormatText(Core.T("status_error"), ex.Message));
                    }
                };
            }
            Button backupPrev = C<Button>("BackupPrevBtn");
            if (backupPrev != null)
            {
                backupPrev.Click += delegate
                {
                    if (backups.Count > 0)
                    {
                        backupIndex = (backupIndex - 1 + backups.Count) % backups.Count;
                        RefreshBackups();
                    }
                };
            }
            Button backupNext = C<Button>("BackupNextBtn");
            if (backupNext != null)
            {
                backupNext.Click += delegate
                {
                    if (backups.Count > 0)
                    {
                        backupIndex = (backupIndex + 1) % backups.Count;
                        RefreshBackups();
                    }
                };
            }
            Button prepareBtn = C<Button>("PrepareBtn");
            if (prepareBtn != null) { prepareBtn.Click += delegate { StartToolProcess("prepare"); }; }
            Button runBtn = C<Button>("RunBtn");
            if (runBtn != null) { runBtn.Click += delegate { StartToolProcess("run"); }; }
            BindBenchmarkEvents();
            BindRecoveryEvents();
            BindUpdateEvents();
        }

        void OnWindowLoaded(object sender, RoutedEventArgs e)
        {
            try
            {
                Core.AppendLog("startup: loaded");
                try { LoadUiFromSettings(); }
                catch (Exception ex) { Core.AppendLog("ERROR ui-settings: " + ex.Message); }
                try { UpdateLanguageUi(); }
                catch (Exception ex) { Core.AppendLog("ERROR ui-language: " + ex.Message); }
                try { RefreshGamePath(); }
                catch (Exception ex) { Core.AppendLog("ERROR ui-game-path: " + ex.Message); }
                try { RefreshBackups(); }
                catch (Exception ex) { Core.AppendLog("ERROR ui-backups: " + ex.Message); }
                try
                {
                    string themeState = Core.InitializeCyberTheme(Core.Root);
                    AddLog(Core.T("log_launcher_started"));
                    AddLog(Core.FormatText(Core.T("log_settings_path"), Core.SettingsPath));
                    if (!string.IsNullOrEmpty(Core.GameDir))
                    {
                        AddLog(Core.FormatText(Core.T("log_game_folder"), Core.GameDir));
                        if (themeState == "applied") { AddLog(Core.T("status_theme_applied")); }
                        else if (themeState == "kept") { AddLog(Core.T("status_theme_exists")); }
                    }
                }
                catch (Exception ex) { Core.AppendLog("ERROR ui-theme: " + ex.Message); }

                LoadWindowChrome();
                SetPanel("main");
                try { RefreshBenchmarkUi(); } catch (Exception ex) { Core.AppendLog("ERROR bench ui: " + ex.Message); }
                try { RefreshRecoveryUi(); } catch (Exception ex) { Core.AppendLog("ERROR rec ui: " + ex.Message); }
                try { RefreshUpdateUi(); } catch (Exception ex) { Core.AppendLog("ERROR upd ui: " + ex.Message); }
                try { UpdateAdvCategory(); } catch (Exception ex) { Core.AppendLog("ERROR adv category: " + ex.Message); }
                SetStatus(Core.T("status_ready"));
                try
                {
                    window.ShowInTaskbar = true;
                    window.ShowActivated = true;
                    window.WindowState = WindowState.Normal;
                    window.Activate();
                    window.Focus();
                    window.Topmost = true;
                    window.Topmost = false;
                }
                catch { }
                Core.AppendLog("startup: window-ready size=" + window.ActualWidth.ToString(CultureInfo.InvariantCulture) + "x" + window.ActualHeight.ToString(CultureInfo.InvariantCulture) + " state=" + window.WindowState);
                loaded = true;
                startupTimer = new DispatcherTimer();
                startupTimer.Interval = TimeSpan.FromMilliseconds(800);
                startupTimer.Tick += OnStartupTimerTick;
                startupTimer.Start();
            }
            catch (Exception ex)
            {
                Core.AppendLog("ERROR loaded: " + ex.Message + " | " + ex.StackTrace);
                System.Windows.MessageBox.Show("cyberpunk-rdna2 Launcher error (loaded): " + ex.Message, "cyberpunk-rdna2 Launcher", MessageBoxButton.OK, MessageBoxImage.Error);
            }
        }

        void LoadWindowChrome()
        {
            try
            {
                Rect wa = SystemParameters.WorkArea;
                double w = Math.Min(window.Width, wa.Width - 24.0);
                double h = Math.Min(window.Height, wa.Height - 24.0);
                w = Math.Max(window.MinWidth, w);
                h = Math.Max(window.MinHeight, h);
                window.Width = w;
                window.Height = h;
                window.WindowStartupLocation = WindowStartupLocation.Manual;
                window.Left = Math.Max(0.0, wa.Left + ((wa.Width - w) / 2.0));
                window.Top = Math.Max(0.0, wa.Top + ((wa.Height - h) / 2.0));
            }
            catch { }
            try
            {
                string iconPath = Path.Combine(Core.AssetDir, "icon.png");
                if (!File.Exists(iconPath)) { iconPath = Path.Combine(Core.AssetDir, "icon.ico"); }
                if (File.Exists(iconPath))
                {
                    BitmapImage icon = new BitmapImage();
                    icon.BeginInit();
                    icon.CacheOption = BitmapCacheOption.OnLoad;
                    icon.UriSource = new Uri(iconPath);
                    icon.EndInit();
                    window.Icon = icon;
                }
                string logoPath = Path.Combine(Core.AssetDir, "logo.png");
                if (File.Exists(logoPath))
                {
                    BitmapImage logo = new BitmapImage();
                    logo.BeginInit();
                    logo.CacheOption = BitmapCacheOption.OnLoad;
                    logo.UriSource = new Uri(logoPath);
                    logo.EndInit();
                    Image headerLogo = C<Image>("HeaderLogo");
                    if (headerLogo != null) { headerLogo.Source = logo; }
                }
            }
            catch { }
        }

        void OnStartupTimerTick(object sender, EventArgs e)
        {
            try
            {
                if (!maintenanceStarted)
                {
                    if (maintenanceProc == null)
                    {
                        Core.AppendLog("startup: background-tasks-started");
                        maintenanceProc = Program.StartMaintenanceProcess();
                        if (maintenanceProc == null)
                        {
                            if (startupTimer != null) { startupTimer.Stop(); }
                            Core.AppendLog("startup: background-tasks-start-failed");
                            return;
                        }
                        maintenanceStarted = true;
                        return;
                    }
                }
                if (maintenanceProc == null)
                {
                    if (startupTimer != null) { startupTimer.Stop(); }
                    return;
                }
                bool done = false;
                try { done = maintenanceProc.HasExited; } catch { done = true; }
                if (!done) { return; }
                maintenanceProc = null;
                if (startupTimer != null) { startupTimer.Stop(); }
                Core.AppendLog("startup: background-tasks-done");
                try { RefreshRecoveryUi(); } catch { }
                try { RefreshBenchmarkUi(); } catch { }
            }
            catch (Exception ex)
            {
                try { Core.AppendLog("WARN startup timer: " + ex.Message); } catch { }
                if (startupTimer != null) { startupTimer.Stop(); }
            }
        }

        void OnWindowClosing(object sender, System.ComponentModel.CancelEventArgs e)
        {
            if (animTimer != null) { animTimer.Stop(); }
            if (procTimer != null) { procTimer.Stop(); }
            if (benchTimer != null) { benchTimer.Stop(); }
            if (benchCloseTimer != null) { benchCloseTimer.Stop(); }
            if (benchNextTimer != null) { benchNextTimer.Stop(); }
            if (updTimer != null) { updTimer.Stop(); }
            if (startupTimer != null) { startupTimer.Stop(); }
        }

        void InitializeTimers()
        {
            procTimer = new DispatcherTimer();
            procTimer.Interval = TimeSpan.FromMilliseconds(450);
            procTimer.Tick += delegate { UpdateProcessWatch(); };
            benchTimer = new DispatcherTimer();
            benchTimer.Interval = TimeSpan.FromMilliseconds(1000);
            benchTimer.Tick += delegate { UpdateBenchmarkTimer(); };
            benchCloseTimer = new DispatcherTimer();
            benchCloseTimer.Interval = TimeSpan.FromMilliseconds(1000);
            benchCloseTimer.Tick += delegate { UpdateBenchCloseTimer(); };
            benchNextTimer = new DispatcherTimer();
            benchNextTimer.Interval = TimeSpan.FromMilliseconds(2000);
            benchNextTimer.Tick += delegate { StartBenchNextRunFromBatch(); };
            updTimer = new DispatcherTimer();
            updTimer.Interval = TimeSpan.FromMilliseconds(600);
            updTimer.Tick += delegate { UpdateUpdateDownload(); };
        }

        // ---- settings rows ----

        Border NewSettingRow(SettingDef def)
        {
            Border border = new Border();
            border.Background = HexBrush("#2A0B1830");
            border.BorderBrush = HexBrush("#FFFFFF16");
            border.BorderThickness = new Thickness(1);
            border.CornerRadius = new CornerRadius(8);
            border.Padding = new Thickness(9, 4, 6, 4);
            border.Margin = new Thickness(0, 0, 0, 6);
            Grid grid = new Grid();
            ColumnDefinition c1 = new ColumnDefinition();
            c1.Width = new GridLength(1, GridUnitType.Star);
            ColumnDefinition c2 = new ColumnDefinition();
            c2.Width = GridLength.Auto;
            grid.ColumnDefinitions.Add(c1);
            grid.ColumnDefinitions.Add(c2);
            StackPanel left = new StackPanel();
            left.VerticalAlignment = VerticalAlignment.Center;
            TextBlock label = new TextBlock();
            label.FontSize = 12.5;
            label.FontWeight = FontWeights.SemiBold;
            label.Foreground = HexBrush("#F7F2FF");
            label.Text = Core.T(def.LabelKey);
            label.ToolTip = Core.T(def.DescKey);
            TextBlock desc = new TextBlock();
            desc.FontSize = 9.5;
            desc.Foreground = HexBrush("#A794C4");
            desc.Text = Core.T(def.DescKey);
            desc.TextTrimming = TextTrimming.CharacterEllipsis;
            desc.MaxWidth = 168;
            desc.ToolTip = Core.T(def.DescKey);
            left.Children.Add(label);
            left.Children.Add(desc);
            Grid.SetColumn(left, 0);
            grid.Children.Add(left);
            StackPanel right = new StackPanel();
            right.Orientation = System.Windows.Controls.Orientation.Horizontal;
            right.VerticalAlignment = VerticalAlignment.Center;
            Button prev = new Button();
            prev.Style = (Style)window.FindResource("MiniButton");
            prev.Content = "<";
            string key = def.Key;
            prev.Click += delegate { StepSetting(key, -1); };
            TextBlock val = new TextBlock();
            val.Width = 148;
            val.TextAlignment = TextAlignment.Center;
            val.VerticalAlignment = VerticalAlignment.Center;
            val.FontSize = 11.5;
            val.FontWeight = FontWeights.SemiBold;
            val.Foreground = HexBrush("#7FEAFF");
            Button next = new Button();
            next.Style = (Style)window.FindResource("MiniButton");
            next.Content = ">";
            next.Click += delegate { StepSetting(key, 1); };
            right.Children.Add(prev);
            right.Children.Add(val);
            right.Children.Add(next);
            Grid.SetColumn(right, 1);
            grid.Children.Add(right);
            border.Child = grid;
            uiValueBlocks[def.Key] = val;
            rowLabels[def.Key] = new TextBlock[] { label, desc };
            return border;
        }

        void UpdateRowDisplay(string key)
        {
            TextBlock val;
            if (uiValueBlocks.TryGetValue(key, out val))
            {
                val.Text = Core.FormatChoice(uiValues.ContainsKey(key) ? uiValues[key] : "default");
            }
        }

        void StepSetting(string key, int delta)
        {
            SettingDef def;
            if (!defsByKey.TryGetValue(key, out def)) { return; }
            string[] choices = def.Choices;
            string cur = uiValues.ContainsKey(key) ? uiValues[key] : "default";
            int idx = Array.IndexOf(choices, cur);
            if (idx < 0) { idx = 0; }
            idx = ((idx + delta) % choices.Length + choices.Length) % choices.Length;
            uiValues[key] = choices[idx];
            UpdateRowDisplay(key);
            statusDirty = true;
            SetStatus(Core.T("status_modified"));
        }

        void UpdateAdvCategory()
        {
            StackPanel advRowsPanel = C<StackPanel>("AdvRows");
            if (advRowsPanel == null) { return; }
            TextBox filterBox = C<TextBox>("AdvFilterBox");
            string filter = filterBox != null ? (filterBox.Text ?? "").Trim().ToLowerInvariant() : "";
            List<string> categoryOrder = new List<string>(new string[] { "adv_display", "adv_render", "adv_system" });
            int catIdx = Math.Min(advCategoryIndex, categoryOrder.Count - 1);
            string catSection = categoryOrder[Math.Max(0, catIdx)];
            int count = 0;
            for (int i = 0; i < advDefs.Count && i < advRowBorders.Count; i++)
            {
                SettingDef def = advDefs[i];
                bool visible;
                if (filter.Length > 0)
                {
                    string needle = (def.Key + " " + Core.T(def.LabelKey) + " " + Core.T(def.DescKey)).ToLowerInvariant();
                    visible = needle.Contains(filter);
                }
                else
                {
                    visible = def.Section == catSection;
                }
                advRowBorders[i].Visibility = visible ? Visibility.Visible : Visibility.Collapsed;
                if (visible) { count++; }
            }
            string titleKey = filter.Length > 0 ? "advanced_filter_all" : advCategoryKeys[catSection];
            TextBlock title = C<TextBlock>("AdvSectionTitle");
            if (title != null) { title.Text = Core.T(titleKey); }
            TextBlock countText = C<TextBlock>("AdvCountText");
            if (countText != null)
            {
                countText.Text = Core.FormatText(Core.T("advanced_count_format"), count.ToString(CultureInfo.InvariantCulture), advDefs.Count.ToString(CultureInfo.InvariantCulture));
            }
        }

        void LoadUiFromSettings()
        {
            Dictionary<string, string> vals = Core.ReadIniValues(Core.SettingsPath);
            foreach (SettingDef def in allDefs)
            {
                string choice = "";
                if (vals.ContainsKey(def.Key)) { choice = vals[def.Key]; }
                if (Array.IndexOf(def.Choices, choice) < 0)
                {
                    choice = Array.IndexOf(def.Choices, "default") >= 0 ? "default" : def.Choices[0];
                }
                uiValues[def.Key] = choice;
                UpdateRowDisplay(def.Key);
            }
            statusDirty = false;
        }

        void RefreshGamePath()
        {
            TextBlock pathText = C<TextBlock>("GamePathText");
            if (pathText == null) { return; }
            if (!string.IsNullOrEmpty(Core.GameDir) && Core.TestGameFolder(Core.GameDir)) { pathText.Text = Core.GameDir; }
            else { pathText.Text = Core.T("game_folder_none"); }
            pathText.ToolTip = pathText.Text;
        }

        void RefreshBackups()
        {
            backups = new List<string>();
            try
            {
                if (Directory.Exists(Core.BackupDir))
                {
                    List<FileInfo> files = new List<FileInfo>();
                    foreach (string f in Directory.GetFiles(Core.BackupDir, "settings-*.ini")) { files.Add(new FileInfo(f)); }
                    files.Sort(delegate(FileInfo a, FileInfo b) { return b.LastWriteTime.CompareTo(a.LastWriteTime); });
                    foreach (FileInfo fi in files) { backups.Add(fi.FullName); }
                }
            }
            catch { }
            TextBlock nameText = C<TextBlock>("BackupNameText");
            Button restore = C<Button>("RestoreBtn");
            if (backups.Count == 0)
            {
                backupIndex = 0;
                if (nameText != null) { nameText.Text = Core.T("no_backups"); }
                if (restore != null) { restore.IsEnabled = false; }
            }
            else
            {
                if (backupIndex >= backups.Count) { backupIndex = 0; }
                if (backupIndex < 0) { backupIndex = backups.Count - 1; }
                if (nameText != null) { nameText.Text = Path.GetFileName(backups[backupIndex]); }
                if (restore != null) { restore.IsEnabled = true; }
            }
        }

        bool SaveGameDir(string path)
        {
            string clean = path.Trim().Trim('"');
            if (!Core.TestGameFolder(clean))
            {
                SetStatus(Core.T("status_invalid_game"));
                AddLog(Core.T("status_invalid_game") + " " + clean);
                return false;
            }
            Core.GameDir = clean;
            Core.Config.GameDir = clean;
            try { Core.WriteConfig(Core.Config); } catch { }
            RefreshGamePath();
            SetStatus(Core.FormatText(Core.T("status_game_set"), clean));
            AddLog(Core.FormatText(Core.T("log_game_folder"), clean));
            return true;
        }

        void WriteCurrentSettings(Dictionary<string, string> updates)
        {
            string backup = Core.UpdateSettingsFile(Core.SettingsPath, updates, Core.BackupDir);
            RefreshBackups();
            if (!string.IsNullOrEmpty(backup))
            {
                SetStatus(Core.FormatText(Core.T("status_settings_saved"), Core.SettingsPath, backup));
            }
            else
            {
                SetStatus(Core.FormatText(Core.T("status_settings_saved_no_backup"), Core.SettingsPath));
            }
        }

        void ApplyPreset(string name)
        {
            PresetDef preset;
            if (!presets.TryGetValue(name, out preset)) { return; }
            Dictionary<string, string> updates = new Dictionary<string, string>();
            foreach (KeyValuePair<string, string> kv in preset.Values)
            {
                updates[kv.Key] = kv.Value;
                uiValues[kv.Key] = kv.Value;
                UpdateRowDisplay(kv.Key);
            }
            AddLog(Core.FormatText(Core.T("log_preset"), name, Core.T(preset.LabelKey)));
            WriteCurrentSettings(updates);
            statusDirty = false;
            SetStatus(Core.FormatText(Core.T("status_preset_applied"), Core.T(preset.LabelKey)));
        }

        void UpdateNavHighlight()
        {
            string[] names = new string[] { "main", "advanced", "benchmark", "recovery", "update" };
            for (int i = 0; i < navButtons.Count && i < names.Length; i++)
            {
                Button b = navButtons[i];
                if (b == null) { continue; }
                if (names[i] == activePanel)
                {
                    b.BorderBrush = HexBrush("#7FEAFF");
                    b.Background = HexBrush("#2F1050");
                    b.Foreground = HexBrush("#FFFFFF");
                }
                else
                {
                    b.BorderBrush = HexBrush("#22FFFFFF");
                    b.Background = Brushes.Transparent;
                    b.Foreground = HexBrush("#D8C9EA");
                }
            }
        }

        void SetPanel(string name)
        {
            string[] keys = new string[] { "main", "advanced", "benchmark", "recovery", "update" };
            FrameworkElement[] panels = new FrameworkElement[] { C<FrameworkElement>("ContentGrid"), C<FrameworkElement>("AdvancedPanel"), C<FrameworkElement>("BenchmarkPanel"), C<FrameworkElement>("RecoveryPanel"), C<FrameworkElement>("UpdatePanel") };
            if (Array.IndexOf(keys, name) < 0) { name = "main"; }
            for (int i = 0; i < keys.Length; i++)
            {
                if (panels[i] == null) { continue; }
                panels[i].Visibility = keys[i] == name ? Visibility.Visible : Visibility.Collapsed;
            }
            activePanel = name;
            UpdateNavHighlight();
            FrameworkElement panel = panels[Array.IndexOf(keys, name)];
            if (panel != null)
            {
                try
                {
                    DoubleAnimation fade = new DoubleAnimation(0.0, 1.0, TimeSpan.FromMilliseconds(220));
                    panel.BeginAnimation(UIElement.OpacityProperty, fade);
                }
                catch { }
            }
            if (name == "advanced") { try { UpdateAdvCategory(); } catch { } }
            else if (name == "benchmark") { RefreshBenchmarkUi(); }
            else if (name == "recovery") { RefreshRecoveryUi(); }
            else if (name == "update") { RefreshUpdateUi(); }
        }

        string FormatPresetLabel(string name)
        {
            PresetDef preset;
            if (presets.TryGetValue(name, out preset)) { return Core.T(preset.LabelKey); }
            return name;
        }

        void UpdateLanguage(string code)
        {
            Core.LoadLanguage(code);
            Core.Config.Language = code;
            try { Core.WriteConfig(Core.Config); } catch { }
            UpdateLanguageUi();
            RefreshGamePath();
            RefreshBackups();
            SetStatus(Core.T("status_ready"));
        }

        void UpdateLanguageUi()
        {
            foreach (KeyValuePair<FrameworkElement, string> item in textItems)
            {
                string text = Core.T(item.Value);
                TextBlock tb = item.Key as TextBlock;
                if (tb != null) { tb.Text = text; continue; }
                Button btn = item.Key as Button;
                if (btn != null) { btn.Content = text; }
            }
            SetButtonContent("LangEnBtn", Core.T("language_en"));
            SetButtonContent("LangFaBtn", Core.T("language_fa"));
            SetButtonContent("MinBtn", Core.T("minimize"));
            SetButtonContent("MaxBtn", Core.T("maximize"));
            SetButtonContent("CloseBtn", Core.T("close"));
            SetButtonContent("BackupPrevBtn", "<");
            SetButtonContent("BackupNextBtn", ">");
            SetButtonContent("BenchDurPrevBtn", "<");
            SetButtonContent("BenchDurNextBtn", ">");
            SetButtonContent("BenchScenePrevBtn", "<");
            SetButtonContent("BenchSceneNextBtn", ">");
            SetButtonContent("BenchRunsPrevBtn", "<");
            SetButtonContent("BenchRunsNextBtn", ">");
            SetButtonContent("BenchPrevABtn", "<");
            SetButtonContent("BenchNextABtn", ">");
            SetButtonContent("BenchPrevBBtn", "<");
            SetButtonContent("BenchNextBBtn", ">");
            SetButtonContent("RecPrevBtn", "<");
            SetButtonContent("RecNextBtn", ">");
            SetButtonContent("RecAutoPrevBtn", "<");
            SetButtonContent("RecAutoNextBtn", ">");
            foreach (KeyValuePair<string, TextBlock[]> kv in rowLabels)
            {
                SettingDef def;
                if (!defsByKey.TryGetValue(kv.Key, out def)) { continue; }
                if (kv.Value.Length < 2) { continue; }
                kv.Value[0].Text = Core.T(def.LabelKey);
                kv.Value[0].ToolTip = Core.T(def.DescKey);
                kv.Value[1].Text = Core.T(def.DescKey);
                kv.Value[1].ToolTip = Core.T(def.DescKey);
                UpdateRowDisplay(kv.Key);
            }
            window.Title = Core.T("app_title");
            FrameworkElement[] panels = new FrameworkElement[] { C<FrameworkElement>("ContentGrid"), C<FrameworkElement>("AdvancedPanel"), C<FrameworkElement>("BenchmarkPanel"), C<FrameworkElement>("RecoveryPanel"), C<FrameworkElement>("UpdatePanel") };
            StackPanel navPanel = C<StackPanel>("NavPanel");
            TextBlock statusText = C<TextBlock>("StatusText");
            TextBox logBox = C<TextBox>("LogBox");
            if (Core.Lang == "fa")
            {
                foreach (FrameworkElement panel in panels) { if (panel != null) { panel.FlowDirection = System.Windows.FlowDirection.RightToLeft; } }
                if (navPanel != null) { navPanel.FlowDirection = System.Windows.FlowDirection.RightToLeft; }
                if (statusText != null)
                {
                    statusText.FlowDirection = System.Windows.FlowDirection.RightToLeft;
                    statusText.FontFamily = new FontFamily("Tahoma");
                }
                window.FontFamily = new FontFamily("Tahoma");
                if (logBox != null) { logBox.FlowDirection = System.Windows.FlowDirection.LeftToRight; }
            }
            else
            {
                foreach (FrameworkElement panel in panels) { if (panel != null) { panel.FlowDirection = System.Windows.FlowDirection.LeftToRight; } }
                if (navPanel != null) { navPanel.FlowDirection = System.Windows.FlowDirection.LeftToRight; }
                if (statusText != null)
                {
                    statusText.FlowDirection = System.Windows.FlowDirection.LeftToRight;
                    statusText.FontFamily = new FontFamily("Segoe UI");
                }
                window.FontFamily = new FontFamily("Segoe UI");
            }
            Button langEn = C<Button>("LangEnBtn");
            Button langFa = C<Button>("LangFaBtn");
            if (langEn != null) { langEn.BorderBrush = HexBrush(Core.Lang == "en" ? "#5CE8FF" : "#FF2EA6"); }
            if (langFa != null) { langFa.BorderBrush = HexBrush(Core.Lang == "fa" ? "#5CE8FF" : "#FF2EA6"); }
            try
            {
                System.Windows.Controls.ListBox advList = C<System.Windows.Controls.ListBox>("AdvCategoryList");
                if (advList != null)
                {
                    List<string> titles = new List<string>();
                    titles.Add(Core.T("adv_cat_display"));
                    titles.Add(Core.T("adv_cat_render"));
                    titles.Add(Core.T("adv_cat_system"));
                    advList.ItemsSource = titles;
                    if (advList.SelectedIndex < 0) { advList.SelectedIndex = 0; }
                }
            }
            catch { }
            try { UpdateAdvCategory(); } catch { }
            try { RefreshBenchmarkUi(); } catch { }
            try { RefreshRecoveryUi(); } catch { }
            try { RefreshUpdateUi(); } catch { }
            UpdateNavHighlight();
        }

        void SetButtonContent(string name, string text)
        {
            Button b = C<Button>(name);
            if (b != null) { b.Content = text; }
        }

        void SetBusy(bool value)
        {
            busy = value;
            foreach (Button b in busyControls)
            {
                if (b != null) { b.IsEnabled = !value; }
            }
            foreach (Button nav in navButtons) { if (nav != null) { nav.IsEnabled = true; } }
            if (!value)
            {
                Button restore = C<Button>("RestoreBtn");
                if (restore != null) { restore.IsEnabled = backups.Count > 0; }
                RefreshBenchmarkUi();
                RefreshRecoveryUi();
            }
            else
            {
                Button applyRec = C<Button>("BenchApplyRecBtn");
                if (applyRec != null) { applyRec.IsEnabled = false; }
            }
        }

        // ---- background animation ----

        void InitializeBackground()
        {
            animTick = 0;
            shards.Clear();
            particles.Clear();
            scanLines.Clear();
            gridLines.Clear();
            Canvas fx = C<Canvas>("FxCanvas");
            Canvas bg = C<Canvas>("BgCanvas");
            Canvas canvas = fx ?? bg;
            if (canvas == null) { return; }
            canvas.Children.Clear();
            try
            {
                string bgImage = Path.Combine(Core.AssetDir, "background.jpg");
                if (File.Exists(bgImage) && bg != null)
                {
                    BitmapImage bmp = new BitmapImage();
                    bmp.BeginInit();
                    bmp.CacheOption = BitmapCacheOption.OnLoad;
                    bmp.UriSource = new Uri(bgImage);
                    bmp.EndInit();
                    bmp.Freeze();
                    ImageBrush brush = new ImageBrush(bmp);
                    brush.Stretch = Stretch.UniformToFill;
                    bg.Background = brush;
                }
            }
            catch { }
            sunGlow = MakeGlowEllipse(620, 132);
            AddCanvasChild(sunGlow, 780, -240, canvas);
            ringA = MakeRing(420, "#66FF2EA6", 4, 1.4);
            AddCanvasChild(ringA, 880, 60, canvas);
            ringB = MakeRing(300, "#735CE8FF", 3, 1.2);
            AddCanvasChild(ringB, 940, 120, canvas);
            hexShape = MakePolyShape("120,0 210,52 210,152 120,204 30,152 30,52", "#55FF2EA6", 1.2);
            AddCanvasChild(hexShape, 44, 52, canvas);
            Random rng = new Random(2077);
            string[] shapes = new string[] { "0,14 12,0 24,14 12,28", "0,20 18,0 36,20 18,40", "0,18 14,0 28,18 14,36" };
            for (int i = 0; i < 8; i++)
            {
                Polygon shape = MakePolyShape(shapes[rng.Next(0, 3)], "#667FEAFF", 1.0);
                Dictionary<string, object> item = new Dictionary<string, object>();
                item["Shape"] = shape;
                item["X"] = (double)rng.Next(0, 1300);
                item["Y"] = (double)rng.Next(60, 680);
                item["VX"] = rng.NextDouble() * 0.7 - 0.35;
                item["VY"] = rng.NextDouble() * 0.7 - 0.35;
                item["Rot"] = (double)rng.Next(0, 360);
                item["RotSpeed"] = rng.NextDouble() * 0.8 - 0.4;
                item["Phase"] = rng.NextDouble() * 6.28;
                AddCanvasChild(shape, (double)item["X"], (double)item["Y"], canvas);
                shards.Add(item);
            }
            string[] colors = new string[] { "#CCFF2EA6", "#CC5CE8FF", "#CCFFE066", "#CCA85CFF" };
            for (int i = 0; i < 34; i++)
            {
                Ellipse dot = new Ellipse();
                int side = rng.Next(2, 5);
                dot.Width = side;
                dot.Height = side;
                dot.Fill = HexBrush(colors[rng.Next(0, 4)]);
                dot.IsHitTestVisible = false;
                Dictionary<string, object> item = new Dictionary<string, object>();
                item["Shape"] = dot;
                item["X"] = (double)rng.Next(10, 1320);
                item["Y"] = (double)rng.Next(40, 760);
                item["VX"] = rng.NextDouble() * 0.6 - 0.3;
                item["VY"] = 0.5 + rng.NextDouble() * 1.6;
                item["Phase"] = rng.NextDouble() * 6.28;
                AddCanvasChild(dot, (double)item["X"], (double)item["Y"], canvas);
                particles.Add(item);
            }
            for (int i = 0; i < 2; i++)
            {
                Rectangle scan = new Rectangle();
                scan.Width = 220;
                scan.Height = 1.4;
                scan.Fill = HexBrush("#557FEAFF");
                scan.IsHitTestVisible = false;
                scan.Tag = -260.0 - (i * 520.0);
                AddCanvasChild(scan, 0, (double)scan.Tag, canvas);
                scanLines.Add(scan);
            }
            for (int i = 0; i < 14; i++)
            {
                Line line = new Line();
                line.Stroke = HexBrush("#1D5CE8FF");
                line.StrokeThickness = 1;
                line.IsHitTestVisible = false;
                line.Tag = (double)i;
                canvas.Children.Add(line);
                gridLines.Add(line);
            }
            animTimer = new DispatcherTimer();
            animTimer.Interval = TimeSpan.FromMilliseconds(33);
            animTimer.Tick += delegate { UpdateBackgroundAnimation(); };
            animTimer.Start();
        }

        Ellipse MakeGlowEllipse(double size, byte alpha)
        {
            Ellipse glow = new Ellipse();
            glow.Width = size;
            glow.Height = size;
            RadialGradientBrush rg = new RadialGradientBrush();
            rg.GradientStops.Add(new GradientStop(Color.FromArgb(alpha, 255, 92, 214), 0.0));
            rg.GradientStops.Add(new GradientStop(Color.FromArgb(0, 92, 232, 255), 1.0));
            glow.Fill = rg;
            glow.IsHitTestVisible = false;
            return glow;
        }

        Ellipse MakeRing(double size, string hex, double dash, double thickness)
        {
            Ellipse ring = new Ellipse();
            ring.Width = size;
            ring.Height = size;
            ring.Stroke = HexBrush(hex);
            ring.StrokeThickness = thickness;
            if (dash > 0)
            {
                DoubleCollection dashes = new DoubleCollection();
                dashes.Add(dash);
                dashes.Add(dash * 0.6);
                ring.StrokeDashArray = dashes;
            }
            RotateTransform rot = new RotateTransform(0);
            ring.RenderTransform = rot;
            ring.RenderTransformOrigin = new Point(0.5, 0.5);
            ring.IsHitTestVisible = false;
            return ring;
        }

        Polygon MakePolyShape(string points, string hex, double thickness)
        {
            Polygon poly = new Polygon();
            PointCollection coll = new PointCollection();
            foreach (string pair in points.Split(' '))
            {
                string[] xy = pair.Split(',');
                coll.Add(new Point(double.Parse(xy[0], CultureInfo.InvariantCulture), double.Parse(xy[1], CultureInfo.InvariantCulture)));
            }
            poly.Points = coll;
            poly.Stroke = HexBrush(hex);
            poly.StrokeThickness = thickness;
            poly.Fill = Brushes.Transparent;
            RotateTransform rot = new RotateTransform(0);
            poly.RenderTransform = rot;
            poly.RenderTransformOrigin = new Point(0.5, 0.5);
            poly.IsHitTestVisible = false;
            return poly;
        }

        void AddCanvasChild(UIElement shape, double x, double y, Canvas canvas)
        {
            Canvas.SetLeft(shape, x);
            Canvas.SetTop(shape, y);
            canvas.Children.Add(shape);
        }

        void UpdateBackgroundAnimation()
        {
            animTick++;
            double phase = animTick * 0.045;
            Canvas bg = C<Canvas>("BgCanvas");
            Canvas fx = C<Canvas>("FxCanvas");
            Canvas canvas = fx ?? bg;
            double w = 0.0, h = 0.0;
            if (canvas != null)
            {
                try { w = canvas.ActualWidth; h = canvas.ActualHeight; } catch { }
            }
            if (w <= 0) { w = 1360.0; }
            if (h <= 0) { h = 820.0; }
            if (sunGlow != null)
            {
                Canvas.SetLeft(sunGlow, w * 0.80 - (sunGlow.Width / 2.0));
                Canvas.SetTop(sunGlow, h * 0.08 - (sunGlow.Height / 2.0));
                sunGlow.Opacity = 0.24 + 0.12 * (1.0 + Math.Sin(phase * 0.6)) / 2.0;
            }
            if (ringA != null)
            {
                ((RotateTransform)ringA.RenderTransform).Angle = (animTick * 0.35) % 360.0;
                Canvas.SetLeft(ringA, w * 0.78 - (ringA.Width / 2.0));
                Canvas.SetTop(ringA, h * 0.06 - (ringA.Height / 2.0));
                ringA.Opacity = 0.35 + 0.18 * (1.0 + Math.Sin(phase * 0.8)) / 2.0;
            }
            if (ringB != null)
            {
                ((RotateTransform)ringB.RenderTransform).Angle = 360.0 - ((animTick * 0.6) % 360.0);
                Canvas.SetLeft(ringB, w * 0.78 - (ringB.Width / 2.0));
                Canvas.SetTop(ringB, h * 0.10 - (ringB.Height / 2.0));
                ringB.Opacity = 0.28 + 0.14 * (1.0 + Math.Sin(phase * 1.1 + 1.1)) / 2.0;
            }
            if (hexShape != null)
            {
                ((RotateTransform)hexShape.RenderTransform).Angle = 360.0 - ((animTick * 0.22) % 360.0);
                Canvas.SetLeft(hexShape, w * 0.05 - 30.0);
                Canvas.SetTop(hexShape, h * 0.05 - 30.0);
                hexShape.Opacity = 0.35 + 0.2 * (1.0 + Math.Sin(phase * 0.9 + 2.2)) / 2.0;
            }
            foreach (Dictionary<string, object> item in shards)
            {
                Shape shape = (Shape)item["Shape"];
                double x = (double)item["X"] + (double)item["VX"];
                double y = (double)item["Y"] + (double)item["VY"];
                if (x < -60) { x = w + 40; } else if (x > w + 60) { x = -40; }
                if (y < -60) { y = h + 40; } else if (y > h + 60) { y = -40; }
                item["X"] = x; item["Y"] = y;
                double rot = (double)item["Rot"] + (double)item["RotSpeed"];
                item["Rot"] = rot;
                ((RotateTransform)shape.RenderTransform).Angle = rot % 360.0;
                Canvas.SetLeft(shape, x);
                Canvas.SetTop(shape, y);
                shape.Opacity = 0.18 + 0.22 * (1.0 + Math.Sin(phase + (double)item["Phase"])) / 2.0;
            }
            foreach (Dictionary<string, object> p in particles)
            {
                Shape dot = (Shape)p["Shape"];
                double x = (double)p["X"] + (double)p["VX"];
                double y = (double)p["Y"] - (double)p["VY"];
                if (y < -12)
                {
                    y = h + 10;
                    x = 10 + (animTick * 37 + (int)((double)p["Phase"] * 100)) % (int)Math.Max(20.0, w - 20);
                }
                if (x < -12) { x = w + 10; } else if (x > w + 12) { x = -10; }
                p["X"] = x; p["Y"] = y;
                Canvas.SetLeft(dot, x);
                Canvas.SetTop(dot, y);
                dot.Opacity = 0.22 + 0.38 * (1.0 + Math.Abs(Math.Sin(phase + (double)p["Phase"]))) / 2.0;
            }
            foreach (Rectangle scan in scanLines)
            {
                double y = (double)scan.Tag + 2.4;
                if (y > h + 40) { y = -40.0; }
                scan.Tag = y;
                Canvas.SetLeft(scan, (w - scan.Width) * ((1.0 + Math.Sin(phase * 0.4)) / 2.0));
                Canvas.SetTop(scan, y);
                scan.Opacity = 0.22 + 0.24 * (1.0 + Math.Sin(phase * 1.4)) / 2.0;
            }
            for (int i = 0; i < gridLines.Count; i++)
            {
                Line line = gridLines[i];
                double y = h * 0.62 + (i + ((animTick * 0.08) % 1.0)) * (h * 0.055);
                if (y > h) { y = h * 0.62; }
                line.X1 = 0; line.X2 = w; line.Y1 = y; line.Y2 = y;
                line.Opacity = 0.10 + 0.10 * (1.0 + Math.Sin(phase + i * 0.4)) / 2.0;
            }
        }

        // ---- game process (PLAY_AMD.ps1 / PREPARE_AMD.ps1) ----

        bool GameProcessesRunning()
        {
            try
            {
                return Process.GetProcessesByName("victory-amd").Length > 0 || Process.GetProcessesByName("game_scarlett_master").Length > 0;
            }
            catch { return false; }
        }

        string GetPlayStatusKey(string line)
        {
            if (line == null) { return ""; }
            if (line.StartsWith("Shaders:"))
            {
                string msg = line.Substring(8).Trim();
                if (msg.StartsWith("preparation finished") || msg.StartsWith("prepared for this start") || msg.StartsWith("cache is ready")) { return "status_shaders_ready"; }
                if (msg.StartsWith("preparation exited")) { return "status_shaders_failed"; }
                if (msg.StartsWith("preparing") || msg.StartsWith("still preparing")) { return "status_shaders_preparing"; }
            }
            return "";
        }

        void StartToolProcess(string mode)
        {
            if (activeProcess != null)
            {
                SetStatus(Core.T("status_wait"));
                return;
            }
            if (!Core.TestGameFolder(Core.GameDir))
            {
                SetStatus(Core.T("status_no_game"));
                AddLog(Core.T("status_no_game"));
                return;
            }
            if (mode == "run" || mode == "benchmark")
            {
                if (GameProcessesRunning())
                {
                    SetStatus(Core.T("status_game_running"));
                    AddLog(Core.T("status_game_running"));
                    return;
                }
            }
            bool isPrepare = mode == "prepare";
            string tool = isPrepare ? "PREPARE_AMD.ps1" : "PLAY_AMD.ps1";
            string scriptPath = Path.Combine(Core.Root, "scripts", tool);
            if (!File.Exists(scriptPath))
            {
                string msg = Core.FormatText(Core.T("status_error"), "Missing script: " + scriptPath);
                SetStatus(msg);
                AddLog(msg);
                return;
            }
            string logKey = isPrepare ? "log_prepare" : (mode == "benchmark" ? "log_benchmark_launch" : "log_run");
            string statusKey = isPrepare ? "status_prepare_started" : (mode == "benchmark" ? "status_benchmark_launching" : "status_run_started");
            AddLog(Core.T(logKey));
            SetStatus(Core.T(statusKey));
            string pwsh = Core.EnsurePwshPath(Core.Root);
            if (string.IsNullOrEmpty(pwsh))
            {
                SetStatus(Core.T("status_pwsh_missing"));
                AddLog(Core.T("status_pwsh_missing"));
                return;
            }
            string gameArg = Core.GameDir.TrimEnd('\\');
            string args = "-NoLogo -NoProfile -ExecutionPolicy Bypass -File \"" + scriptPath + "\" -GameDirectory \"" + gameArg + "\"";
            try
            {
                ProcessStartInfo psi = new ProcessStartInfo(pwsh, args);
                psi.WorkingDirectory = Core.Root;
                psi.UseShellExecute = false;
                psi.CreateNoWindow = true;
                psi.RedirectStandardOutput = true;
                psi.RedirectStandardError = true;
                Process proc = new Process();
                proc.StartInfo = psi;
                proc.OutputDataReceived += delegate(object s, DataReceivedEventArgs e)
                {
                    if (e.Data != null) { lock (processQueue) { processQueue.Enqueue(e.Data); } }
                };
                proc.ErrorDataReceived += delegate(object s, DataReceivedEventArgs e)
                {
                    if (e.Data != null) { lock (processQueue) { processQueue.Enqueue(e.Data); } }
                };
                proc.Start();
                proc.BeginOutputReadLine();
                proc.BeginErrorReadLine();
                activeProcess = proc;
                activeMode = mode;
                activeStartedAt = DateTime.Now;
                autoMinimized = false;
                SetBusy(true);
                procTimer.Start();
            }
            catch (Exception ex)
            {
                string msg = Core.T("status_prepare_failed") + " " + ex.Message;
                SetStatus(msg);
                AddLog(msg);
            }
        }

        void UpdateProcessWatch()
        {
            if (activeProcess == null)
            {
                procTimer.Stop();
                return;
            }
            DrainProcessQueue();
            if (!activeProcess.HasExited)
            {
                if (!autoMinimized && (activeMode == "run" || activeMode == "benchmark") && GameProcessesRunning())
                {
                    autoMinimized = true;
                    try { window.WindowState = WindowState.Minimized; } catch { }
                }
                return;
            }
            DrainProcessQueue();
            Thread.Sleep(30);
            DrainProcessQueue();
            int code = 0;
            try { code = activeProcess.ExitCode; } catch { }
            string mode = activeMode;
            DateTime startedAt = activeStartedAt;
            bool wasAutoClosing = mode == "benchmark" && benchBatchAutoClosing;
            autoMinimized = false;
            activeProcess = null;
            activeMode = "";
            procTimer.Stop();
            AddLog(Core.FormatText(Core.T("log_process_exit"), code));
            if (mode == "benchmark")
            {
                try { CompleteBenchmark(code); } catch (Exception ex) { AddLog(Core.FormatText(Core.T("status_error"), ex.Message)); }
            }
            if (mode == "prepare") { SetStatus(Core.FormatText(Core.T("status_prepare_done"), code)); }
            else if (mode == "run") { SetStatus(Core.FormatText(Core.T("status_run_done"), code)); }
            bool keepBusy = mode == "benchmark" && benchBatchActive && benchBatchPendingNext;
            if (mode == "run" || mode == "benchmark")
            {
                DateTime since = startedAt.AddSeconds(-1);
                long? scanExit = wasAutoClosing ? (long?)null : code;
                Dictionary<string, object> found = null;
                try { found = Recovery.CrashScan(since, scanExit, Core.StateDir, Core.GameDir, Core.VersionLabel); } catch { }
                if (found != null)
                {
                    SetStatus(Core.FormatText(Core.T("status_crash_report"), Convert.ToString(lastReport)));
                }
                if (keepBusy)
                {
                    if (benchCloseTimer != null) { benchCloseTimer.Stop(); }
                    if (benchNextTimer != null) { benchNextTimer.Start(); }
                    if (found == null)
                    {
                        string ptext = BenchProgressText();
                        if (!string.IsNullOrEmpty(ptext)) { SetStatus(ptext); }
                    }
                    return;
                }
            }
            SetBusy(false);
            if (mode == "run")
            {
                try
                {
                    if (maintenanceProc != null)
                    {
                        try { if (!maintenanceProc.HasExited) { maintenanceProc = null; } } catch { maintenanceProc = null; }
                    }
                    maintenanceProc = Program.StartMaintenanceProcess();
                    if (maintenanceProc != null) { Core.AppendLog("maintenance started after game exit"); }
                }
                catch { }
            }
            if ((mode == "run" || mode == "benchmark") && window.WindowState == WindowState.Minimized)
            {
                window.WindowState = WindowState.Normal;
                window.Activate();
            }
        }

        void DrainProcessQueue()
        {
            List<string> lines = new List<string>();
            lock (processQueue)
            {
                while (processQueue.Count > 0) { lines.Add(processQueue.Dequeue()); }
            }
            foreach (string line in lines)
            {
                AddLog(line);
                string key = GetPlayStatusKey(line);
                if (!string.IsNullOrEmpty(key)) { SetStatus(Core.T(key)); }
            }
        }
    }
}
