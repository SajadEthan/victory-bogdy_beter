using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.IO.Compression;
using System.Security.Cryptography;
using System.Text;

namespace CyberpunkRdna2
{
    public sealed class CrashInfo
    {
        public bool Detected;
        public string LogPath = "";
        public long? ExitCode;
        public string ExitHex = "";
        public List<string> Markers = new List<string>();
        public List<string> Excerpt = new List<string>();
        public bool Dred;
    }

    public sealed class BackupResult
    {
        public string Path = "";
        public int DataFiles;
        public int CacheFiles;
        public bool Auto;
    }

    public sealed class UpdateInstallResult
    {
        public List<string> Installed = new List<string>();
        public string PreUpdateDir = "";
        public string StagingDir = "";
    }

    public static class Recovery
    {
        public static readonly string[] VersionItems = new string[]
        {
            "victory-amd.exe", "build-info.json", "release-info.json", "shader-replace", "shader-replace-amd", "scripts",
            "cyberpunk-rdna2-launcher.exe", "cyberpunk-rdna2-launcher.xaml", "cyberpunk-rdna2-launcher.ps1", "CYBERPUNK-RDNA2-LAUNCHER.cmd", "launcher",
            "mods\\BogdyMenu\\themes\\cyberpunk-rdna2.ini", "mods\\BogdyMenu\\themes\\cyberpunk-rdna2",
            "mods\\BogdyMunu\\themes\\cyberpunk-rdna2.ini", "mods\\BogdyMunu\\themes\\cyberpunk-rdna2"
        };

        public static string LogsDirectory(string localAppData)
        {
            return System.IO.Path.Combine(localAppData, "VIctoryBogdy", "amd-preload-v1", "logs");
        }

        public static string DataDirectory(string localAppData)
        {
            return System.IO.Path.Combine(localAppData, "VIctoryBogdy", "data");
        }

        public static string CacheDirectory(string localAppData)
        {
            string homeDir = System.IO.Path.Combine(localAppData, "VIctoryBogdy");
            string note = System.IO.Path.Combine(homeDir, "launcher-cache-dir.txt");
            try
            {
                if (File.Exists(note))
                {
                    string chosen = File.ReadAllText(note).Trim();
                    if (!string.IsNullOrEmpty(chosen) && System.IO.Path.GetFileName(chosen) == "bogdy-cache" && Directory.Exists(System.IO.Path.GetDirectoryName(chosen)))
                    {
                        return chosen;
                    }
                }
            }
            catch { }
            return System.IO.Path.Combine(homeDir, "bogdy-cache");
        }

        public static void CopyPath(string from, string to)
        {
            if (Directory.Exists(from))
            {
                Directory.CreateDirectory(to);
                foreach (string file in Directory.GetFiles(from, "*", SearchOption.AllDirectories))
                {
                    string rel = file.Substring(from.TrimEnd('\\', '/').Length).TrimStart('\\', '/');
                    string target = System.IO.Path.Combine(to, rel);
                    string parent = System.IO.Path.GetDirectoryName(target);
                    if (!string.IsNullOrEmpty(parent)) { Directory.CreateDirectory(parent); }
                    File.Copy(file, target, true);
                }
            }
            else if (File.Exists(from))
            {
                string parent = System.IO.Path.GetDirectoryName(to);
                if (!string.IsNullOrEmpty(parent)) { Directory.CreateDirectory(parent); }
                File.Copy(from, to, true);
            }
        }

        public static void RemovePath(string path)
        {
            try
            {
                if (Directory.Exists(path)) { Directory.Delete(path, true); }
                else if (File.Exists(path)) { File.Delete(path); }
            }
            catch { }
        }

        // Replaces dest with src; a running exe (this launcher) is moved aside instead of deleted.
        public static void ReplacePath(string from, string to)
        {
            if (!File.Exists(from) && !Directory.Exists(from)) { return; }
            string parent = System.IO.Path.GetDirectoryName(to);
            if (!string.IsNullOrEmpty(parent)) { Directory.CreateDirectory(parent); }
            if (Directory.Exists(to))
            {
                Directory.Delete(to, true);
            }
            else if (File.Exists(to))
            {
                try { File.Delete(to); }
                catch
                {
                    string aside = to + ".old-" + Guid.NewGuid().ToString("N").Substring(0, 8);
                    File.Move(to, aside);
                }
            }
            CopyPath(from, to);
        }

        public static void CleanOldLauncherFiles(string exeDir)
        {
            try
            {
                if (!Directory.Exists(exeDir)) { return; }
                foreach (string file in Directory.GetFiles(exeDir, "*.old-*"))
                {
                    try { File.Delete(file); } catch { }
                }
            }
            catch { }
        }

