using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Management;
using System.Text;

namespace CyberpunkRdna2
{
    public sealed class FrameRow
    {
        public double TUs;
        public double FrameMs;
        public bool InWorld;
        public bool Fg;
    }

    public sealed class GpuInfo
    {
        public string Name = "Unknown GPU";
        public string Driver = "";
        public int MemoryMB = 0;
    }

    public sealed class SensorSample
    {
        public double? VramMB;
        public string VramSource = "N/A";
        public double? TempC;
        public string TempSource = "N/A";
        public double? PowerW;
        public string PowerSource = "N/A";
    }

    public static class Bench
    {
        public static string BenchmarkDir(string stateDir)
        {
            return Path.Combine(stateDir, "benchmarks");
        }

        public static List<FrameRow> ReadFrameCsv(string path)
        {
            List<FrameRow> rows = new List<FrameRow>();
            try
            {
                if (!File.Exists(path)) { return rows; }
                string text;
                using (FileStream fs = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite))
                using (StreamReader reader = new StreamReader(fs, Encoding.UTF8))
                {
                    text = reader.ReadToEnd();
                }
                string[] lines = text.Split('\n');
                if (lines.Length < 2) { return rows; }
                string headerLine = lines[0];
                if (headerLine.Length > 0 && headerLine[0] == '\uFEFF') { headerLine = headerLine.Substring(1); }
                string[] header = headerLine.Trim().Split(',');
                int iT = Array.IndexOf(header, "t_us");
                int iMs = Array.IndexOf(header, "frame_ms");
                int iFg = Array.IndexOf(header, "fg");
                int iWorld = Array.IndexOf(header, "in_world");
                if (iT < 0 || iMs < 0) { return rows; }
                for (int n = 1; n < lines.Length; n++)
                {
                    string line = lines[n].Trim();
                    if (line.Length == 0) { continue; }
                    string[] cols = line.Split(',');
                    if (cols.Length <= Math.Max(iMs, iT)) { continue; }
                    double t, ms;
                    if (!double.TryParse(cols[iT], NumberStyles.Float, CultureInfo.InvariantCulture, out t)) { continue; }
                    if (!double.TryParse(cols[iMs], NumberStyles.Float, CultureInfo.InvariantCulture, out ms)) { continue; }
                    bool world = true;
                    if (iWorld >= 0 && cols.Length > iWorld)
                    {
                        string wv = cols[iWorld].Trim().ToLowerInvariant();
                        world = wv == "1" || wv == "true";
                    }
                    bool fg = false;
                    if (iFg >= 0 && cols.Length > iFg)
                    {
                        string fv = cols[iFg].Trim().ToLowerInvariant();
                        fg = fv == "1" || fv == "true";
                    }
                    FrameRow row = new FrameRow();
                    row.TUs = t; row.FrameMs = ms; row.InWorld = world; row.Fg = fg;
                    rows.Add(row);
                }
            }
            catch { }
            return rows;
        }

