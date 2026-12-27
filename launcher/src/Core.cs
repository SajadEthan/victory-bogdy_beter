using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Text;
using System.Web.Script.Serialization;

namespace CyberpunkRdna2
{
    public sealed class LauncherConfig
    {
        public string Language = "";
        public string GameDir = "";
        public int AutoBackupDays = 3;
    }

    public sealed class SettingDef
    {
        public string Key;
        public string Section;
        public string LabelKey;
        public string DescKey;
        public string[] Choices;
    }

    public sealed class PresetDef
    {
        public string Name;
        public string LabelKey;
        public string DescKey;
        public List<KeyValuePair<string, string>> Values = new List<KeyValuePair<string, string>>();
    }

    public static class Core
    {
        public const string Brand = "cyberpunk-rdna2";
        public const string VersionLabel = "Core 12";
        public const string GitHubRepo = "SajadEthan/victory-bogdy_beter";
        public const string ReleasesUrl = "https://github.com/SajadEthan/victory-bogdy_beter/releases";
        public const string ReleaseApiUrl = "https://api.github.com/repos/SajadEthan/victory-bogdy_beter/releases?per_page=30";

        public static readonly string[] BenchScenes = new string[] { "city", "driving", "interior" };
        public static readonly int[] BenchDurations = new int[] { 30, 60, 90 };
        public static readonly int[] BenchRunChoices = new int[] { 1, 3 };

        public static string LocalAppData = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData);
        public static string ExeDir = "";
        public static string Root = "";
        public static string LauncherDir = "";
        public static string AssetDir = "";
        public static string LangDir = "";
        public static string ThemeSource = "";
        public static string StateDir = "";
        public static string BackupDir = "";
        public static string ConfigPath = "";
        public static string LogPath = "";
        public static string SettingsPath = "";
        public static string GameDir = "";
        public static string Lang = "en";
        public static Dictionary<string, string> Strings = new Dictionary<string, string>();
        public static LauncherConfig Config = new LauncherConfig();
        public static JavaScriptSerializer Json = new JavaScriptSerializer();
        public static bool SelfTestMode = false;

        static Core()
        {
            Json.MaxJsonLength = 64 * 1024 * 1024;
        }

        public static void UpdateStatePaths()
        {
            StateDir = Path.Combine(LocalAppData, "VIctoryBogdy", "cyberpunk-rdna2-launcher");
            BackupDir = Path.Combine(StateDir, "backups");
            ConfigPath = Path.Combine(StateDir, "config.json");
            LogPath = Path.Combine(StateDir, "launcher.log");
        }

        public static string ResolveRoot(string given)
        {
            if (!string.IsNullOrWhiteSpace(given))
            {
                string g = given.Trim().Trim('"');
                try
                {
                    if (Directory.Exists(g)) { return Path.GetFullPath(g); }
                }
                catch { }
            }
            try
            {
                if (File.Exists(Path.Combine(ExeDir, "scripts", "PLAY_AMD.ps1"))) { return ExeDir; }
                string parent = Path.GetDirectoryName(ExeDir.TrimEnd('\\'));
                if (!string.IsNullOrEmpty(parent) && File.Exists(Path.Combine(parent, "scripts", "PLAY_AMD.ps1"))) { return parent; }
            }
            catch { }
            return ExeDir;
        }

        public static void SetRoot(string given)
        {
            Root = ResolveRoot(given);
            LauncherDir = Path.Combine(Root, "launcher");
            if (!Directory.Exists(Path.Combine(LauncherDir, "lang")))
            {
                if (Directory.Exists(Path.Combine(ExeDir, "lang"))) { LauncherDir = ExeDir; }
            }
            AssetDir = Path.Combine(LauncherDir, "assets");
            LangDir = Path.Combine(LauncherDir, "lang");
            ThemeSource = Path.Combine(LauncherDir, "theme", "cyberpunk-rdna2.ini");
        }

        public static void Init(string givenRoot, string localAppDataOverride)
        {
            if (!string.IsNullOrEmpty(localAppDataOverride))
            {
                LocalAppData = localAppDataOverride;
            }
            SetRoot(givenRoot);
            UpdateStatePaths();
            SettingsPath = ResolveSettingsPath(LocalAppData);
        }

        public static string T(string key)
        {
            if (key == null) { return ""; }
            string val;
            if (Strings.TryGetValue(key, out val)) { return val; }
            return key;
        }

        public static Dictionary<string, string> ReadLanguageFile(string code)
        {
            string file = Path.Combine(LangDir, code + ".json");
            if (!File.Exists(file)) { throw new Exception("Missing language file: " + file); }
            string text = File.ReadAllText(file, Encoding.UTF8);
            Dictionary<string, object> obj = Json.Deserialize<Dictionary<string, object>>(text);
            Dictionary<string, string> map = new Dictionary<string, string>();
            foreach (KeyValuePair<string, object> p in obj)
            {
                map[p.Key] = p.Value == null ? "" : Convert.ToString(p.Value, CultureInfo.InvariantCulture);
            }
            return map;
        }

        public static void LoadLanguage(string code)
        {
            if (code != "fa") { code = "en"; }
            Lang = code;
            Strings = ReadLanguageFile(code);
        }

        public static int NormalizeAutoBackupDays(object value)
        {
            if (value != null)
            {
                int n;
                if (int.TryParse(Convert.ToString(value, CultureInfo.InvariantCulture), out n))
                {
                    if (n == 1 || n == 3 || n == 7) { return n; }
                }
            }
            return 3;
        }

        public static LauncherConfig ReadConfig()
        {
            LauncherConfig cfg = new LauncherConfig();
            try
            {
                if (File.Exists(ConfigPath))
                {
                    string raw = File.ReadAllText(ConfigPath, Encoding.UTF8);
                    Dictionary<string, object> doc = Json.Deserialize<Dictionary<string, object>>(raw);
                    if (doc != null)
                    {
                        object v;
                        if (doc.TryGetValue("language", out v) && v != null) { cfg.Language = Convert.ToString(v, CultureInfo.InvariantCulture); }
                        if (doc.TryGetValue("gameDir", out v) && v != null) { cfg.GameDir = Convert.ToString(v, CultureInfo.InvariantCulture); }
                        if (doc.TryGetValue("autoBackupDays", out v)) { cfg.AutoBackupDays = NormalizeAutoBackupDays(v); }
                    }
                }
            }
            catch { }
            return cfg;
        }