        public static List<string> CrashMarkers(string text, out List<string> excerpt)
        {
            List<string> markers = new List<string>();
            List<string> excerptLines = new List<string>();
            string[] patterns = new string[] { "DXGI_ERROR_DEVICE_REMOVED", "DXGI_ERROR_DEVICE_HUNG", "DXGI_ERROR_DEVICE_RESET", "0x887A0005", "0x887A0006", "host GPU device removed", "stall: no frame begun", "PageFault", "page fault", "DRED", "DEVICE_HUNG", "MAKE_RESIDENT" };
            string[] dredPatterns = new string[] { "DRED", "PageFault", "page fault", "DEVICE_REMOVED", "DEVICE_HUNG", "0x887A0005", "0x887A0006", "host GPU device removed", "stall: no frame begun", "breadcrumb", "DeviceRemovedReason" };
            string[] lines = (text ?? "").Split('\n');
            foreach (string raw in lines)
            {
                string line = raw.Trim();
                if (line.Length == 0) { continue; }
                bool hit = false;
                foreach (string p in patterns)
                {
                    if (line.IndexOf(p, StringComparison.OrdinalIgnoreCase) >= 0) { hit = true; break; }
                }
                if (hit)
                {
                    if (markers.Count < 12 && !markers.Contains(line)) { markers.Add(line); }
                    if (excerptLines.Count < 80) { excerptLines.Add(line); }
                    continue;
                }
                foreach (string p in dredPatterns)
                {
                    if (line.IndexOf(p, StringComparison.OrdinalIgnoreCase) >= 0)
                    {
                        if (excerptLines.Count < 80) { excerptLines.Add(line); }
                        break;
                    }
                }
            }
            excerpt = excerptLines;
            return markers;
        }

        public static bool TestCrashExitCode(object code)
        {
            if (code == null) { return false; }
            long masked = Core.ToInt64(code);
            if (masked < 0) { masked += 4294967296L; }
            return masked != 0 && masked != 3221225786L;
        }

        static string ReadTail(string path, int maxBytes)
        {
            try
            {
                using (FileStream fs = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite))
                {
                    long start = Math.Max(0, fs.Length - maxBytes);
                    fs.Position = start;
                    int count = (int)(fs.Length - start);
                    byte[] buf = new byte[count];
                    int read = fs.Read(buf, 0, count);
                    return Encoding.UTF8.GetString(buf, 0, read);
                }
            }
            catch { return ""; }
        }

        static bool HasDred(string text)
        {
            string[] needles = new string[] { "DRED", "PageFault", "page fault", "DEVICE_HUNG", "DEVICE_REMOVED", "0x887A000" };
            foreach (string n in needles)
            {
                if (text.IndexOf(n, StringComparison.OrdinalIgnoreCase) >= 0) { return true; }
            }
            return false;
        }

        public static CrashInfo FindLatestCrash(string logsDir, DateTime since)
        {
            CrashInfo empty = new CrashInfo();
            try
            {
                if (!Directory.Exists(logsDir)) { return empty; }
                List<FileInfo> files = new List<FileInfo>();
                foreach (string f in Directory.GetFiles(logsDir, "*-runtime.log"))
                {
                    FileInfo fi = new FileInfo(f);
                    if (fi.LastWriteTime >= since) { files.Add(fi); }
                }
                files.Sort(delegate(FileInfo a, FileInfo b) { return b.LastWriteTime.CompareTo(a.LastWriteTime); });
                if (files.Count > 5) { files = files.GetRange(0, 5); }
                CrashInfo latest = null;
                foreach (FileInfo log in files)
                {
                    string tail = ReadTail(log.FullName, 2 * 1024 * 1024);
                    List<string> excerpt;
                    List<string> markers = CrashMarkers(tail, out excerpt);
                    long? exitCode = null;
                    string exitHex = "";
                    try
                    {
                        string exitPath = log.FullName + ".exit.json";
                        if (File.Exists(exitPath))
                        {
                            Dictionary<string, object> ex = Core.Json.Deserialize<Dictionary<string, object>>(File.ReadAllText(exitPath, Encoding.UTF8));
                            if (ex != null)
                            {
                                if (ex.ContainsKey("ExitCode")) { exitCode = Core.ToInt64(ex["ExitCode"]); }
                                if (ex.ContainsKey("ExitCodeHex")) { exitHex = Convert.ToString(ex["ExitCodeHex"], CultureInfo.InvariantCulture); }
                            }
                        }
                    }
                    catch { }
                    bool nonZero = TestCrashExitCode(exitCode);
                    CrashInfo info = new CrashInfo();
                    info.Detected = markers.Count > 0 || nonZero;
                    info.LogPath = log.FullName;
                    info.ExitCode = exitCode;
                    info.ExitHex = exitHex;
                    info.Markers = markers;
                    info.Excerpt = excerpt;
                    info.Dred = HasDred(tail);
                    if (latest == null) { latest = info; }
                    if (info.Detected) { return info; }
                }
                if (latest != null) { return latest; }
            }
            catch { }
            return empty;
        }

