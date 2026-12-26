using System;
using System.Diagnostics;
using System.IO;
using System.Reflection;

[assembly: AssemblyTitle("cyberpunk-rdna2 Launcher")]
[assembly: AssemblyDescription("cyberpunk-rdna2 desktop launcher for the RX 6800 XT profile")]
[assembly: AssemblyProduct("cyberpunk-rdna2")]
[assembly: AssemblyCompany("cyberpunk-rdna2")]
[assembly: AssemblyCopyright("cyberpunk-rdna2 package; engine and third-party licenses unchanged")]
[assembly: AssemblyVersion("11.0.0.0")]
[assembly: AssemblyFileVersion("11.0.0.0")]

static class Program
{
    [STAThread]
    static void Main(string[] args)
    {
        string dir = AppDomain.CurrentDomain.BaseDirectory;
        string script = Path.Combine(dir, "cyberpunk-rdna2-launcher.ps1");
        if (!File.Exists(script))
        {
            return;
        }
        string quote = "\"";
        string arguments = "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "
            + quote + script + quote
            + " -Root " + quote + dir + quote;
        try
        {
            ProcessStartInfo psi = new ProcessStartInfo("powershell.exe", arguments);
            psi.WorkingDirectory = dir;
            psi.UseShellExecute = false;
            psi.CreateNoWindow = true;
            Process.Start(psi);
        }
        catch
        {
        }
    }
}