        public static void WriteConfig(LauncherConfig cfg)
        {
            Directory.CreateDirectory(StateDir);
            Dictionary<string, object> doc = new Dictionary<string, object>();
            doc["language"] = cfg.Language ?? "";
            doc["gameDir"] = cfg.GameDir ?? "";
            doc["autoBackupDays"] = NormalizeAutoBackupDays(cfg.AutoBackupDays);
            File.WriteAllText(ConfigPath, Json.Serialize(doc), new UTF8Encoding(false));
        }

        public static void AppendLog(string line)
        {
            try
            {
                Directory.CreateDirectory(StateDir);
                string stamp = DateTime.Now.ToString("yyyy-MM-dd HH:mm:ss", CultureInfo.InvariantCulture);
                File.AppendAllText(LogPath, "[" + stamp + "] " + line + "\r\n", new UTF8Encoding(false));
            }
            catch { }
        }

        public static bool TestGameFolder(string path)
        {
            if (string.IsNullOrWhiteSpace(path)) { return false; }
            try
            {
                if (!Directory.Exists(path)) { return false; }
                return File.Exists(Path.Combine(path, "game_scarlett_master.exe"));
            }
            catch { return false; }
        }

        public static string ResolveSettingsPath(string localAppData)
        {
            string data = Path.Combine(localAppData, "VIctoryBogdy", "data");
            string preferred = Path.Combine(data, "7952987A", "settings.ini");
            if (File.Exists(preferred)) { return preferred; }
            try
            {
                if (Directory.Exists(data))
                {
                    string[] dirs = Directory.GetDirectories(data);
                    Array.Sort(dirs, StringComparer.OrdinalIgnoreCase);
                    foreach (string d in dirs)
                    {
                        string candidate = Path.Combine(d, "settings.ini");
                        if (File.Exists(candidate)) { return candidate; }
                    }
                }
            }
            catch { }
            return preferred;
        }

        public static string FindGameFolder(string launcherRoot, string saved)
        {
            List<string> candidates = new List<string>();
            Action<string> add = delegate(string p)
            {
                if (string.IsNullOrWhiteSpace(p)) { return; }
                string q = p.Trim().Trim('"');
                if (!string.IsNullOrEmpty(q) && !candidates.Contains(q)) { candidates.Add(q); }
            };
            add(saved);
            add(Environment.GetEnvironmentVariable("VICTORY_GAME_DIR"));
            try
            {
                string gf = Path.Combine(launcherRoot, "game-folder.txt");
                if (File.Exists(gf)) { add(File.ReadAllText(gf).Trim()); }
            }
            catch { }
            try
            {
                string official = Path.Combine(LocalAppData, "VIctoryBogdy", "launcher", "config.json");
                if (File.Exists(official))
                {
                    Dictionary<string, object> doc = Json.Deserialize<Dictionary<string, object>>(File.ReadAllText(official, Encoding.UTF8));
                    object v;
                    if (doc != null && doc.TryGetValue("game_dir", out v) && v != null) { add(Convert.ToString(v, CultureInfo.InvariantCulture)); }
                }
            }
            catch { }
            add(launcherRoot);
            try
            {
                string parent = Path.GetDirectoryName(launcherRoot.TrimEnd('\\'));
                if (!string.IsNullOrEmpty(parent)) { add(parent); }
            }
            catch { }
            List<string> common = new List<string>();
            try
            {
                foreach (string drive in Directory.GetLogicalDrives())
                {
                    string d = drive.TrimEnd('\\');
                    if (d.Length != 2 || d[1] != ':') { continue; }
                    common.Add(d + "\\Cyberpunk 2077");
                    common.Add(d + "\\Cyberpunk2077");
                    common.Add(d + "\\Games\\Cyberpunk 2077");
                    common.Add(d + "\\Games\\Cyberpunk2077");
                    common.Add(d + "\\Games");
                    common.Add(d + "\\Game");
                    common.Add(d + "\\Program Files\\Epic Games\\Cyberpunk2077");
                    common.Add(d + "\\Program Files (x86)\\Steam\\steamapps\\common\\Cyberpunk 2077");
                    common.Add(d + "\\SteamLibrary\\steamapps\\common\\Cyberpunk 2077");
                }
            }
            catch { }
            foreach (string c in common) { add(c); }
            foreach (string c in candidates)
            {
                if (TestGameFolder(c)) { return c; }
            }
            foreach (string c in candidates)
            {
                try
                {
                    if (!Directory.Exists(c)) { continue; }
                    string[] children = Directory.GetDirectories(c);
                    int limit = Math.Min(children.Length, 40);
                    for (int i = 0; i < limit; i++)
                    {
                        string leaf = Path.GetFileName(children[i]).ToLowerInvariant();
                        if (leaf.Contains("cyberpunk") || leaf.Contains("game"))
                        {
                            if (TestGameFolder(children[i])) { return children[i]; }
                        }
                    }
                }
                catch { }
            }
            return "";
        }

        public static Dictionary<string, string> ReadIniValues(string path)
        {
            Dictionary<string, string> values = new Dictionary<string, string>();
            try
            {
                if (!File.Exists(path)) { return values; }
                string[] lines = File.ReadAllText(path).Split('\n');
                foreach (string raw in lines)
                {
                    string line = raw.Trim();
                    if (line.Length == 0 || line.StartsWith("#") || line.StartsWith(";")) { continue; }
                    if (line.StartsWith("[") && line.EndsWith("]") && line.Length > 2) { continue; }
                    int eq = line.IndexOf('=');
                    if (eq < 1) { continue; }
                    string key = line.Substring(0, eq).Trim();
                    string val = line.Substring(eq + 1).Trim();
                    int commentAt = -1;
                    int hashAt = val.IndexOf('#');
                    int semiAt = val.IndexOf(';');
                    if (hashAt >= 0) { commentAt = hashAt; }
                    if (semiAt >= 0 && (commentAt < 0 || semiAt < commentAt)) { commentAt = semiAt; }
                    if (commentAt >= 0) { val = val.Substring(0, commentAt).Trim(); }
                    if (key.Length > 0) { values[key] = val; }
                }
            }
            catch { }
            return values;
        }