        public static string NewCrashReport(CrashInfo crash, string stateDir, string gameDir, string launcherVersion, string settingsSummary, string gpuName)
        {
            if (crash == null || !crash.Detected) { return null; }
            try
            {
                string dir = System.IO.Path.Combine(stateDir, "recovery", "reports");
                Directory.CreateDirectory(dir);
                string baseName = System.IO.Path.GetFileNameWithoutExtension(System.IO.Path.GetFileName(crash.LogPath ?? ""));
                if (string.IsNullOrWhiteSpace(baseName)) { baseName = DateTime.Now.ToString("yyyyMMdd-HHmmss", CultureInfo.InvariantCulture); }
                string report = System.IO.Path.Combine(dir, "crash-" + baseName + ".txt");
                if (File.Exists(report)) { return report; }
                List<string> lines = new List<string>();
                lines.Add("cyberpunk-rdna2 automatic crash / DRED report");
                lines.Add("Generated: " + DateTime.Now.ToString("o", CultureInfo.InvariantCulture));
                lines.Add("Launcher: " + launcherVersion);
                lines.Add("Game folder: " + gameDir);
                lines.Add("GPU: " + gpuName);
                lines.Add("Log: " + crash.LogPath);
                lines.Add("Detected crash/DRED: " + crash.Detected.ToString().ToLowerInvariant());
                lines.Add("DRED markers: " + crash.Dred.ToString().ToLowerInvariant());
                if (crash.ExitCode.HasValue) { lines.Add("Exit code: " + crash.ExitCode.Value.ToString(CultureInfo.InvariantCulture) + " " + crash.ExitHex); }
                lines.Add("Markers:");
                foreach (string m in crash.Markers) { lines.Add("  " + m); }
                lines.Add("Settings snapshot:");
                lines.Add("  " + settingsSummary);
                lines.Add("Log excerpt:");
                foreach (string l in crash.Excerpt) { lines.Add("  " + l); }
                File.WriteAllText(report, string.Join("\r\n", lines.ToArray()) + "\r\n", new UTF8Encoding(false));
                try
                {
                    Dictionary<string, object> json = new Dictionary<string, object>();
                    json["generated"] = DateTime.Now.ToString("o", CultureInfo.InvariantCulture);
                    json["launcher"] = launcherVersion;
                    json["game_folder"] = gameDir;
                    json["gpu"] = gpuName;
                    json["log"] = crash.LogPath;
                    json["detected"] = crash.Detected;
                    json["dred"] = crash.Dred;
                    json["exit_code"] = crash.ExitCode.HasValue ? (object)crash.ExitCode.Value : null;
                    json["exit_hex"] = crash.ExitHex;
                    json["markers"] = crash.Markers;
                    json["excerpt"] = crash.Excerpt;
                    json["settings"] = settingsSummary;
                    File.WriteAllText(System.IO.Path.ChangeExtension(report, ".json"), Core.Json.Serialize(json), new UTF8Encoding(false));
                }
                catch { }
                return report;
            }
            catch { return null; }
        }

        public static Dictionary<string, object> CrashScan(DateTime since, long? exitCode, string stateDir, string gameDir, string versionLabel)
        {
            CrashInfo crash = FindLatestCrash(LogsDirectory(Core.LocalAppData), since);
            if (!crash.Detected && TestCrashExitCode(exitCode))
            {
                long masked = exitCode.Value;
                if (masked < 0) { masked += 4294967296L; }
                string hex = "0x" + ((uint)(masked & 0xFFFFFFFFL)).ToString("X8", CultureInfo.InvariantCulture);
                crash.Detected = true;
                crash.ExitCode = exitCode.Value;
                crash.ExitHex = hex;
                crash.Markers = new List<string>(new string[] { "process exit code " + exitCode.Value.ToString(CultureInfo.InvariantCulture) + " (" + hex + ")" });
                crash.Excerpt = new List<string>();
                crash.Dred = false;
            }
            if (!crash.Detected) { return null; }
            GpuInfo gpu = Bench.GetGpuInfo();
            string report = NewCrashReport(crash, stateDir, gameDir, versionLabel, Core.CurrentSettingsSummary(), gpu.Name);
            Dictionary<string, object> result = new Dictionary<string, object>();
            result["Report"] = report;
            result["Crash"] = crash;
            return result;
        }

        static int AddDirectoryToZip(ZipArchive zip, string sourceDir, string prefix)
        {
            if (string.IsNullOrEmpty(sourceDir) || !Directory.Exists(sourceDir)) { return 0; }
            string root = System.IO.Path.GetFullPath(sourceDir).TrimEnd('\\', '/');
            int count = 0;
            try
            {
                foreach (string file in Directory.GetFiles(sourceDir, "*", SearchOption.AllDirectories))
                {
                    try
                    {
                        string rel = file.Substring(root.Length).TrimStart('\\', '/').Replace('\\', '/');
                        string entryName = prefix + "/" + rel;
                        ZipArchiveEntry entry = zip.CreateEntry(entryName, CompressionLevel.Fastest);
                        using (Stream output = entry.Open())
                        using (FileStream input = File.OpenRead(file))
                        {
                            input.CopyTo(output);
                        }
                        count++;
                    }
                    catch { }
                }
            }
            catch { }
            return count;
        }

        public static BackupResult NewRecoveryBackup(string dataDir, string cacheDir, string backupDir, string versionLabel, bool auto)
        {
            Directory.CreateDirectory(backupDir);
            string stamp = DateTime.Now.ToString("yyyyMMdd-HHmmss-fff", CultureInfo.InvariantCulture);
            string zipPath = System.IO.Path.Combine(backupDir, (auto ? "recovery-auto-" : "recovery-") + stamp + ".zip");
            int dataCount = 0;
            int cacheCount = 0;
            using (ZipArchive zip = ZipFile.Open(zipPath, ZipArchiveMode.Create))
            {
                dataCount = AddDirectoryToZip(zip, dataDir, "data");
                cacheCount = AddDirectoryToZip(zip, cacheDir, "cache");
                Dictionary<string, object> manifest = new Dictionary<string, object>();
                manifest["schema"] = 1;
                manifest["created"] = DateTime.Now.ToString("o", CultureInfo.InvariantCulture);
                manifest["version"] = versionLabel;
                manifest["auto"] = auto;
                manifest["data_path"] = dataDir;
                manifest["cache_path"] = cacheDir;
                manifest["data_files"] = dataCount;
                manifest["cache_files"] = cacheCount;
                ZipArchiveEntry entry = zip.CreateEntry("backup.json");
                using (StreamWriter writer = new StreamWriter(entry.Open(), new UTF8Encoding(false)))
                {
                    writer.Write(Core.Json.Serialize(manifest));
                }
            }
            BackupResult res = new BackupResult();
            res.Path = zipPath;
            res.DataFiles = dataCount;
            res.CacheFiles = cacheCount;
            res.Auto = auto;
            return res;
        }