        public static Dictionary<string, object> CsvBenchmarkStats(string path, double durationSeconds, bool requireWorld)
        {
            List<FrameRow> rows = ReadFrameCsv(path);
            if (rows.Count == 0) { return null; }
            List<FrameRow> worldRows = new List<FrameRow>();
            foreach (FrameRow r in rows) { if (r.InWorld) { worldRows.Add(r); } }
            if (requireWorld && worldRows.Count == 0) { return null; }
            List<FrameRow> pool = requireWorld ? worldRows : rows;
            if (pool.Count < 2) { return null; }
            double startUs = pool[0].TUs;
            double endUs = durationSeconds > 0 ? startUs + durationSeconds * 1000000.0 : double.MaxValue;
            List<double> frameList = new List<double>();
            int fgCount = 0;
            foreach (FrameRow r in pool)
            {
                if (r.TUs >= startUs && r.TUs <= endUs && r.FrameMs > 0)
                {
                    frameList.Add(r.FrameMs);
                    if (r.Fg) { fgCount++; }
                }
            }
            if (frameList.Count < 2) { return null; }
            double[] frames = frameList.ToArray();
            double[] sorted = (double[])frames.Clone();
            Array.Sort(sorted);
            double sum = 0.0;
            foreach (double ms in frames) { sum += ms; }
            double avgFps = 1000.0 * frames.Length / sum;
            double minFps = 1000.0 / sorted[sorted.Length - 1];
            int n1 = Math.Max(1, (int)Math.Floor(sorted.Length * 0.01));
            double sum1 = 0.0;
            for (int i = sorted.Length - n1; i < sorted.Length; i++) { sum1 += sorted[i]; }
            double low1 = 1000.0 / (sum1 / n1);
            int n01 = Math.Max(1, (int)Math.Floor(sorted.Length * 0.001));
            double sum01 = 0.0;
            for (int i = sorted.Length - n01; i < sorted.Length; i++) { sum01 += sorted[i]; }
            double low01 = 1000.0 / (sum01 / n01);
            int p99Index = Math.Min(sorted.Length - 1, Math.Max(0, (int)Math.Ceiling(0.99 * sorted.Length) - 1));
            double p99 = sorted[p99Index];
            Dictionary<string, object> stats = new Dictionary<string, object>();
            stats["Frames"] = frames.Length;
            stats["AvgFps"] = Math.Round(avgFps, 2);
            stats["Low1Fps"] = Math.Round(low1, 2);
            stats["Low01Fps"] = Math.Round(low01, 2);
            stats["MinFps"] = Math.Round(minFps, 2);
            stats["P99Ms"] = Math.Round(p99, 3);
            stats["MaxFrameMs"] = Math.Round(sorted[sorted.Length - 1], 3);
            stats["Seconds"] = Math.Round(sum / 1000.0, 2);
            stats["FgShare"] = Math.Round((double)fgCount / frames.Length, 3);
            return stats;
        }

        public static Dictionary<string, object> PresetRecommendation(Dictionary<string, object> stats, double vramPeakMB, double tempPeakC, double gpuMemoryMB)
        {
            Dictionary<string, object> rec = new Dictionary<string, object>();
            if (stats == null)
            {
                rec["Preset"] = "ps5";
                rec["ReasonKey"] = "bench_reason_no_data";
                return rec;
            }
            double avg = Core.ToDouble(stats.ContainsKey("AvgFps") ? stats["AvgFps"] : null);
            double low = Core.ToDouble(stats.ContainsKey("Low1Fps") ? stats["Low1Fps"] : null);
            double vramRatio = 0.0;
            if (gpuMemoryMB > 0 && vramPeakMB > 0) { vramRatio = vramPeakMB / gpuMemoryMB; }
            if (avg < 55 || low < 40 || tempPeakC >= 84 || vramRatio >= 0.90)
            {
                rec["Preset"] = "series-s";
                rec["ReasonKey"] = "bench_reason_series_s";
                return rec;
            }
            if (avg >= 85 && low >= 60 && (tempPeakC <= 0 || tempPeakC < 80) && (vramRatio == 0 || vramRatio < 0.85))
            {
                rec["Preset"] = "ps5-pro";
                rec["ReasonKey"] = "bench_reason_ps5_pro";
                return rec;
            }
            rec["Preset"] = "ps5";
            rec["ReasonKey"] = "bench_reason_ps5";
            return rec;
        }

        static string BenchFile(string stateDir)
        {
            return Path.Combine(BenchmarkDir(stateDir), "results.json");
        }

        public static Dictionary<string, object> ReadBenchData(string stateDir)
        {
            Dictionary<string, object> output = new Dictionary<string, object>();
            output["Results"] = new List<Dictionary<string, object>>();
            output["Batches"] = new List<Dictionary<string, object>>();
            try
            {
                string file = BenchFile(stateDir);
                if (!File.Exists(file)) { return output; }
                Dictionary<string, object> doc = Core.Json.Deserialize<Dictionary<string, object>>(File.ReadAllText(file, Encoding.UTF8));
                if (doc != null)
                {
                    object v;
                    if (doc.TryGetValue("results", out v)) { output["Results"] = Core.AsDictList(v); }
                    if (doc.TryGetValue("batches", out v)) { output["Batches"] = Core.AsDictList(v); }
                }
            }
            catch { }
            return output;
        }

        public static void WriteBenchData(string stateDir, List<Dictionary<string, object>> results, List<Dictionary<string, object>> batches)
        {
            Directory.CreateDirectory(BenchmarkDir(stateDir));
            Dictionary<string, object> doc = new Dictionary<string, object>();
            doc["schema"] = 2;
            doc["results"] = results;
            doc["batches"] = batches;
            File.WriteAllText(BenchFile(stateDir), Core.Json.Serialize(doc), new UTF8Encoding(false));
        }