        public static string BackupSettingsFile(string settingsPath, string backupDir)
        {
            try
            {
                if (!File.Exists(settingsPath)) { return null; }
                Directory.CreateDirectory(backupDir);
                string stamp = DateTime.Now.ToString("yyyyMMdd-HHmmss-fff", CultureInfo.InvariantCulture);
                string dest = Path.Combine(backupDir, "settings-" + stamp + ".ini");
                int n = 1;
                while (File.Exists(dest))
                {
                    dest = Path.Combine(backupDir, "settings-" + stamp + "-" + n.ToString(CultureInfo.InvariantCulture) + ".ini");
                    n++;
                }
                File.Copy(settingsPath, dest, true);
                return dest;
            }
            catch { return null; }
        }

        public static string UpdateSettingsFile(string settingsPath, Dictionary<string, string> updates, string backupDir)
        {
            string backup = BackupSettingsFile(settingsPath, backupDir);
            string parent = Path.GetDirectoryName(settingsPath);
            if (!string.IsNullOrEmpty(parent) && !Directory.Exists(parent)) { Directory.CreateDirectory(parent); }
            string text = File.Exists(settingsPath) ? File.ReadAllText(settingsPath) : "[picture]\r\n";
            string[] lines = text.Split('\n');
            HashSet<string> found = new HashSet<string>();
            for (int i = 0; i < lines.Length; i++)
            {
                string line = lines[i];
                bool hadCr = line.EndsWith("\r");
                if (hadCr) { line = line.Substring(0, line.Length - 1); }
                string trim = line.Trim();
                if (trim.Length == 0 || trim.StartsWith(";") || trim.StartsWith("#")) { continue; }
                if (trim.StartsWith("[") && trim.EndsWith("]") && trim.Length > 2) { continue; }
                int eq = line.IndexOf('=');
                if (eq < 1) { continue; }
                string key = line.Substring(0, eq).Trim();
                if (!updates.ContainsKey(key)) { continue; }
                string after = line.Substring(eq + 1);
                int commentAt = -1;
                int hashAt = after.IndexOf('#');
                int semiAt = after.IndexOf(';');
                if (hashAt >= 0) { commentAt = hashAt; }
                if (semiAt >= 0 && (commentAt < 0 || semiAt < commentAt)) { commentAt = semiAt; }
                string newLine = line.Substring(0, eq + 1) + " " + updates[key];
                if (commentAt >= 0) { newLine += " " + after.Substring(commentAt); }
                if (hadCr) { newLine += "\r"; }
                lines[i] = newLine;
                found.Add(key);
            }
            List<string> missing = new List<string>();
            foreach (string key in updates.Keys)
            {
                if (!found.Contains(key)) { missing.Add(key + " = " + updates[key]); }
            }
            if (missing.Count > 0)
            {
                int pictureAt = -1;
                for (int i = 0; i < lines.Length; i++)
                {
                    if (lines[i].Trim() == "[picture]") { pictureAt = i; break; }
                }
                List<string> output = new List<string>();
                if (pictureAt < 0)
                {
                    output.AddRange(lines);
                    if (output.Count > 0 && output[output.Count - 1].Trim() != "") { output.Add("\r"); }
                    output.Add("[picture]\r");
                    foreach (string row in missing) { output.Add(row + "\r"); }
                }
                else
                {
                    int insertAt = lines.Length;
                    for (int i = pictureAt + 1; i < lines.Length; i++)
                    {
                        string t = lines[i].Trim();
                        if (t.StartsWith("[") && t.EndsWith("]") && t.Length > 2) { insertAt = i; break; }
                    }
                    for (int i = 0; i < insertAt; i++) { output.Add(lines[i]); }
                    foreach (string row in missing) { output.Add(row + "\r"); }
                    for (int i = insertAt; i < lines.Length; i++) { output.Add(lines[i]); }
                }
                lines = output.ToArray();
            }
            string tmp = settingsPath + ".cyberpunk.tmp";
            File.WriteAllText(tmp, string.Join("\n", lines), new UTF8Encoding(false));
            if (File.Exists(settingsPath)) { File.Delete(settingsPath); }
            File.Move(tmp, settingsPath);
            return backup;
        }

        public static string RestoreSettingsFile(string settingsPath, string backupFile, string backupDir)
        {
            if (!File.Exists(backupFile)) { throw new Exception("Backup not found: " + backupFile); }
            string safety = BackupSettingsFile(settingsPath, backupDir);
            string parent = Path.GetDirectoryName(settingsPath);
            if (!string.IsNullOrEmpty(parent) && !Directory.Exists(parent)) { Directory.CreateDirectory(parent); }
            File.Copy(backupFile, settingsPath, true);
            return safety;
        }

        public static string InitializeCyberTheme(string launcherRoot)
        {
            List<string> folders = new List<string>();
            foreach (string name in new string[] { "BogdyMenu", "BogdyMunu" })
            {
                string candidate = Path.Combine(launcherRoot, "mods", name);
                if (Directory.Exists(candidate)) { folders.Add(candidate); }
            }
            string result = "missing";
            foreach (string mods in folders)
            {
                string theme = Path.Combine(mods, "themes", "cyberpunk-rdna2.ini");
                string settings = Path.Combine(mods, "settings.ini");
                if (!File.Exists(theme)) { continue; }
                if (!File.Exists(settings))
                {
                    File.WriteAllText(settings, "theme_file=cyberpunk-rdna2.ini\r\n", new UTF8Encoding(false));
                    result = "applied";
                    continue;
                }
                Dictionary<string, string> vals = ReadIniValues(settings);
                string current = "";
                if (vals.ContainsKey("theme_file")) { current = vals["theme_file"]; }
                if (current == "cyberpunk-rdna2.ini")
                {
                    if (result == "missing") { result = "already"; }
                    continue;
                }
                if (current != "" && current != "bogdy_neon_rosa.ini" && current != "victory_deluxe.ini")
                {
                    if (result == "missing") { result = "kept"; }
                    continue;
                }
                string text = File.ReadAllText(settings);
                string[] lines = text.Split('\n');
                bool updated = false;
                for (int i = 0; i < lines.Length; i++)
                {
                    string line = lines[i];
                    bool hadCr = line.EndsWith("\r");
                    string plain = hadCr ? line.Substring(0, line.Length - 1) : line;
                    if (plain.Trim().StartsWith("theme_file") && plain.Contains("="))
                    {
                        string cr = hadCr ? "\r" : "";
                        lines[i] = "theme_file=cyberpunk-rdna2.ini" + cr;
                        updated = true;
                    }
                }
                if (!updated)
                {
                    List<string> list = new List<string>(lines);
                    if (list.Count > 0 && list[list.Count - 1] == "")
                    {
                        list[list.Count - 1] = "theme_file=cyberpunk-rdna2.ini\r";
                    }
                    else
                    {
                        list.Add("theme_file=cyberpunk-rdna2.ini\r");
                        list.Add("");
                    }
                    lines = list.ToArray();
                }
                string backup = settings + ".bak-cyberpunk-rdna2";
                if (!File.Exists(backup)) { File.Copy(settings, backup, true); }
                string tmp = settings + ".cyberpunk.tmp";
                File.WriteAllText(tmp, string.Join("\n", lines), new UTF8Encoding(false));
                if (File.Exists(settings)) { File.Delete(settings); }
                File.Move(tmp, settings);
                result = "applied";
            }
            return result;
        }