        public static int RestoreRecoveryBackup(string zipPath, string dataDir, string cacheDir)
        {
            if (!File.Exists(zipPath)) { throw new Exception("Backup not found: " + zipPath); }
            string stamp = DateTime.Now.ToString("yyyyMMdd-HHmmss-fff", CultureInfo.InvariantCulture);
            List<KeyValuePair<string, string>> renamed = new List<KeyValuePair<string, string>>();
            foreach (string dir in new string[] { dataDir, cacheDir })
            {
                try
                {
                    if (Directory.Exists(dir))
                    {
                        string bak = dir + ".before-restore-" + stamp;
                        Directory.Move(dir, bak);
                        renamed.Add(new KeyValuePair<string, string>(dir, bak));
                    }
                }
                catch { }
            }
            int count = 0;
            try
            {
                using (ZipArchive zip = ZipFile.OpenRead(zipPath))
                {
                    foreach (ZipArchiveEntry entry in zip.Entries)
                    {
                        string name = entry.FullName.Replace('\\', '/');
                        if (name == "backup.json" || name.EndsWith("/")) { continue; }
                        string root = null;
                        string rest = null;
                        if (name.StartsWith("data/")) { root = dataDir; rest = name.Substring(5); }
                        else if (name.StartsWith("cache/")) { root = cacheDir; rest = name.Substring(6); }
                        else { continue; }
                        if (string.IsNullOrWhiteSpace(rest) || rest.Contains("..")) { continue; }
                        string target = System.IO.Path.Combine(root, rest.Replace('/', '\\'));
                        string fullRoot = System.IO.Path.GetFullPath(root + "\\");
                        string fullTarget = System.IO.Path.GetFullPath(target);
                        if (!fullTarget.StartsWith(fullRoot, StringComparison.OrdinalIgnoreCase)) { continue; }
                        string parent = System.IO.Path.GetDirectoryName(fullTarget);
                        if (!string.IsNullOrEmpty(parent)) { Directory.CreateDirectory(parent); }
                        using (Stream input = entry.Open())
                        using (FileStream output = File.Create(fullTarget))
                        {
                            input.CopyTo(output);
                        }
                        count++;
                    }
                }
            }
            catch
            {
                foreach (KeyValuePair<string, string> pair in renamed)
                {
                    try
                    {
                        RemovePath(pair.Key);
                        if (Directory.Exists(pair.Value)) { Directory.Move(pair.Value, pair.Key); }
                    }
                    catch { }
                }
                throw;
            }
            return count;
        }

        public static Dictionary<string, object> BackupInfo(string zipPath)
        {
            try
            {
                using (ZipArchive zip = ZipFile.OpenRead(zipPath))
                {
                    foreach (ZipArchiveEntry entry in zip.Entries)
                    {
                        if (entry.FullName == "backup.json")
                        {
                            using (StreamReader reader = new StreamReader(entry.Open(), Encoding.UTF8))
                            {
                                string text = reader.ReadToEnd();
                                if (!string.IsNullOrEmpty(text))
                                {
                                    return Core.Json.Deserialize<Dictionary<string, object>>(text);
                                }
                            }
                        }
                    }
                }
            }
            catch { }
            return null;
        }

        public static int CopyVersionFiles(string sourceRoot, string destDir, bool includeLegacy)
        {
            Directory.CreateDirectory(destDir);
            int count = 0;
            bool hasMenu = Directory.Exists(System.IO.Path.Combine(sourceRoot, "mods", "BogdyMenu"));
            foreach (string rel in VersionItems)
            {
                if (!includeLegacy && rel.StartsWith("mods\\BogdyMunu") && hasMenu) { continue; }
                string from = System.IO.Path.Combine(sourceRoot, rel);
                if (!File.Exists(from) && !Directory.Exists(from)) { continue; }
                string to = System.IO.Path.Combine(destDir, rel);
                CopyPath(from, to);
                count++;
            }
            return count;
        }

        public static Dictionary<string, object> SaveHealthySnapshot(string launcherRoot, string stateDir, string versionLabel)
        {
            string healthy = System.IO.Path.Combine(stateDir, "healthy");
            string temp = System.IO.Path.Combine(stateDir, "healthy.new-" + Guid.NewGuid().ToString("N"));
            string files = System.IO.Path.Combine(temp, "files");
            int count = CopyVersionFiles(launcherRoot, files, false);
            if (count == 0) { throw new Exception("No version files found to snapshot."); }
            object buildInfo = null;
            try
            {
                string bi = System.IO.Path.Combine(launcherRoot, "build-info.json");
                if (File.Exists(bi)) { buildInfo = Core.Json.Deserialize<Dictionary<string, object>>(File.ReadAllText(bi)); }
            }
            catch { }
            Dictionary<string, object> manifest = new Dictionary<string, object>();
            manifest["schema"] = 1;
            manifest["created"] = DateTime.Now.ToString("o", CultureInfo.InvariantCulture);
            manifest["version"] = versionLabel;
            manifest["build_info"] = buildInfo;
            manifest["items"] = VersionItems;
            manifest["copied"] = count;
            File.WriteAllText(System.IO.Path.Combine(temp, "manifest.json"), Core.Json.Serialize(manifest), new UTF8Encoding(false));
            if (Directory.Exists(healthy))
            {
                string oldDir = System.IO.Path.Combine(stateDir, "recovery");
                Directory.CreateDirectory(oldDir);
                string oldTarget = System.IO.Path.Combine(oldDir, "healthy-old-" + DateTime.Now.ToString("yyyyMMdd-HHmmss", CultureInfo.InvariantCulture));
                if (Directory.Exists(oldTarget)) { RemovePath(oldTarget); }
                Directory.Move(healthy, oldTarget);
            }
            Directory.Move(temp, healthy);
            return manifest;
        }