        public static List<Dictionary<string, object>> LoadBenchResults(string stateDir)
        {
            Dictionary<string, object> data = ReadBenchData(stateDir);
            return (List<Dictionary<string, object>>)data["Results"];
        }

        public static List<Dictionary<string, object>> LoadBenchBatches(string stateDir)
        {
            Dictionary<string, object> data = ReadBenchData(stateDir);
            return (List<Dictionary<string, object>>)data["Batches"];
        }

        public static void SaveBenchResults(string stateDir, List<Dictionary<string, object>> results)
        {
            Dictionary<string, object> data = ReadBenchData(stateDir);
            List<Dictionary<string, object>> batches = (List<Dictionary<string, object>>)data["Batches"];
            WriteBenchData(stateDir, results, batches);
        }

        public static void SaveBenchBatch(string stateDir, Dictionary<string, object> batch)
        {
            Dictionary<string, object> data = ReadBenchData(stateDir);
            List<Dictionary<string, object>> batches = (List<Dictionary<string, object>>)data["Batches"];
            batches.Add(batch);
            if (batches.Count > 20) { batches.RemoveRange(0, batches.Count - 20); }
            List<Dictionary<string, object>> results = (List<Dictionary<string, object>>)data["Results"];
            WriteBenchData(stateDir, results, batches);
        }

        public static string SceneKey(Dictionary<string, object> result)
        {
            string v = Core.GetString(result, "scene", "");
            if (string.IsNullOrWhiteSpace(v)) { return "unlabeled"; }
            foreach (string s in Core.BenchScenes) { if (s == v) { return v; } }
            return "unlabeled";
        }

        public static string SceneDisplay(string key)
        {
            string k = string.IsNullOrWhiteSpace(key) ? "unlabeled" : key;
            string tk = "bench_scene_" + k;
            string text = Core.T(tk);
            if (text == tk) { return k; }
            return text;
        }

        public static int SceneNeighborIndex(List<Dictionary<string, object>> results, int fromIndex, string sceneKey, int step, int excludeIndex)
        {
            if (results == null) { return -1; }
            int count = results.Count;
            if (count == 0) { return -1; }
            int dir = step < 0 ? -1 : 1;
            for (int n = 1; n <= count; n++)
            {
                int idx = ((fromIndex + dir * n) % count + count) % count;
                if (idx == excludeIndex) { continue; }
                if (SceneKey(results[idx]) == sceneKey) { return idx; }
            }
            return -1;
        }

        public static void InitialIndices(List<Dictionary<string, object>> results, out int a, out int b)
        {
            a = 0; b = 0;
            if (results == null) { return; }
            int count = results.Count;
            if (count == 0) { return; }
            a = count - 1;
            string scene = SceneKey(results[a]);
            b = SceneNeighborIndex(results, a, scene, -1, a);
            if (b < 0) { b = a > 0 ? a - 1 : a; }
        }

        public static Dictionary<string, object> BatchSummary(List<Dictionary<string, object>> runs, string scene, string batchId, double duration)
        {
            if (runs == null || runs.Count == 0) { return null; }
            int count = runs.Count;
            double sumAvg = 0.0, sumLow = 0.0;
            double worstLow = double.MaxValue, minAvg = double.MaxValue, maxAvg = double.MinValue;
            double peakVram = 0.0, peakTemp = 0.0, peakPower = 0.0;
            foreach (Dictionary<string, object> r in runs)
            {
                double avg = Core.ToDouble(Core.Prop(r, "avg_fps", 0));
                double low = Core.ToDouble(Core.Prop(r, "low1_fps", 0));
                double vram = Core.ToDouble(Core.Prop(r, "vram_peak_mb", 0));
                double temp = Core.ToDouble(Core.Prop(r, "temp_peak_c", 0));
                double power = Core.ToDouble(Core.Prop(r, "power_peak_w", 0));
                sumAvg += avg; sumLow += low;
                if (low < worstLow) { worstLow = low; }
                if (avg < minAvg) { minAvg = avg; }
                if (avg > maxAvg) { maxAvg = avg; }
                if (vram > peakVram) { peakVram = vram; }
                if (temp > peakTemp) { peakTemp = temp; }
                if (power > peakPower) { peakPower = power; }
            }
            double meanAvg = sumAvg / count;
            double meanLow = sumLow / count;
            double spread = maxAvg - minAvg;
            double score = 0.0;
            if (meanAvg > 0)
            {
                score = 100.0 * (1.0 - (spread / meanAvg));
                if (score < 0) { score = 0.0; }
                if (score > 100) { score = 100.0; }
            }
            Dictionary<string, object> batch = new Dictionary<string, object>();
            batch["id"] = "batch-" + DateTime.Now.ToString("yyyyMMdd-HHmmss-fff", CultureInfo.InvariantCulture);
            batch["date"] = DateTime.Now.ToString("o", CultureInfo.InvariantCulture);
            batch["scene"] = scene;
            batch["batch_id"] = batchId;
            batch["runs"] = count;
            batch["duration_s"] = duration;
            batch["avg_fps"] = Math.Round(meanAvg, 2);
            batch["low1_fps"] = Math.Round(meanLow, 2);
            batch["worst_low1_fps"] = Math.Round(worstLow, 2);
            batch["vram_peak_mb"] = Math.Round(peakVram, 1);
            batch["temp_peak_c"] = Math.Round(peakTemp, 1);
            batch["power_peak_w"] = Math.Round(peakPower, 1);
            batch["avg_fps_spread"] = Math.Round(spread, 2);
            batch["consistency_score"] = Math.Round(score, 1);
            return batch;
        }