        public static string FindPwshPath(string launcherRoot)
        {
            List<string> candidates = new List<string>();
            foreach (string var in new string[] { "ProgramW6432", "ProgramFiles", "ProgramFiles(x86)" })
            {
                string dir = Environment.GetEnvironmentVariable(var);
                if (!string.IsNullOrEmpty(dir))
                {
                    candidates.Add(Path.Combine(dir, "PowerShell", "7", "pwsh.exe"));
                }
            }
            string local = Environment.GetEnvironmentVariable("LOCALAPPDATA");
            if (!string.IsNullOrEmpty(local))
            {
                candidates.Add(Path.Combine(local, "Programs", "PowerShell", "7", "pwsh.exe"));
                candidates.Add(Path.Combine(local, "Microsoft", "PowerShell", "7", "pwsh.exe"));
                candidates.Add(Path.Combine(local, "VIctoryBogdy", "launcher", "PowerShell-7.7.1-win-x64", "pwsh.exe"));
            }
            try
            {
                string pathEnv = Environment.GetEnvironmentVariable("PATH") ?? "";
                foreach (string dir in pathEnv.Split(';'))
                {
                    if (string.IsNullOrWhiteSpace(dir)) { continue; }
                    string candidate = Path.Combine(dir.Trim(), "pwsh.exe");
                    if (File.Exists(candidate)) { candidates.Add(candidate); break; }
                }
            }
            catch { }
            foreach (string c in candidates)
            {
                try { if (!string.IsNullOrEmpty(c) && File.Exists(c)) { return c; } }
                catch { }
            }
            return null;
        }