        public static Dictionary<string, object> GetHealthyInfo(string stateDir)
        {
            try
            {
                string manifest = System.IO.Path.Combine(stateDir, "healthy", "manifest.json");
                if (!File.Exists(manifest)) { return null; }
                return Core.Json.Deserialize<Dictionary<string, object>>(File.ReadAllText(manifest, Encoding.UTF8));
            }
            catch { return null; }
        }

        public static string RestoreHealthySnapshot(string launcherRoot, string stateDir)
        {
            string healthyFiles = System.IO.Path.Combine(stateDir, "healthy", "files");
            if (!Directory.Exists(healthyFiles)) { throw new Exception("No healthy version snapshot found."); }
            string stamp = DateTime.Now.ToString("yyyyMMdd-HHmmss-fff", CultureInfo.InvariantCulture);
            string backupDir = System.IO.Path.Combine(stateDir, "recovery", "pre-rollback-" + stamp);
            CopyVersionFiles(launcherRoot, backupDir, false);
            int copied = 0;
            bool hasMenu = Directory.Exists(System.IO.Path.Combine(healthyFiles, "mods", "BogdyMenu"));
            foreach (string rel in VersionItems)
            {
                if (rel.StartsWith("mods\\BogdyMunu") && hasMenu) { continue; }
                string from = System.IO.Path.Combine(healthyFiles, rel);
                if (!File.Exists(from) && !Directory.Exists(from)) { continue; }
                string to = System.IO.Path.Combine(launcherRoot, rel);
                ReplacePath(from, to);
                copied++;
            }
            if (copied == 0) { throw new Exception("Healthy version snapshot is empty."); }
            return backupDir;
        }

        public static string Sha256Hex(string path)
        {
            try
            {
                if (string.IsNullOrWhiteSpace(path) || !File.Exists(path)) { return ""; }
                using (SHA256 sha = SHA256.Create())
                using (FileStream stream = File.Open(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite))
                {
                    byte[] hash = sha.ComputeHash(stream);
                    StringBuilder sb = new StringBuilder(hash.Length * 2);
                    foreach (byte b in hash) { sb.Append(b.ToString("x2", CultureInfo.InvariantCulture)); }
                    return sb.ToString();
                }
            }
            catch { return ""; }
        }

        public static string FileSha256(string path)
        {
            return Sha256Hex(path);
        }

        public static Dictionary<string, string> PathFileHashes(string path)
        {
            Dictionary<string, string> map = new Dictionary<string, string>();
            try
            {
                if (File.Exists(path))
                {
                    map[""] = Sha256Hex(path);
                    return map;
                }
                if (Directory.Exists(path))
                {
                    string root = System.IO.Path.GetFullPath(path).TrimEnd('\\');
                    foreach (string file in Directory.GetFiles(path, "*", SearchOption.AllDirectories))
                    {
                        string rel = file.Substring(root.Length).TrimStart('\\').Replace('\\', '/').ToLowerInvariant();
                        map[rel] = Sha256Hex(file);
                    }
                }
            }
            catch { }
            return map;
        }

        public static bool ComparePathHash(string sourcePath, string destPath)
        {
            if (!File.Exists(sourcePath) && !Directory.Exists(sourcePath)) { return false; }
            if (!File.Exists(destPath) && !Directory.Exists(destPath)) { return false; }
            Dictionary<string, string> a = PathFileHashes(sourcePath);
            Dictionary<string, string> b = PathFileHashes(destPath);
            if (a.Count != b.Count) { return false; }
            foreach (KeyValuePair<string, string> kv in a)
            {
                string other;
                if (!b.TryGetValue(kv.Key, out other)) { return false; }
                if (other != kv.Value) { return false; }
            }
            return true;
        }

        public static int RestoreVersionItems(string backupDir, string destRoot, List<string> items)
        {
            int restored = 0;
            foreach (string rel in items)
            {
                if (string.IsNullOrWhiteSpace(rel)) { continue; }
                string to = System.IO.Path.Combine(destRoot, rel);
                RemovePath(to);
                string from = System.IO.Path.Combine(backupDir, rel);
                if (File.Exists(from) || Directory.Exists(from))
                {
                    CopyPath(from, to);
                    restored++;
                }
            }
            return restored;
        }