        public static string FormatBatchSummary(Dictionary<string, object> batch)
        {
            if (batch == null) { return ""; }
            string runs = Convert.ToString(Core.Prop(batch, "runs", 0), CultureInfo.InvariantCulture);
            string scene = SceneDisplay(Convert.ToString(Core.Prop(batch, "scene", ""), CultureInfo.InvariantCulture));
            string avg = Core.FormatInv(Core.Prop(batch, "avg_fps", 0), 1);
            string low = Core.FormatInv(Core.Prop(batch, "low1_fps", 0), 1);
            string worst = Core.FormatInv(Core.Prop(batch, "worst_low1_fps", 0), 1);
            string vram = Core.FormatBenchValue(Core.Prop(batch, "vram_peak_mb", 0), 0, " MB", false);
            string temp = Core.FormatBenchValue(Core.Prop(batch, "temp_peak_c", 0), 1, " C", false);
            string score = Core.FormatInv(Core.Prop(batch, "consistency_score", 0), 1);
            string spread = Core.FormatInv(Core.Prop(batch, "avg_fps_spread", 0), 1);
            return Core.FormatText(Core.T("bench_batch_format"), runs, scene, avg, low, worst, vram, temp, score, spread);
        }

        public static string FormatResultLabel(Dictionary<string, object> result, int index)
        {
            string date = Core.FormatShortDate(Core.GetString(result, "date", ""));
            string avg = Core.FormatBenchValue(Core.Prop(result, "avg_fps", 0), 1, "", true);
            string low = Core.FormatBenchValue(Core.Prop(result, "low1_fps", 0), 1, "", true);
            string scene = SceneDisplay(SceneKey(result));
            return Core.FormatText(Core.T("bench_result_line_scene"), index + 1, scene, date, avg, low);
        }

        static string PercentToken()
        {
            return "%";
        }

        public static string ComparisonText(List<Dictionary<string, object>> results, int indexA, int indexB)
        {
            if (results == null || results.Count < 2) { return Core.T("bench_compare_same"); }
            if (indexA == indexB) { return Core.T("bench_compare_same"); }
            Dictionary<string, object> a = results[indexA];
            Dictionary<string, object> b = results[indexB];
            List<string> lines = new List<string>();
            string sceneA = SceneKey(a);
            string sceneB = SceneKey(b);
            if (sceneA != sceneB)
            {
                lines.Add(Core.FormatText(Core.T("bench_compare_scene_mismatch"), SceneDisplay(sceneA), SceneDisplay(sceneB)));
            }
            lines.Add(Core.T("bench_compare_header"));
            string[][] metrics = new string[][]
            {
                new string[] { "avg_fps", "bench_cmp_avg", "1", "", "1" },
                new string[] { "low1_fps", "bench_cmp_low1", "1", "", "1" },
                new string[] { "vram_peak_mb", "bench_cmp_vram", "0", " MB", "0" },
                new string[] { "temp_peak_c", "bench_cmp_temp", "1", " C", "0" },
                new string[] { "power_peak_w", "bench_cmp_power", "1", " W", "0" }
            };
            foreach (string[] m in metrics)
            {
                object av = Core.Prop(a, m[0], 0);
                object bv = Core.Prop(b, m[0], 0);
                int digits = int.Parse(m[2], CultureInfo.InvariantCulture);
                bool allowZero = m[4] == "1";
                string aText = Core.FormatBenchValue(av, digits, m[3], allowZero);
                string bText = Core.FormatBenchValue(bv, digits, m[3], allowZero);
                string deltaText = "N/A";
                double ad = Core.ToDouble(av);
                double bd = Core.ToDouble(bv);
                bool validA = allowZero || ad > 0;
                bool validB = allowZero || bd > 0;
                if (validA && validB)
                {
                    deltaText = Core.FormatDelta(bd - ad, digits);
                    if (!string.IsNullOrEmpty(m[3])) { deltaText += m[3]; }
                }
                lines.Add(Core.FormatText(Core.T("bench_compare_line"), Core.T(m[1]), aText, bText, deltaText));
            }
            return string.Join("\n", lines.ToArray());
        }

