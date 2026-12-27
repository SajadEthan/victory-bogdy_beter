using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Text;
using System.Windows;
using System.Windows.Interop;
using System.Windows.Media;

namespace CyberpunkRdna2
{
    public static class Program
    {
        [DllImport("user32.dll", CharSet = CharSet.Unicode)]
        private static extern int MessageBoxW(IntPtr hWnd, string text, string caption, uint type);

        public static string ExePath = "";
        static string ExeDir = "";

        public static string FindXamlPath()
        {
            string[] candidates = new string[]
            {
                Path.Combine(Core.ExeDir, "cyberpunk-rdna2-launcher.xaml"),
                Path.Combine(Core.LauncherDir, "cyberpunk-rdna2-launcher.xaml"),
                Path.Combine(Core.Root, "cyberpunk-rdna2-launcher.xaml")
            };
            foreach (string c in candidates)
            {
                try { if (!string.IsNullOrEmpty(c) && File.Exists(c)) { return c; } }
                catch { }
            }
            return null;
        }

        static void ShowError(string caption, string text)
        {
            try { MessageBoxW(IntPtr.Zero, text, caption, 0x10); } catch { }
        }

        [STAThread]
        public static int Main(string[] args)
        {
            bool selfTest = false;
            bool maintenance = false;
            string rootArg = "";
            string localAppDataArg = "";
            for (int i = 0; i < args.Length; i++)
            {
                string a = args[i];
                if (a == "--selftest" || a == "-SelfTest" || a == "/selftest") { selfTest = true; }
                else if (a == "--maintenance" || a == "-Maintenance" || a == "/maintenance") { maintenance = true; }
                else if ((a == "--root" || a == "-Root" || a == "/root") && i + 1 < args.Length) { rootArg = args[++i]; }
                else if ((a == "--localappdata" || a == "-LocalAppData") && i + 1 < args.Length) { localAppDataArg = args[++i]; }
            }
            try
            {
                string exePath = Assembly.GetEntryAssembly().Location;
                ExeDir = Path.GetDirectoryName(exePath);
                if (string.IsNullOrEmpty(ExeDir)) { ExeDir = AppDomain.CurrentDomain.BaseDirectory.TrimEnd('\\'); }
                ExePath = exePath;
                Core.ExeDir = ExeDir;
                Core.SelfTestMode = selfTest;
            }
            catch
            {
                Core.ExeDir = AppDomain.CurrentDomain.BaseDirectory.TrimEnd('\\');
            }

            if (selfTest)
            {
                Core.Init(rootArg, localAppDataArg);
                bool ok = SelfTest.Run();
                return ok ? 0 : 1;
            }
            if (maintenance)
            {
                return RunMaintenance(rootArg);
            }
            return RunUi(rootArg, localAppDataArg);
        }

        public static int RunMaintenance(string rootArg)
        {
            try
            {
                Core.Init(rootArg, null);
                Core.Config = Core.ReadConfig();
                Core.SettingsPath = Core.ResolveSettingsPath(Core.LocalAppData);
                Core.GameDir = Core.Config.GameDir ?? "";
                Core.AppendLog("maintenance: begin");
                if (Recovery.GetHealthyInfo(Core.StateDir) == null && File.Exists(Path.Combine(Core.Root, "victory-amd.exe")))
                {
                    try
                    {
                        Dictionary<string, object> snap = Recovery.SaveHealthySnapshot(Core.Root, Core.StateDir, Core.VersionLabel);
                        Core.AppendLog("maintenance: healthy snapshot copied=" + Convert.ToString(Core.Prop(snap, "copied", 0)));
                    }
                    catch (Exception ex)
                    {
                        Core.AppendLog("maintenance: healthy snapshot failed: " + ex.Message);
                    }
                }
                try
                {
                    Dictionary<string, object> crash = Recovery.CrashScan(DateTime.MinValue, null, Core.StateDir, Core.GameDir, Core.VersionLabel);
                    if (crash != null) { Core.AppendLog("maintenance: crash report saved " + Convert.ToString(crash["Report"])); }
                }
                catch (Exception ex)
                {
                    Core.AppendLog("maintenance: crash scan failed: " + ex.Message);
                }
                try
                {
                    string backupDir = Path.Combine(Core.StateDir, "recovery", "backups");
                    int intervalDays = Core.NormalizeAutoBackupDays(Core.Config.AutoBackupDays);
                    Dictionary<string, object> state = Recovery.AutoBackupState(backupDir);
                    DateTime? lastTime = null;
                    if (state["LastTime"] is DateTime) { lastTime = (DateTime)state["LastTime"]; }
                    if (Recovery.AutoBackupDue(lastTime, intervalDays, DateTime.Now))
                    {
                        BackupResult res = Recovery.NewRecoveryBackup(Recovery.DataDirectory(Core.LocalAppData), Recovery.CacheDirectory(Core.LocalAppData), backupDir, Core.VersionLabel, true);
                        int removed = Recovery.RemoveOldAutoBackups(backupDir, 5);
                        Core.AppendLog("maintenance: automatic backup created " + Path.GetFileName(res.Path));
                        if (removed > 0) { Core.AppendLog("maintenance: removed old automatic backups " + removed); }
                    }
                    else
                    {
                        Core.AppendLog("maintenance: automatic backup not due");
                    }
                }
                catch (Exception ex)
                {
                    Core.AppendLog("maintenance: auto backup failed: " + ex.Message);
                }
                Core.AppendLog("maintenance: done");
                return 0;
            }
            catch (Exception ex)
            {
                try { Core.AppendLog("maintenance: error " + ex.Message); } catch { }
                return 1;
            }
        }