        public static string ExpandUpdateStagingZip(string zipPath, string stagingDir)
        {
            if (string.IsNullOrWhiteSpace(zipPath) || !File.Exists(zipPath)) { throw new Exception("Update package not found."); }
            RemovePath(stagingDir);
            Directory.CreateDirectory(stagingDir);
            string rootFull = System.IO.Path.GetFullPath(stagingDir).TrimEnd('\\') + "\\";
            int count = 0;
            using (ZipArchive zip = ZipFile.OpenRead(zipPath))
            {
                foreach (ZipArchiveEntry entry in zip.Entries)
                {
                    string name = entry.FullName.Replace('\\', '/');
                    if (name.EndsWith("/")) { continue; }
                    if (name.StartsWith("/") || (name.Length > 1 && name[1] == ':') || ("/" + name + "/").Contains("/../") || name.IndexOf('\0') >= 0)
                    {
                        throw new Exception("Unsafe path in update package: " + name);
                    }
                    string target = System.IO.Path.Combine(stagingDir, name.Replace('/', '\\'));
                    string fullTarget = System.IO.Path.GetFullPath(target);
                    if (!fullTarget.StartsWith(rootFull, StringComparison.OrdinalIgnoreCase)) { throw new Exception("Unsafe path in update package: " + name); }
                    string parent = System.IO.Path.GetDirectoryName(fullTarget);
                    if (!string.IsNullOrEmpty(parent)) { Directory.CreateDirectory(parent); }
                    using (Stream input = entry.Open())
                    using (FileStream output = File.Create(fullTarget))
                    {
                        input.CopyTo(output);
                    }
                    count++;
                }
            }
            if (count == 0) { throw new Exception("Update package is empty."); }
            string sourceRoot = stagingDir;
            if (!File.Exists(System.IO.Path.Combine(stagingDir, "victory-amd.exe")))
            {
                string[] dirs = Directory.GetDirectories(stagingDir);
                string[] files = Directory.GetFiles(stagingDir);
                if (dirs.Length == 1 && files.Length == 0 && File.Exists(System.IO.Path.Combine(dirs[0], "victory-amd.exe")))
                {
                    sourceRoot = dirs[0];
                }
            }
            return sourceRoot;
        }

        public static bool TestUpdateStagingRoot(string sourceRoot)
        {
            if (string.IsNullOrWhiteSpace(sourceRoot)) { return false; }
            string exe = System.IO.Path.Combine(sourceRoot, "victory-amd.exe");
            string xaml = System.IO.Path.Combine(sourceRoot, "cyberpunk-rdna2-launcher.xaml");
            string ps1 = System.IO.Path.Combine(sourceRoot, "cyberpunk-rdna2-launcher.ps1");
            if (!File.Exists(exe)) { return false; }
            if (!File.Exists(xaml) && !File.Exists(ps1)) { return false; }
            try
            {
                if (new FileInfo(exe).Length <= 0) { return false; }
                if (File.Exists(xaml) && new FileInfo(xaml).Length <= 0) { return false; }
            }
            catch { return false; }
            return File.Exists(System.IO.Path.Combine(sourceRoot, "release-info.json")) || File.Exists(System.IO.Path.Combine(sourceRoot, "build-info.json"));
        }

        public static UpdateInstallResult InstallUpdateFromZip(string zipPath, string launcherRoot, string stateDir, string currentVersion, string expectedTag, string expectedSha256)
        {
            if (string.IsNullOrWhiteSpace(zipPath) || !File.Exists(zipPath)) { throw new Exception("Update package not found."); }
            if (!string.IsNullOrWhiteSpace(expectedSha256))
            {
                string actualZipSha = FileSha256(zipPath);
                if (actualZipSha != expectedSha256.ToLowerInvariant()) { throw new Exception("Update package SHA-256 verification failed."); }
            }
            string stamp = DateTime.Now.ToString("yyyyMMdd-HHmmss-fff", CultureInfo.InvariantCulture);
            string stagingParent = System.IO.Path.Combine(stateDir, "updates", "staging");
            string stagingDir = System.IO.Path.Combine(stagingParent, "update-" + stamp + "-" + Guid.NewGuid().ToString("N").Substring(0, 8));
            try
            {
                string sourceRoot = ExpandUpdateStagingZip(zipPath, stagingDir);
                if (!TestUpdateStagingRoot(sourceRoot)) { throw new Exception("Update package does not contain the required version files."); }
                if (!string.IsNullOrWhiteSpace(expectedTag))
                {
                    string relInfoPath = System.IO.Path.Combine(sourceRoot, "release-info.json");
                    if (File.Exists(relInfoPath))
                    {
                        Dictionary<string, object> doc;
                        try { doc = Core.Json.Deserialize<Dictionary<string, object>>(File.ReadAllText(relInfoPath, Encoding.UTF8)); }
                        catch { throw new Exception("Update package release-info.json is invalid."); }
                        string tag = Core.GetString(doc, "tag", "");
                        if (!string.IsNullOrEmpty(tag) && tag != expectedTag) { throw new Exception("Update package tag mismatch: " + tag + " != " + expectedTag); }
                    }
                }
                string preDir = System.IO.Path.Combine(stateDir, "recovery", "pre-update-" + stamp);
                int preCount = CopyVersionFiles(launcherRoot, preDir, true);
                string healthyVersion = string.IsNullOrWhiteSpace(currentVersion) ? Core.VersionLabel : currentVersion;
                if (preCount > 0)
                {
                    SaveHealthySnapshot(launcherRoot, stateDir, healthyVersion);
                }
                else
                {
                    Directory.CreateDirectory(preDir);
                }
                List<string> touched = new List<string>();
                bool hasMenu = Directory.Exists(System.IO.Path.Combine(sourceRoot, "mods", "BogdyMenu"));
                try
                {
                    foreach (string rel in VersionItems)
                    {
                        if (rel.StartsWith("mods\\BogdyMunu") && hasMenu) { continue; }
                        string from = System.IO.Path.Combine(sourceRoot, rel);
                        if (!File.Exists(from) && !Directory.Exists(from)) { continue; }
                        touched.Add(rel);
                        string to = System.IO.Path.Combine(launcherRoot, rel);
                        ReplacePath(from, to);
                    }
                    if (touched.Count == 0) { throw new Exception("No version files were found in the update package."); }
                    foreach (string rel in touched)
                    {
                        string from = System.IO.Path.Combine(sourceRoot, rel);
                        string to = System.IO.Path.Combine(launcherRoot, rel);
                        if (!ComparePathHash(from, to)) { throw new Exception("File verification failed after install: " + rel); }
                    }
                    if (!File.Exists(System.IO.Path.Combine(launcherRoot, "victory-amd.exe"))) { throw new Exception("Installed engine file is missing."); }
                    if (!File.Exists(System.IO.Path.Combine(launcherRoot, "cyberpunk-rdna2-launcher.exe")) && !File.Exists(System.IO.Path.Combine(launcherRoot, "cyberpunk-rdna2-launcher.xaml")))
                    {
                        throw new Exception("Installed launcher file is missing.");
                    }
                }
                catch (Exception ex)
                {
                    string installErr = ex.Message;
                    string rollbackErr = "";
                    try { RestoreVersionItems(preDir, launcherRoot, touched); }
                    catch (Exception rex) { rollbackErr = rex.Message; }
                    if (!string.IsNullOrEmpty(rollbackErr)) { throw new Exception("Update install failed and rollback had an error: " + installErr + " / " + rollbackErr); }
                    throw new Exception("Update install failed and was rolled back: " + installErr);
                }
                UpdateInstallResult result = new UpdateInstallResult();
                result.Installed = touched;
                result.PreUpdateDir = preDir;
                result.StagingDir = stagingDir;
                return result;
            }
            finally
            {
                RemovePath(stagingDir);
                try
                {
                    if (Directory.Exists(stagingParent) && Directory.GetFileSystemEntries(stagingParent).Length == 0)
                    {
                        Directory.Delete(stagingParent);
                    }
                }
                catch { }
            }
        }

