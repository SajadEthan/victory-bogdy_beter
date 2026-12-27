using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Net;
using System.Text;

namespace CyberpunkRdna2
{
    public sealed class UpdateReleaseInfo
    {
        public string Tag = "";
        public string Name = "";
        public string Published = "";
        public string HtmlUrl = "";
        public bool Prerelease;
        public string AssetName = "";
        public long AssetSize;
        public string AssetUrl = "";
        public string Sha256 = "";
        public string SumsUrl = "";
        public Dictionary<string, Dictionary<string, object>> Files = new Dictionary<string, Dictionary<string, object>>();
        public string Relation = "current";
    }

    public sealed class DownloadOutcome
    {
        public bool Ok;
        public string Actual = "";
        public string Expected = "";
        public string Error = "";
    }

    public static class Updates
    {
        public static void EnableTls()
        {
            try
            {
                ServicePointManager.SecurityProtocol = ServicePointManager.SecurityProtocol | SecurityProtocolType.Tls12;
            }
            catch { }
        }

        static string HttpGetString(string url, int timeoutMs)
        {
            EnableTls();
            HttpWebRequest request = (HttpWebRequest)WebRequest.Create(url);
            request.UserAgent = "cyberpunk-rdna2-launcher";
            request.Accept = "application/vnd.github+json";
            request.Timeout = timeoutMs;
            request.ReadWriteTimeout = timeoutMs;
            using (HttpWebResponse response = (HttpWebResponse)request.GetResponse())
            using (Stream stream = response.GetResponseStream())
            using (StreamReader reader = new StreamReader(stream, Encoding.UTF8))
            {
                return reader.ReadToEnd();
            }
        }

        public static List<Dictionary<string, object>> FetchReleases(out string error)
        {
            error = "";
            try
            {
                string text = HttpGetString(Core.ReleaseApiUrl, 20000);
                object parsed = Core.Json.DeserializeObject(text);
                return Core.AsDictList(parsed);
            }
            catch (Exception ex)
            {
                error = ex.Message;
                return new List<Dictionary<string, object>>();
            }
        }

        public static bool SelectBestRelease(List<Dictionary<string, object>> releases, out Dictionary<string, object> best, out int bestNum)
        {
            best = null;
            bestNum = -1;
            foreach (Dictionary<string, object> rel in releases)
            {
                if (rel == null) { continue; }
                if (Core.ToBool(Core.Prop(rel, "draft", false))) { continue; }
                string tag = Core.GetString(rel, "tag_name", "");
                int num = Recovery.ReleaseCoreNumber(tag);
                if (best == null || num > bestNum)
                {
                    best = rel;
                    bestNum = num;
                }
                else if (num == bestNum)
                {
                    string prevDate = Core.GetString(best, "published_at", "");
                    string thisDate = Core.GetString(rel, "published_at", "");
                    if (string.CompareOrdinal(thisDate, prevDate) > 0) { best = rel; }
                }
            }
            return best != null;
        }

        public static UpdateReleaseInfo BuildReleaseInfo(List<Dictionary<string, object>> releases, Dictionary<string, object> best, int bestNum, string currentTag)
        {
            string tag = Core.GetString(best, "tag_name", "");
            Dictionary<string, Dictionary<string, object>> files = Recovery.GetReleaseFiles(releases, best, bestNum);
            Dictionary<string, object> pkg = null;
            if (files.ContainsKey("Package")) { pkg = files["Package"]; }
            string sumsUrl = "";
            if (files.ContainsKey("Sums")) { sumsUrl = Convert.ToString(files["Sums"]["Url"], CultureInfo.InvariantCulture); }
            UpdateReleaseInfo info = new UpdateReleaseInfo();
            info.Tag = tag;
            info.Name = Core.GetString(best, "name", tag);
            info.Published = Core.GetString(best, "published_at", "");
            info.HtmlUrl = Core.GetString(best, "html_url", Core.ReleasesUrl);
            info.Prerelease = Core.ToBool(Core.Prop(best, "prerelease", false));
            if (pkg != null)
            {
                info.AssetName = Convert.ToString(pkg["Name"], CultureInfo.InvariantCulture);
                info.AssetSize = Core.ToInt64(pkg["Size"]);
                info.AssetUrl = Convert.ToString(pkg["Url"], CultureInfo.InvariantCulture);
                info.Sha256 = Convert.ToString(pkg["Sha256"], CultureInfo.InvariantCulture);
            }
            info.SumsUrl = sumsUrl;
            info.Files = files;
            info.Relation = Recovery.CompareReleaseTags(currentTag, tag);
            return info;
        }

        public static DownloadOutcome DownloadFile(string url, string dest, string expectedSha, string sumsUrl, string assetName, Action<long, long> progress)
        {
            DownloadOutcome outcome = new DownloadOutcome();
            try
            {
                EnableTls();
                string dir = Path.GetDirectoryName(dest);
                if (!string.IsNullOrEmpty(dir)) { Directory.CreateDirectory(dir); }
                string temp = dest + ".download";
                try { if (File.Exists(temp)) { File.Delete(temp); } } catch { }
                HttpWebRequest request = (HttpWebRequest)WebRequest.Create(url);
                request.UserAgent = "cyberpunk-rdna2-launcher";
                request.Timeout = 30000;
                request.ReadWriteTimeout = 60000;
                long total = 0;
                using (HttpWebResponse response = (HttpWebResponse)request.GetResponse())
                using (Stream input = response.GetResponseStream())
                using (FileStream output = new FileStream(temp, FileMode.Create, FileAccess.Write, FileShare.None))
                {
                    try { total = response.ContentLength; } catch { }
                    byte[] buffer = new byte[65536];
                    long got = 0;
                    int read;
                    while ((read = input.Read(buffer, 0, buffer.Length)) > 0)
                    {
                        output.Write(buffer, 0, read);
                        got += read;
                        if (progress != null) { progress(got, total); }
                    }
                }
                if (File.Exists(dest)) { File.Delete(dest); }
                File.Move(temp, dest);
                string actual = Recovery.Sha256Hex(dest);
                string expected = expectedSha ?? "";
                if (string.IsNullOrEmpty(expected) && !string.IsNullOrEmpty(sumsUrl))
                {
                    try
                    {
                        string txt = HttpGetString(sumsUrl, 20000);
                        foreach (string rawLine in txt.Split('\n'))
                        {
                            string line = rawLine.Trim();
                            System.Text.RegularExpressions.Match m = System.Text.RegularExpressions.Regex.Match(line, "^([0-9a-fA-F]{64})\\s+\\*?(.+?)\\s*$");
                            if (m.Success && m.Groups[2].Value.Trim() == assetName)
                            {
                                expected = m.Groups[1].Value.ToLowerInvariant();
                                break;
                            }
                        }
                    }
                    catch { }
                }
                outcome.Ok = true;
                outcome.Actual = actual;
                outcome.Expected = expected;
                return outcome;
            }
            catch (Exception ex)
            {
                outcome.Ok = false;
                outcome.Error = ex.Message;
                return outcome;
            }
        }
    }
}