        public static GpuInfo GetGpuInfo()
        {
            GpuInfo info = new GpuInfo();
            string gpuName = null;
            string gpuDriver = "";
            int adapterRam = 0;
            try
            {
                using (ManagementObjectSearcher searcher = new ManagementObjectSearcher("SELECT Name, DriverVersion, AdapterRAM FROM Win32_VideoController"))
                {
                    ManagementObject first = null;
                    foreach (ManagementObject mo in searcher.Get())
                    {
                        string name = Convert.ToString(mo["Name"]);
                        if (first == null) { first = mo; }
                        if (name != null && (name.IndexOf("Radeon", StringComparison.OrdinalIgnoreCase) >= 0 || name.IndexOf("AMD", StringComparison.OrdinalIgnoreCase) >= 0))
                        {
                            gpuName = name;
                            gpuDriver = Convert.ToString(mo["DriverVersion"]);
                            adapterRam = (int)Math.Min((long)int.MaxValue, Core.ToInt64(mo["AdapterRAM"]));
                            break;
                        }
                    }
                    if (gpuName == null && first != null)
                    {
                        gpuName = Convert.ToString(first["Name"]);
                        gpuDriver = Convert.ToString(first["DriverVersion"]);
                    }
                }
            }
            catch { }
            int memoryMB = 0;
            try
            {
                long largest = 0;
                using (Microsoft.Win32.RegistryKey classKey = Microsoft.Win32.Registry.LocalMachine.OpenSubKey("SYSTEM\\CurrentControlSet\\Control\\Class\\{4d36e968-e325-11ce-bfc1-08002be10318}"))
                {
                    if (classKey != null)
                    {
                        foreach (string sub in classKey.GetSubKeyNames())
                        {
                            try
                            {
                                using (Microsoft.Win32.RegistryKey k = classKey.OpenSubKey(sub))
                                {
                                    if (k == null) { continue; }
                                    object value = k.GetValue("HardwareInformation.qwMemorySize");
                                    if (value == null) { continue; }
                                    long bytes = 0;
                                    byte[] arr = value as byte[];
                                    if (arr != null && arr.Length >= 8) { bytes = BitConverter.ToInt64(arr, 0); }
                                    else { bytes = Core.ToInt64(value); }
                                    if (bytes > largest) { largest = bytes; }
                                }
                            }
                            catch { }
                        }
                    }
                }
                memoryMB = (int)(largest / (1024L * 1024L));
            }
            catch { }
            if (memoryMB <= 0 && adapterRam > 0) { memoryMB = adapterRam / (1024 * 1024); }
            info.Name = gpuName ?? "Unknown GPU";
            info.Driver = gpuDriver ?? "";
            info.MemoryMB = memoryMB;
            return info;
        }

        static double? MaxCounterSamples(string category, string counter, string instanceFilter, double transform)
        {
            try
            {
                System.Diagnostics.PerformanceCounterCategory cat = new System.Diagnostics.PerformanceCounterCategory(category);
                string[] instances = cat.GetInstanceNames();
                double max = double.MinValue;
                bool any = false;
                foreach (string instance in instances)
                {
                    if (!string.IsNullOrEmpty(instanceFilter) && instance.IndexOf(instanceFilter, StringComparison.OrdinalIgnoreCase) < 0) { continue; }
                    try
                    {
                        using (System.Diagnostics.PerformanceCounter pc = new System.Diagnostics.PerformanceCounter(category, counter, instance, true))
                        {
                            float v = pc.NextValue();
                            System.Threading.Thread.Sleep(60);
                            v = pc.NextValue();
                            double d = v * transform;
                            if (d > max) { max = d; }
                            any = true;
                        }
                    }
                    catch { }
                }
                if (any) { return max; }
            }
            catch { }
            return null;
        }