        public static Dictionary<string, string> CurrentReleaseInfo(string launcherRoot)
        {
            Dictionary<string, string> info = new Dictionary<string, string>();
            info["Tag"] = "";
            info["Version"] = "";
            info["Commit"] = "";
            info["Zip"] = "";
            info["Sha256"] = "";
            try
            {
                string release = System.IO.Path.Combine(launcherRoot, "release-info.json");
                if (File.Exists(release))
                {
                    Dictionary<string, object> doc = Core.Json.Deserialize<Dictionary<string, object>>(File.ReadAllText(release, Encoding.UTF8));
                    if (doc != null)
                    {
                        foreach (KeyValuePair<string, object> p in doc)
                        {
                            info[p.Key] = p.Value == null ? "" : Convert.ToString(p.Value, CultureInfo.InvariantCulture);
                        }
                    }
                }
            }
            catch { }
            if (string.IsNullOrEmpty(info["Commit"]))
            {
                try
                {
                    string build = System.IO.Path.Combine(launcherRoot, "build-info.json");
                    if (File.Exists(build))
                    {
                        Dictionary<string, object> b = Core.Json.Deserialize<Dictionary<string, object>>(File.ReadAllText(build));
                        string commit = Core.GetString(b, "commit", "");
                        if (!string.IsNullOrEmpty(commit)) { info["Commit"] = commit; }
                    }
                }
                catch { }
            }
            if (string.IsNullOrEmpty(info["Tag"])) { info["Tag"] = "cyberpunk-rdna2-core-12"; }
            if (string.IsNullOrEmpty(info["Version"])) { info["Version"] = "Core 12"; }
            if (!info.ContainsKey("Zip")) { info["Zip"] = ""; }
            if (!info.ContainsKey("Sha256")) { info["Sha256"] = ""; }
            return info;
        }

        public static int ReleaseCoreNumber(string tag)
        {
            if (string.IsNullOrEmpty(tag)) { return 0; }
            System.Text.RegularExpressions.Match m = System.Text.RegularExpressions.Regex.Match(tag, "core-(\\d+)");
            if (m.Success)
            {
                int n;
                if (int.TryParse(m.Groups[1].Value, out n)) { return n; }
            }
            return 0;
        }

        public static string CompareReleaseTags(string currentTag, string latestTag)
        {
            int cur = ReleaseCoreNumber(currentTag);
            int latest = ReleaseCoreNumber(latestTag);
            if (latest > cur) { return "update"; }
            if (latest < cur) { return "newer"; }
            if (!string.IsNullOrEmpty(latestTag) && latestTag != currentTag) { return "different"; }
            return "current";
        }

        public static Dictionary<string, object> ReleaseFileEntry(object asset)
        {
            if (asset == null) { return null; }
            Dictionary<string, object> a = Core.AsDict(asset);
            string name = Core.GetString(a, "name", "");
            string url = Core.GetString(a, "browser_download_url", "");
            if (string.IsNullOrWhiteSpace(name) || string.IsNullOrWhiteSpace(url)) { return null; }
            string sha = "";
            string digest = Core.GetString(a, "digest", "");
            if (!string.IsNullOrEmpty(digest)) { sha = digest.StartsWith("sha256:", StringComparison.OrdinalIgnoreCase) ? digest.Substring(7).ToLowerInvariant() : digest.ToLowerInvariant(); }
            Dictionary<string, object> entry = new Dictionary<string, object>();
            entry["Name"] = name;
            entry["Url"] = url;
            entry["Size"] = Core.ToInt64(Core.Prop(a, "size", 0));
            entry["Sha256"] = sha;
            return entry;
        }