        public static string EnsurePwshPath(string launcherRoot)
        {
            string found = FindPwshPath(launcherRoot);
            if (found != null) { return found; }
            try
            {
                string deps = Path.Combine(launcherRoot, "scripts", "START_DEPS_PS51.ps1");
                if (!File.Exists(deps)) { return null; }
                string ps = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Windows), "System32", "WindowsPowerShell", "v1.0", "powershell.exe");
                if (!File.Exists(ps)) { return null; }
                string output = Path.Combine(Path.GetTempPath(), "cyberpunk-pwsh-" + Guid.NewGuid().ToString("N") + ".txt");
                string args = "-NoProfile -ExecutionPolicy Bypass -File \"" + deps + "\" -Root \"" + launcherRoot + "\" -PwshOut \"" + output + "\" -Language en";
                System.Diagnostics.ProcessStartInfo psi = new System.Diagnostics.ProcessStartInfo(ps, args);
                psi.UseShellExecute = false;
                psi.CreateNoWindow = true;
                psi.WorkingDirectory = launcherRoot;
                using (System.Diagnostics.Process p = System.Diagnostics.Process.Start(psi))
                {
                    if (p != null) { p.WaitForExit(180000); }
                }
                string result = null;
                if (File.Exists(output))
                {
                    result = File.ReadAllText(output).Trim();
                    try { File.Delete(output); } catch { }
                }
                if (!string.IsNullOrEmpty(result) && File.Exists(result)) { return result; }
            }
            catch { }
            return null;
        }

        // ---- choices and settings definitions ----

        public static string[] A(params string[] rest)
        {
            List<string> list = new List<string>();
            list.Add("default");
            list.AddRange(rest);
            return list.ToArray();
        }

        static readonly string[] Q = A("low", "medium", "high", "ultra");
        static readonly string[] SW = A("off", "on");

        static string[] Range(int from, int to)
        {
            List<string> list = new List<string>();
            list.Add("default");
            for (int i = from; i <= to; i++) { list.Add(i.ToString(CultureInfo.InvariantCulture)); }
            return list.ToArray();
        }

        static string[] Repeat(int count, string value)
        {
            List<string> list = new List<string>();
            for (int i = 0; i < count; i++) { list.Add(value); }
            return list.ToArray();
        }

        static SettingDef Def(string key, string section, string[] choices)
        {
            SettingDef d = new SettingDef();
            d.Key = key; d.Section = section; d.LabelKey = key; d.DescKey = "desc_" + key; d.Choices = choices;
            return d;
        }

        static SettingDef DefD(string key, string section, string descKey, string[] choices)
        {
            SettingDef d = new SettingDef();
            d.Key = key; d.Section = section; d.LabelKey = key; d.DescKey = descKey; d.Choices = choices;
            return d;
        }

        static List<SettingDef> defsCache;

        public static List<SettingDef> SettingDefs()
        {
            if (defsCache != null) { return defsCache; }
            List<SettingDef> d = new List<SettingDef>();
            string[] size = A("5120x1440", "3840x2400", "3840x2160", "3840x1600", "3440x1440", "2560x1600", "2560x1440", "2560x1080", "1920x1200", "1920x1080", "1680x1050", "1664x936", "1280x800", "1280x720");
            string[] exposure = A("-2.0", "-1.5", "-1.0", "-0.75", "-0.5", "-0.25", "0.0", "+0.25", "+0.5", "+0.75", "+1.0", "+1.5", "+2.0");
            string[] density = A("0%", "10%", "25%", "40%", "50%", "65%", "75%", "85%", "100%", "125%", "150%");
            string[] drawScale = A("20%", "30%", "40%", "50%", "60%", "70%", "80%", "90%", "100%", "125%", "150%");
            string[] lod = A("0.25", "0.5", "0.75", "1", "1.5", "2", "4");
            string[] fov = Range(70, 120);
            string[] gamma = Range(0, 30);
            string[] pad = A("A", "B", "X", "Y", "LB", "RB", "LS", "RS", "View", "Menu", "Up", "Down", "Left", "Right");

            // upscale
            d.Add(Def("upscaler", "upscale", A("fsr", "xess")));
            d.Add(Def("fsr_version", "upscale", A("4", "3.1")));
            d.Add(Def("upscaler_mode", "upscale", A("native", "ultra quality", "high quality", "quality", "balanced", "performance", "ultra performance")));
            d.Add(Def("upscaler_sharpening", "upscale", A("off", "0.1", "0.2", "0.3", "0.4", "0.5", "0.6", "0.7", "0.8", "0.9", "1")));
            d.Add(Def("frame_generation", "upscale", A("off", "2x", "3x", "4x", "6x")));
            d.Add(Def("frame_generator", "upscale", A("fsr", "xess", "bogdy", "dlss")));
            d.Add(Def("fsr_hudless", "upscale", A("on", "off")));
            d.Add(Def("fsr_fg_generated", "upscale", A("1", "2", "3")));
            d.Add(Def("fg_own_multi", "upscale", A("off", "on")));
            d.Add(Def("antilag2", "upscale", A("off", "on")));
            // quality
            d.Add(DefD("ray_tracing", "quality", "desc_ray_tracing", A("off", "lite", "full", "series-s", "ps5", "ps5-pro")));
            d.Add(Def("rdna2_quality", "quality", A("auto", "on", "off")));
            d.Add(Def("image_preset", "quality", A("off", "clarity", "clarity-trees", "highest")));
            d.Add(Def("texture_detail", "quality", A("full", "1 level down", "2 levels down")));
            d.Add(Def("texture_preset", "quality", A("max", "balanced", "8gb")));
            d.Add(Def("motion_blur", "quality", A("off", "on")));
            d.Add(Def("anisotropy", "quality", A("2x", "4x", "8x", "16x")));
            d.Add(Def("resolution", "quality", size));
            d.Add(Def("display_mode", "quality", A("borderless", "windowed")));
            d.Add(Def("hdr", "quality", A("auto", "off", "on")));
            d.Add(Def("vsync", "quality", A("off", "on")));
            d.Add(Def("frame_rate", "quality", A("20", "30", "40", "60", "120", "unlimited")));
            d.Add(Def("fps_mode", "quality", A("off", "on", "max")));
            d.Add(Def("exposure", "quality", exposure));
            d.Add(Def("color_grade", "quality", A("off", "vivid", "neon", "cinematic", "cool", "warm")));
            d.Add(Def("vram_target", "quality", A("60%", "70%", "75%", "80%", "85%", "88%", "90%", "95%")));
            d.Add(Def("mip_bias", "quality", A("off", "auto-soft", "auto")));
            d.Add(Def("mip_bias_static", "quality", A("off", "-0.25", "-0.5", "-0.75", "-1")));
            d.Add(Def("first_person", "quality", A("off", "on")));
            d.Add(Def("directional_shadow_quality", "quality", Q));
            d.Add(Def("local_shadow_quality", "quality", Q));
            d.Add(Def("shadow_soft_shadows", "quality", Q));
            d.Add(Def("shadow_alpha_shadow_quality", "quality", Q));
            d.Add(Def("shadow_grass_shadows", "quality", Q));
            d.Add(Def("shadow_alpha_tinted_shadows", "quality", SW));
            d.Add(Def("shadow_long_shadows", "quality", SW));
            d.Add(Def("shadow_particle_shadows", "quality", SW));
            d.Add(Def("directional_screen_space_shadow_quality", "quality", A("0", "1", "2", "3")));
            d.Add(Def("world_height_shadow_quality", "quality", A("0", "1", "2", "3")));
            d.Add(Def("alpha_transmission", "quality", Q));
            d.Add(Def("ped_max_texture_quality", "quality", Q));
            d.Add(Def("ped_prop_max_texture_quality", "quality", Q));
            d.Add(Def("subsurface_scatter_quality", "quality", Q));
            d.Add(Def("decal_quality", "quality", Q));
            d.Add(Def("water_quality", "quality", Q));
            d.Add(Def("water_lighting_quality", "quality", Q));
            d.Add(Def("water_simulation_quality", "quality", Q));
            d.Add(Def("water_surface_wave_sim_quality", "quality", Q));
            d.Add(Def("water_tessellation_quality", "quality", Q));
            d.Add(Def("water_reflection_ssr", "quality", SW));
            d.Add(Def("water_reflection_res_x", "quality", A("256", "512", "1024", "2048")));
            d.Add(Def("water_reflection_res_y", "quality", A("128", "256", "512", "1024")));
            d.Add(Def("tex_lod_scale_buildings", "quality", A("0.25", "0.5", "0.75", "1", "1.5", "2", "4")));
            d.Add(Def("tex_lod_scale_lod", "quality", A("0.5", "1", "1.5", "2", "3", "4", "8")));
            d.Add(Def("texture_streaming_quality", "quality", Q));
            d.Add(Def("max_tex_upgrades_per_frame", "quality", A("1", "2", "5", "10", "20", "40")));
            d.Add(Def("imposter_quality", "quality", Q));
            d.Add(Def("tree_quality", "quality", Q));
            d.Add(Def("pom_quality", "quality", Q));
            d.Add(Def("lighting_quality", "quality", Q));
            d.Add(Def("global_illumination_quality", "quality", Q));
            d.Add(Def("reflection_quality", "quality", Q));
            d.Add(Def("particle_quality", "quality", Q));
            d.Add(Def("tessellation", "quality", Q));
            d.Add(Def("fur_display_quality", "quality", Q));
            d.Add(Def("deepsurface_quality", "quality", Q));
            d.Add(Def("hair_simulation_quality", "quality", Q));
            d.Add(Def("weapon_max_texture_quality", "quality", Q));
            d.Add(Def("vehicle_max_texture_quality", "quality", Q));
            d.Add(Def("vehicle_hd_count", "quality", A("0", "1", "2", "3", "4", "6", "8")));
            d.Add(Def("vehicle_lod_bias", "quality", A("-1", "-0.5", "0", "0.5", "1")));
            d.Add(Def("tex_lod_scale_global", "quality", A("0.25", "0.5", "0.75", "1", "1.5", "2", "4")));
            d.Add(Def("tex_lod_scale_hd", "quality", A("0.25", "0.5", "0.75", "1", "1.5", "2", "4")));
            d.Add(Def("tex_lod_scale_objects", "quality", A("0.25", "0.5", "0.75", "1", "1.5", "2", "4")));
            d.Add(Def("vrs_enabled", "quality", SW));
            d.Add(Def("async_compute_enabled", "quality", SW));
            d.Add(Def("transfer_queues_enabled", "quality", SW));
            // adv_display
            d.Add(Def("picture_mode", "adv_display", A("series-s-fsr", "series-s", "1080p-to-1440p", "1080p-fsr", "native-1440p", "series-x")));
            d.Add(Def("ultrawide", "adv_display", A("auto", "on", "off")));
            d.Add(Def("hdr_paper_white", "adv_display", A("80", "100", "150", "203", "250", "300", "400", "500")));
            d.Add(Def("hdr_peak_nits", "adv_display", A("400", "600", "800", "1000", "1500", "2000", "4000")));
            d.Add(Def("scaling_mode", "adv_display", A("1/1", "1/2", "2/3", "3/4", "4/5", "5/6", "7/8", "9/10", "11/12", "14/15", "29/30")));
            d.Add(Def("taa", "adv_display", A("0", "1", "2")));
            d.Add(Def("motion_blur_limit", "adv_display", A("4", "8", "12", "16", "24", "32")));
            d.Add(Def("motion_blur_scale", "adv_display", A("0.25", "0.5", "0.75", "1", "1.5", "2")));
            d.Add(Def("gamma", "adv_display", gamma));
            d.Add(Def("sync_interval", "adv_display", A("1", "2", "3", "4")));
            d.Add(Def("panel_scale", "adv_display", A("75%", "100%", "125%", "150%", "200%")));
            d.Add(Def("panel_shift", "adv_display", SW));
            d.Add(Def("start_picture", "adv_display", A("off", "on")));
            d.Add(Def("draw_scale", "adv_display", drawScale));
            d.Add(Def("crowd_density", "adv_display", density));
            d.Add(Def("traffic_density", "adv_display", density));
            d.Add(Def("antilag2_max_fps", "adv_display", A("off", "30", "40", "60", "90", "120", "144")));
            d.Add(Def("fg_own_multi_min_fps", "adv_display", A("30", "40", "50", "60", "70")));
            d.Add(Def("cpu_profile", "adv_display", A("safe", "aggressive")));
            d.Add(Def("core_v3", "adv_display", SW));
            d.Add(Def("core_v3_pipelines", "adv_display", SW));
            d.Add(Def("list_fence_early", "adv_display", A("0", "256", "512", "1024")));
            d.Add(Def("list_fence_alarm_mb", "adv_display", A("256", "512", "1024")));
            d.Add(Def("fg_vram_reserve_mb", "adv_display", A("0", "128", "256", "384", "512")));
            d.Add(Def("depth_of_field", "adv_display", A("off", "on")));
            d.Add(Def("vignette", "adv_display", A("off", "on")));
            d.Add(Def("aim_vignette", "adv_display", A("off", "on")));
            d.Add(Def("dark_edges", "adv_display", A("off", "on")));
            d.Add(Def("heat_haze", "adv_display", A("off", "on")));
            d.Add(Def("weather_fix", "adv_display", A("off", "on")));
            d.Add(Def("skip_intro", "adv_display", A("off", "on")));
            d.Add(Def("discord_presence", "adv_display", A("off", "on")));
            d.Add(Def("first_person_fov", "adv_display", fov));
            d.Add(Def("language", "adv_display", A("en", "es", "fr")));
            // adv_render
            d.Add(Def("bogdy_preset", "adv_render", A("off", "ps5")));
            d.Add(Def("host_ray_tracing", "adv_render", A("hardware", "off")));
            d.Add(Def("bvh_quality", "adv_render", Q));
            d.Add(Def("rt_directional_shadows", "adv_render", Q));
            d.Add(Def("rt_local_shadows", "adv_render", Q));
            d.Add(Def("rt_lod_light_shadows", "adv_render", SW));
            d.Add(Def("rt_dynamic_shadows", "adv_render", SW));
            d.Add(Def("mirror_quality", "adv_render", Q));
            d.Add(Def("volumetrics_quality", "adv_render", Q));
            d.Add(Def("volumetrics_lighting_quality", "adv_render", Q));
            d.Add(Def("volumetrics_raymarch_resolution_unclamped", "adv_render", SW));
            d.Add(Def("hair_gpu_memory_budget", "adv_render", Q));
            d.Add(Def("damage_models_enabled", "adv_render", SW));
            d.Add(Def("decoration_resolution_shift", "adv_render", A("0", "1", "2", "3")));
            d.Add(Def("tree_tessellation_enabled", "adv_render", SW));
            d.Add(Def("ssro_sample_count", "adv_render", A("1", "2", "4", "8")));
            d.Add(Def("map_msaa", "adv_render", SW));
            d.Add(Def("timecycle_quality", "adv_render", Q));
            d.Add(Def("lens_flares_screen_res_div_exponent", "adv_render", A("0", "1", "2", "3", "4")));
            d.Add(Def("manual_mip_bias", "adv_render", A("-2", "-1", "-0.5", "0", "0.5", "1")));
            d.Add(Def("grass_lod", "adv_render", lod));
            d.Add(Def("lod_scale", "adv_render", lod));
            d.Add(Def("small_cull_threshold", "adv_render", A("0", "0.5", "1", "2", "4")));
            d.Add(Def("tex_lod_scale_mat_high", "adv_render", A("0.0625", "0.125", "0.1875", "0.25", "0.375", "0.5", "1")));
            d.Add(Def("tex_lod_scale_mat_med", "adv_render", A("0.125", "0.25", "0.375", "0.5", "0.75", "1", "2")));
            d.Add(Def("tex_lod_scale_mat_low", "adv_render", lod));
            d.Add(Def("tex_lod_scale_orphan_hd", "adv_render", lod));
            d.Add(Def("tex_lod_scale_slod1", "adv_render", A("1", "2", "3", "4", "6", "8", "16")));
            d.Add(Def("tex_lod_scale_slod2", "adv_render", A("2", "4", "6", "8", "12", "16", "32")));
            d.Add(Def("tex_lod_scale_slod3", "adv_render", A("4", "8", "12", "16", "24", "32", "64")));
            d.Add(Def("tex_lod_scale_slod4", "adv_render", A("8", "16", "24", "32", "48", "64", "128")));
            // adv_system
            d.Add(Def("ds_triggers", "adv_system", A("on", "off", "auto")));
            d.Add(Def("ds_haptics", "adv_system", A("auto", "on", "off")));
            d.Add(Def("ds_lightbar", "adv_system", A("blue", "red", "amber", "magenta", "white", "off")));
            d.Add(Def("ds_strength_left", "adv_system", A("strong", "medium", "weak", "off")));
            d.Add(Def("ds_strength_right", "adv_system", A("medium", "strong", "weak", "off")));
            foreach (string padKey in new string[] { "pad_a", "pad_b", "pad_x", "pad_y", "pad_lb", "pad_rb", "pad_ls", "pad_rs", "pad_view", "pad_menu", "pad_up", "pad_down", "pad_left", "pad_right" })
            {
                d.Add(DefD(padKey, "adv_system", "desc_pad_button", pad));
            }
            defsCache = d;
            return d;
        }

        static Dictionary<string, PresetDef> presetsCache;

        public static Dictionary<string, PresetDef> Presets()
        {
            if (presetsCache != null) { return presetsCache; }
            Dictionary<string, PresetDef> map = new Dictionary<string, PresetDef>();
            PresetDef s = new PresetDef();
            s.Name = "series-s"; s.LabelKey = "preset_series_s"; s.DescKey = "preset_series_s_desc";
            s.Values.Add(new KeyValuePair<string, string>("ray_tracing", "series-s"));
            s.Values.Add(new KeyValuePair<string, string>("image_preset", "clarity"));
            s.Values.Add(new KeyValuePair<string, string>("upscaler", "fsr"));
            s.Values.Add(new KeyValuePair<string, string>("fsr_version", "4"));
            s.Values.Add(new KeyValuePair<string, string>("upscaler_mode", "balanced"));
            s.Values.Add(new KeyValuePair<string, string>("upscaler_sharpening", "0.2"));
            s.Values.Add(new KeyValuePair<string, string>("frame_generation", "2x"));
            s.Values.Add(new KeyValuePair<string, string>("frame_generator", "fsr"));
            s.Values.Add(new KeyValuePair<string, string>("fsr_hudless", "on"));
            s.Values.Add(new KeyValuePair<string, string>("texture_detail", "1 level down"));
            s.Values.Add(new KeyValuePair<string, string>("motion_blur", "off"));
            s.Values.Add(new KeyValuePair<string, string>("anisotropy", "16x"));
            map["series-s"] = s;
            PresetDef p5 = new PresetDef();
            p5.Name = "ps5"; p5.LabelKey = "preset_ps5"; p5.DescKey = "preset_ps5_desc";
            p5.Values.Add(new KeyValuePair<string, string>("ray_tracing", "ps5"));
            p5.Values.Add(new KeyValuePair<string, string>("image_preset", "highest"));
            p5.Values.Add(new KeyValuePair<string, string>("upscaler", "fsr"));
            p5.Values.Add(new KeyValuePair<string, string>("fsr_version", "4"));
            p5.Values.Add(new KeyValuePair<string, string>("upscaler_mode", "quality"));
            p5.Values.Add(new KeyValuePair<string, string>("upscaler_sharpening", "0.2"));
            p5.Values.Add(new KeyValuePair<string, string>("frame_generation", "2x"));
            p5.Values.Add(new KeyValuePair<string, string>("frame_generator", "fsr"));
            p5.Values.Add(new KeyValuePair<string, string>("fsr_hudless", "on"));
            p5.Values.Add(new KeyValuePair<string, string>("texture_detail", "full"));
            p5.Values.Add(new KeyValuePair<string, string>("motion_blur", "off"));
            p5.Values.Add(new KeyValuePair<string, string>("anisotropy", "16x"));
            map["ps5"] = p5;
            PresetDef pro = new PresetDef();
            pro.Name = "ps5-pro"; pro.LabelKey = "preset_ps5_pro"; pro.DescKey = "preset_ps5_pro_desc";
            pro.Values.Add(new KeyValuePair<string, string>("ray_tracing", "ps5-pro"));
            pro.Values.Add(new KeyValuePair<string, string>("image_preset", "highest"));
            pro.Values.Add(new KeyValuePair<string, string>("upscaler", "fsr"));
            pro.Values.Add(new KeyValuePair<string, string>("fsr_version", "4"));
            pro.Values.Add(new KeyValuePair<string, string>("upscaler_mode", "ultra quality"));
            pro.Values.Add(new KeyValuePair<string, string>("upscaler_sharpening", "0.2"));
            pro.Values.Add(new KeyValuePair<string, string>("frame_generation", "2x"));
            pro.Values.Add(new KeyValuePair<string, string>("frame_generator", "fsr"));
            pro.Values.Add(new KeyValuePair<string, string>("fsr_hudless", "on"));
            pro.Values.Add(new KeyValuePair<string, string>("texture_detail", "full"));
            pro.Values.Add(new KeyValuePair<string, string>("motion_blur", "off"));
            pro.Values.Add(new KeyValuePair<string, string>("anisotropy", "16x"));
            map["ps5-pro"] = pro;
            presetsCache = map;
            return map;
        }

        public static string ChoiceLabelKey(string value)
        {
            switch (value)
            {
                case "default": return "value_default";
                case "off": return "value_off";
                case "on": return "value_on";
                case "auto": return "value_auto";
                case "low": return "value_low";
                case "medium": return "value_medium";
                case "high": return "value_high";
                case "ultra": return "value_ultra";
                case "windowed": return "value_windowed";
                case "borderless": return "value_borderless";
                case "unlimited": return "value_unlimited";
                case "max": return "value_max";
                case "full": return "value_full";
                case "lite": return "value_lite";
                case "clarity": return "value_clarity";
                case "clarity-trees": return "value_clarity_trees";
                case "highest": return "value_highest";
                case "series-s": return "value_series_s";
                case "ps5": return "value_ps5";
                case "ps5-pro": return "value_ps5_pro";
                case "ultra quality": return "value_ultra_quality";
                case "high quality": return "value_high_quality";
                case "quality": return "value_quality";
                case "balanced": return "value_balanced";
                case "performance": return "value_performance";
                case "ultra performance": return "value_ultra_performance";
                case "native": return "value_native";
                case "1 level down": return "value_1_level_down";
                case "2 levels down": return "value_2_levels_down";
                case "fsr": return "value_fsr";
                case "xess": return "value_xess";
                case "bogdy": return "value_bogdy";
                case "dlss": return "value_dlss";
                case "2x": return "value_2x";
                case "3x": return "value_3x";
                case "4x": return "value_4x";
                case "6x": return "value_6x";
                case "safe": return "value_safe";
                case "aggressive": return "value_aggressive";
                case "hardware": return "value_hardware";
                case "strong": return "value_strong";
                case "weak": return "value_weak";
                case "blue": return "value_blue";
                case "red": return "value_red";
                case "amber": return "value_amber";
                case "magenta": return "value_magenta";
                case "white": return "value_white";
                case "vivid": return "value_vivid";
                case "neon": return "value_neon";
                case "cinematic": return "value_cinematic";
                case "cool": return "value_cool";
                case "warm": return "value_warm";
            }
            return null;
        }

        public static string FormatChoice(string value)
        {
            string key = ChoiceLabelKey(value);
            if (!string.IsNullOrEmpty(key)) { return T(key); }
            return value;
        }

        // ---- generic helpers ----

        public static string FormatText(string template, params object[] values)
        {
            if (values == null || values.Length == 0) { return template; }
            try { return string.Format(CultureInfo.InvariantCulture, template, values); }
            catch { return template; }
        }

        public static double ToDouble(object value)
        {
            if (value == null) { return 0.0; }
            if (value is double) { return (double)value; }
            if (value is float) { return (double)(float)value; }
            if (value is decimal) { return (double)(decimal)value; }
            if (value is long) { return (double)(long)value; }
            if (value is int) { return (double)(int)value; }
            double d;
            string s = Convert.ToString(value, CultureInfo.InvariantCulture);
            if (double.TryParse(s, NumberStyles.Float, CultureInfo.InvariantCulture, out d)) { return d; }
            if (double.TryParse(s, NumberStyles.Float, CultureInfo.CurrentCulture, out d)) { return d; }
            return 0.0;
        }

        public static long ToInt64(object value)
        {
            if (value == null) { return 0; }
            try
            {
                if (value is long) { return (long)value; }
                if (value is int) { return (int)value; }
                if (value is decimal) { return (long)(decimal)value; }
                if (value is double) { return (long)(double)value; }
                long l;
                if (long.TryParse(Convert.ToString(value, CultureInfo.InvariantCulture), out l)) { return l; }
            }
            catch { }
            return 0;
        }

        public static int ToInt(object value)
        {
            return (int)ToInt64(value);
        }

        public static bool ToBool(object value)
        {
            if (value == null) { return false; }
            if (value is bool) { return (bool)value; }
            string s = Convert.ToString(value, CultureInfo.InvariantCulture);
            return s == "1" || s.Equals("true", StringComparison.OrdinalIgnoreCase);
        }

        public static string FormatInv(object value, int digits)
        {
            if (value == null) { return ""; }
            double d;
            if (value is double || value is float || value is decimal || value is int || value is long)
            {
                d = ToDouble(value);
            }
            else
            {
                string s = Convert.ToString(value, CultureInfo.InvariantCulture);
                if (!double.TryParse(s, NumberStyles.Float, CultureInfo.InvariantCulture, out d))
                {
                    if (!double.TryParse(s, NumberStyles.Float, CultureInfo.CurrentCulture, out d)) { return s; }
                }
            }
            if (digits <= 0) { return Math.Round(d, 0).ToString("0", CultureInfo.InvariantCulture); }
            string fmt = "0." + new string('0', digits);
            return Math.Round(d, digits).ToString(fmt, CultureInfo.InvariantCulture);
        }

        public static string FormatDelta(double delta, int digits)
        {
            string sign = delta > 0 ? "+" : "";
            return sign + FormatInv(delta, digits);
        }

        public static string FormatBenchValue(object value, int digits, string unit, bool allowZero)
        {
            if (value == null) { return "N/A"; }
            double d;
            string s = value is string ? (string)value : Convert.ToString(value, CultureInfo.InvariantCulture);
            if (value is double || value is float || value is decimal || value is int || value is long)
            {
                d = ToDouble(value);
            }
            else if (!double.TryParse(s, NumberStyles.Float, CultureInfo.InvariantCulture, out d))
            {
                return "N/A";
            }
            if (digits == 0 && d <= 0 && !allowZero) { return "N/A"; }
            if (!string.IsNullOrEmpty(unit) && d <= 0 && !allowZero) { return "N/A"; }
            return FormatInv(d, digits) + unit;
        }

        public static string FormatShortDate(string value)
        {
            if (string.IsNullOrWhiteSpace(value)) { return "-"; }
            string text = value;
            if (text.Length >= 19) { text = text.Substring(0, 19); }
            return text.Replace('T', ' ');
        }

        public static void OpenFolderPath(string path)
        {
            if (string.IsNullOrWhiteSpace(path)) { return; }
            if (!Directory.Exists(path)) { Directory.CreateDirectory(path); }
            System.Diagnostics.Process.Start(new System.Diagnostics.ProcessStartInfo("explorer.exe", "\"" + path + "\"") { UseShellExecute = true });
        }

        public static object Prop(object obj, string name, object def)
        {
            if (obj == null) { return def; }
            Dictionary<string, object> d = obj as Dictionary<string, object>;
            if (d != null)
            {
                object v;
                if (d.TryGetValue(name, out v)) { return v; }
                return def;
            }
            return def;
        }

        public static Dictionary<string, object> AsDict(object obj)
        {
            Dictionary<string, object> d = obj as Dictionary<string, object>;
            return d ?? new Dictionary<string, object>();
        }

        public static List<Dictionary<string, object>> AsDictList(object obj)
        {
            List<Dictionary<string, object>> list = new List<Dictionary<string, object>>();
            System.Collections.IEnumerable en = obj as System.Collections.IEnumerable;
            if (en == null || obj is string) { return list; }
            foreach (object item in en)
            {
                Dictionary<string, object> d = item as Dictionary<string, object>;
                if (d != null) { list.Add(d); }
            }
            return list;
        }

        public static string GetString(Dictionary<string, object> d, string key, string def)
        {
            if (d == null) { return def; }
            object v;
            if (d.TryGetValue(key, out v) && v != null) { return Convert.ToString(v, CultureInfo.InvariantCulture); }
            return def;
        }

        public static string CurrentSettingsSummary()
        {
            Dictionary<string, string> vals = ReadIniValues(SettingsPath);
            string[] keys = new string[] { "ray_tracing", "rdna2_quality", "upscaler", "fsr_version", "upscaler_mode", "frame_generation", "frame_generator", "fsr_hudless", "image_preset", "texture_detail" };
            List<string> parts = new List<string>();
            foreach (string k in keys)
            {
                string v = vals.ContainsKey(k) ? vals[k] : "default";
                parts.Add(k + "=" + v);
            }
            return string.Join(" ", parts.ToArray());
        }
    }
}