        public static SensorSample GetSensorSample()
        {
            SensorSample sample = new SensorSample();
            try
            {
                double? vramBytes = MaxCounterSamples("GPU Adapter Memory", "Dedicated Usage", null, 1.0);
                if (vramBytes.HasValue && vramBytes.Value > 0)
                {
                    sample.VramMB = Math.Round(vramBytes.Value / (1024.0 * 1024.0), 1);
                    sample.VramSource = "Windows GPU Adapter Memory";
                }
            }
            catch { }
            try
            {
                using (ManagementObjectSearcher searcher = new ManagementObjectSearcher("root\\LibreHardwareMonitor", "SELECT Name, SensorType, Value FROM Sensor"))
                {
                    double maxTemp = double.MinValue;
                    double maxPower = double.MinValue;
                    bool anyTemp = false, anyPower = false;
                    foreach (ManagementObject mo in searcher.Get())
                    {
                        string type = Convert.ToString(mo["SensorType"]);
                        string name = Convert.ToString(mo["Name"]) ?? "";
                        double value = Core.ToDouble(mo["Value"]);
                        if (type == "Temperature" && (name.IndexOf("GPU", StringComparison.OrdinalIgnoreCase) >= 0 || name.IndexOf("Core", StringComparison.OrdinalIgnoreCase) >= 0) && value > 0)
                        {
                            if (value > maxTemp) { maxTemp = value; }
                            anyTemp = true;
                        }
                        if (type == "Power" && (name.IndexOf("GPU", StringComparison.OrdinalIgnoreCase) >= 0 || name.IndexOf("Package", StringComparison.OrdinalIgnoreCase) >= 0) && value > 0)
                        {
                            if (value > maxPower) { maxPower = value; }
                            anyPower = true;
                        }
                    }
                    if (anyTemp) { sample.TempC = Math.Round(maxTemp, 1); sample.TempSource = "LibreHardwareMonitor"; }
                    if (anyPower) { sample.PowerW = Math.Round(maxPower, 1); sample.PowerSource = "LibreHardwareMonitor"; }
                }
            }
            catch { }
            if (!sample.TempC.HasValue)
            {
                try
                {
                    using (ManagementObjectSearcher searcher = new ManagementObjectSearcher("root\\wmi", "SELECT CurrentTemperature FROM MSAcpi_ThermalZoneTemperature"))
                    {
                        double max = double.MinValue;
                        bool any = false;
                        foreach (ManagementObject mo in searcher.Get())
                        {
                            double t = Core.ToDouble(mo["CurrentTemperature"]) / 10.0 - 273.15;
                            if (t > 10 && t < 120)
                            {
                                if (t > max) { max = t; }
                                any = true;
                            }
                        }
                        if (any) { sample.TempC = Math.Round(max, 1); sample.TempSource = "ACPI thermal zone"; }
                    }
                }
                catch { }
            }
            if (!sample.TempC.HasValue)
            {
                try
                {
                    double? t = MaxCounterSamples("Thermal Zone Information", "Temperature", null, 1.0);
                    if (t.HasValue && t.Value > 150) { t = t.Value - 273.15; }
                    if (t.HasValue && t.Value > 10 && t.Value < 120)
                    {
                        sample.TempC = Math.Round(t.Value, 1);
                        sample.TempSource = "Windows Thermal Zone";
                    }
                }
                catch { }
            }
            if (!sample.PowerW.HasValue)
            {
                try
                {
                    double? p = MaxCounterSamples("Power Meter", "Power", null, 1.0);
                    if (p.HasValue && p.Value > 0)
                    {
                        double raw = p.Value;
                        if (raw > 2000) { raw = raw / 1000.0; }
                        sample.PowerW = Math.Round(raw, 1);
                        sample.PowerSource = "Windows Power Meter";
                    }
                }
                catch { }
            }
            return sample;
        }
    }
}