        public static Process StartMaintenanceProcess()
        {
            try
            {
                string exe = ExePath;
                if (string.IsNullOrEmpty(exe) || !File.Exists(exe))
                {
                    string candidate = Path.Combine(Core.Root, "cyberpunk-rdna2-launcher.exe");
                    if (File.Exists(candidate)) { exe = candidate; }
                }
                if (string.IsNullOrEmpty(exe) || !File.Exists(exe)) { return null; }
                string root = Core.Root;
                if (!root.EndsWith("\\")) { root = root + "\\"; }
                ProcessStartInfo psi = new ProcessStartInfo(exe, "--maintenance --root \"" + root + "\"");
                psi.UseShellExecute = false;
                psi.CreateNoWindow = true;
                psi.WindowStyle = ProcessWindowStyle.Hidden;
                psi.WorkingDirectory = Core.Root;
                return Process.Start(psi);
            }
            catch (Exception ex)
            {
                try { Core.AppendLog("WARN maintenance start: " + ex.Message); } catch { }
                return null;
            }
        }

        static int RunUi(string rootArg, string localAppDataArg)
        {
            try
            {
                Core.Init(rootArg, localAppDataArg);
                Recovery.CleanOldLauncherFiles(Core.ExeDir);
                Core.Config = Core.ReadConfig();
                if (Core.Config.Language != "fa" && Core.Config.Language != "en")
                {
                    string ui = System.Globalization.CultureInfo.CurrentUICulture.TwoLetterISOLanguageName;
                    Core.Config.Language = ui == "fa" ? "fa" : "en";
                }
                try { Core.LoadLanguage(Core.Config.Language); }
                catch { Core.Config.Language = "en"; Core.LoadLanguage("en"); }
                Core.SettingsPath = Core.ResolveSettingsPath(Core.LocalAppData);
                Core.GameDir = Core.FindGameFolder(Core.Root, Core.Config.GameDir);
                if (!string.IsNullOrEmpty(Core.GameDir))
                {
                    Core.Config.GameDir = Core.GameDir;
                    try { Core.WriteConfig(Core.Config); } catch { }
                }
                Core.AppendLog("startup: script begin root=" + Core.Root);
                try { RenderOptions.ProcessRenderMode = RenderMode.SoftwareOnly; } catch { }
                string xamlPath = FindXamlPath();
                if (xamlPath == null) { throw new Exception("Launcher XAML file cyberpunk-rdna2-launcher.xaml was not found next to the launcher (" + Core.ExeDir + ")."); }
                Core.AppendLog("startup: parsing xaml");
                string xaml = File.ReadAllText(xamlPath, Encoding.UTF8);
                Window window = null;
                try { window = (Window)System.Windows.Markup.XamlReader.Parse(xaml); }
                catch (Exception ex) { throw new Exception("Launcher XAML parse error: " + ex.Message); }
                Core.AppendLog("startup: xaml parsed");
                UiController controller = new UiController(window);
                window.ShowDialog();
                Core.AppendLog("startup: dialog-returned");
                return 0;
            }
            catch (Exception ex)
            {
                Core.AppendLog("FATAL: " + ex.Message + " | " + ex.StackTrace);
                ShowError("cyberpunk-rdna2 Launcher", "cyberpunk-rdna2 Launcher error: " + ex.Message + ". See launcher.log in %LOCALAPPDATA%\\VIctoryBogdy\\cyberpunk-rdna2-launcher for details.");
                return 1;
            }
        }
    }
}