        public static Dictionary<string, Dictionary<string, object>> GetReleaseFiles(object releasesObj, object bestObj, int bestNum)
        {
            List<Dictionary<string, object>> packages = new List<Dictionary<string, object>>();
            List<Dictionary<string, object>> sources = new List<Dictionary<string, object>>();
            List<Dictionary<string, object>> launchers = new List<Dictionary<string, object>>();
            List<Dictionary<string, object>> sums = new List<Dictionary<string, object>>();
            List<Dictionary<string, object>> ordered = new List<Dictionary<string, object>>();
            Dictionary<string, object> best = Core.AsDict(bestObj);
            string bestTag = "";
            if (bestObj is Dictionary<string, object> && best.Count > 0)
            {
                bestTag = Core.GetString(best, "tag_name", "");
                ordered.Add(best);
            }
            foreach (Dictionary<string, object> rel in Core.AsDictList(releasesObj))
            {
                if (rel == null) { continue; }
                if (Core.ToBool(Core.Prop(rel, "draft", false))) { continue; }
                if (!string.IsNullOrEmpty(bestTag) && Core.GetString(rel, "tag_name", "") == bestTag) { continue; }
                ordered.Add(rel);
            }
            foreach (Dictionary<string, object> rel in ordered)
            {
                foreach (object asset in (Core.AsDictList(Core.Prop(rel, "assets", new object[0]))))
                {
                    Dictionary<string, object> a = Core.AsDict(asset);
                    string name = Core.GetString(a, "name", "");
                    if (string.IsNullOrEmpty(name)) { continue; }
                    Dictionary<string, object> entry = ReleaseFileEntry(a);
                    if (entry == null) { continue; }
                    if (name == "SHA256SUMS.txt") { sums.Add(entry); continue; }
                    if (!name.EndsWith(".zip", StringComparison.OrdinalIgnoreCase)) { continue; }
                    string lower = name.ToLowerInvariant();
                    if (lower.Contains("source")) { sources.Add(entry); }
                    else if (lower.Contains("launcher")) { launchers.Add(entry); }
                    else { packages.Add(entry); }
                }
            }
            Dictionary<string, Dictionary<string, object>> files = new Dictionary<string, Dictionary<string, object>>();
            Dictionary<string, object> pkg = null;
            if (bestNum > 0)
            {
                foreach (Dictionary<string, object> candidate in packages)
                {
                    string n = Convert.ToString(candidate["Name"], CultureInfo.InvariantCulture);
                    if (System.Text.RegularExpressions.Regex.IsMatch(n, "core-?" + bestNum.ToString(CultureInfo.InvariantCulture)))
                    {
                        pkg = candidate;
                        break;
                    }
                }
            }
            if (pkg == null && packages.Count > 0)
            {
                long bestSize = -1;
                foreach (Dictionary<string, object> candidate in packages)
                {
                    long size = Core.ToInt64(candidate["Size"]);
                    if (size > bestSize) { bestSize = size; pkg = candidate; }
                }
            }
            if (pkg != null) { files["Package"] = pkg; }
            if (sources.Count > 0) { files["Source"] = sources[0]; }
            if (launchers.Count > 0) { files["Launcher"] = launchers[0]; }
            if (sums.Count > 0) { files["Sums"] = sums[0]; }
            return files;
        }

        public static List<FileInfo> AutoBackupFiles(string backupDir)
        {
            List<FileInfo> list = new List<FileInfo>();
            try
            {
                if (!Directory.Exists(backupDir)) { return list; }
                foreach (string f in Directory.GetFiles(backupDir, "recovery-auto-*.zip"))
                {
                    list.Add(new FileInfo(f));
                }
                list.Sort(delegate(FileInfo a, FileInfo b) { return b.LastWriteTime.CompareTo(a.LastWriteTime); });
            }
            catch { }
            return list;
        }

        public static int RemoveOldAutoBackups(string backupDir, int keep)
        {
            List<FileInfo> files = AutoBackupFiles(backupDir);
            if (files.Count <= keep) { return 0; }
            int removed = 0;
            for (int i = keep; i < files.Count; i++)
            {
                try { files[i].Delete(); removed++; }
                catch { }
            }
            return removed;
        }

        public static bool AutoBackupDue(DateTime? lastTime, int intervalDays, DateTime now)
        {
            if (intervalDays <= 0) { return false; }
            if (!lastTime.HasValue) { return true; }
            return (now - lastTime.Value).TotalDays > (double)intervalDays;
        }

        public static Dictionary<string, object> AutoBackupState(string backupDir)
        {
            List<FileInfo> files = AutoBackupFiles(backupDir);
            Dictionary<string, object> state = new Dictionary<string, object>();
            state["Count"] = files.Count;
            state["LastTime"] = null;
            state["LastPath"] = "";
            if (files.Count > 0)
            {
                FileInfo f = files[0];
                state["LastPath"] = f.FullName;
                DateTime t = f.LastWriteTime;
                try
                {
                    Dictionary<string, object> info = BackupInfo(f.FullName);
                    if (info != null)
                    {
                        string created = Core.GetString(info, "created", "");
                        if (!string.IsNullOrEmpty(created))
                        {
                            DateTime parsed;
                            if (DateTime.TryParse(created, CultureInfo.InvariantCulture, DateTimeStyles.RoundtripKind, out parsed)) { t = parsed; }
                        }
                    }
                }
                catch { }
                state["LastTime"] = t;
            }
            return state;
        }
    }
}
