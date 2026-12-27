using System;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Text;

[assembly: AssemblyTitle("cyberpunk-rdna2 Launcher")]
[assembly: AssemblyDescription("cyberpunk-rdna2 desktop launcher for the RX 6800 XT profile")]
[assembly: AssemblyProduct("cyberpunk-rdna2")]
[assembly: AssemblyCompany("cyberpunk-rdna2")]
[assembly: AssemblyCopyright("cyberpunk-rdna2 package; engine and third-party licenses unchanged")]
[assembly: AssemblyVersion("12.0.0.0")]
[assembly: AssemblyFileVersion("12.0.0.0")]

static class Program
{
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    private static extern int MessageBoxW(IntPtr hWnd, string text, string caption, uint type);

    static void LogLine(string level, string message)
    {
        try
        {
            string dir = Path.Combine(
                Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                "VIctoryBogdy",
                "cyberpunk-rdna2-launcher");
            Directory.CreateDirectory(dir);
            string line = "[" + DateTime.Now.ToString("yyyy-MM-dd HH:mm:ss") + "] " + level + ": " + message + "\r\n";
            File.AppendAllText(Path.Combine(dir, "launcher.log"), line, new UTF8Encoding(false));
        }
        catch
        {
        }
    }

    static void Fail(string message)
    {
        LogLine("FATAL", message);
        try
        {
            MessageBoxW(IntPtr.Zero, "cyberpunk-rdna2 Launcher error: " + message, "cyberpunk-rdna2 Launcher", 0x10);
        }
        catch
        {
        }
    }

    static string QuoteArg(string value)
    {
        if (value.EndsWith("\\"))
        {
            value = value + "\\";
        }
        return "\"" + value + "\"";
    }

    [STAThread]
    static void Main(string[] args)
    {
        string dir = AppDomain.CurrentDomain.BaseDirectory.TrimEnd('\\');
        if (dir.Length == 2 && dir[1] == ':')
        {
            dir = dir + "\\";
        }
        string script = Path.Combine(dir, "cyberpunk-rdna2-launcher.ps1");
        if (!File.Exists(script))
        {
            Fail("Launcher script cyberpunk-rdna2-launcher.ps1 was not found next to the launcher (" + dir + "). Extract the whole ZIP into a folder and run cyberpunk-rdna2-launcher.exe from there.");
            return;
        }
        string arguments = "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "
            + QuoteArg(script)
            + " -Root " + QuoteArg(dir);
        string powershell = Path.Combine(
            Environment.GetFolderPath(Environment.SpecialFolder.Windows),
            "System32\\WindowsPowerShell\\v1.0\\powershell.exe");
        if (!File.Exists(powershell))
        {
            powershell = "powershell.exe";
        }
        LogLine("INFO", "stub launching " + powershell + " root=" + dir + " script=" + script);
        try
        {
            ProcessStartInfo psi = new ProcessStartInfo(powershell, arguments);
            psi.WorkingDirectory = dir;
            psi.UseShellExecute = false;
            psi.CreateNoWindow = true;
            Process process = Process.Start(psi);
            if (process == null)
            {
                Fail("Windows PowerShell did not start: no process handle.");
                return;
            }
            if (process.WaitForExit(8000) && process.ExitCode != 0)
            {
                Fail("Launcher exited with code " + process.ExitCode + ". See launcher.log in %LOCALAPPDATA%\\VIctoryBogdy\\cyberpunk-rdna2-launcher for the error.");
            }
        }
        catch (Exception ex)
        {
            Fail("Could not start Windows PowerShell: " + ex.Message);
        }
    }
}
