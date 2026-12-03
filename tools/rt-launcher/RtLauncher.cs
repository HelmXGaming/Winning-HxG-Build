// Winning Launcher.exe: starts "Winning Launcher.ps1" (in the "app" folder beside it, as a release has it, or
// beside it) in this console window, the same as "Winning Launcher.cmd" does, for players who would rather
// double-click a program than a batch file.
// Everything the launcher does is in the .ps1, which stays readable; this only starts it.
// Built by build.ps1 in this folder (the C# compiler that comes with Windows; no downloads).
using System;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Text;

[assembly: AssemblyTitle("Winning - HxG Build launcher")]
[assembly: AssemblyDescription("Starts Winning Launcher.ps1: graphics presets, game folder, saves and Play for Winning - HxG Build")]
[assembly: AssemblyProduct("Winning - HxG Build")]
[assembly: AssemblyCompany("HxG")]
[assembly: AssemblyCopyright("GPL-3.0-or-later")]
[assembly: AssemblyVersion("1.0.0.0")]
[assembly: AssemblyFileVersion("1.0.0.0")]

static class RtLauncher {
    static int Main(string[] args) {
        string dir = AppDomain.CurrentDomain.BaseDirectory;
        string script = Path.Combine(dir, "app", "Winning Launcher.ps1");
        if (!File.Exists(script)) { script = Path.Combine(dir, "Winning Launcher.ps1"); }
        if (!File.Exists(script)) {
            Console.WriteLine("Winning Launcher.ps1 is not in the app folder beside this program.");
            Console.WriteLine("Unzip the whole release into one folder (Winning Launcher.exe and its app folder) and start it there.");
            Wait();
            return 2;
        }
        // Windows PowerShell 5.1, the one every Windows 10 and 11 has (the launcher is written for it).
        string powershell = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.System), @"WindowsPowerShell\v1.0\powershell.exe");
        if (!File.Exists(powershell)) { powershell = "powershell.exe"; }

        StringBuilder line = new StringBuilder("-NoProfile -ExecutionPolicy Bypass -File ");
        line.Append(Quote(script));
        foreach (string a in args) { line.Append(' ').Append(Quote(a)); }

        ProcessStartInfo start = new ProcessStartInfo(powershell, line.ToString());
        start.UseShellExecute = false;   // this console window: the game's questions show here
        start.WorkingDirectory = Path.GetDirectoryName(script);
        try {
            using (Process p = Process.Start(start)) {
                p.WaitForExit();
                int code = p.ExitCode;
                // 1 or 2: an error the launcher could not show itself (3: shown already), as Winning Launcher.cmd does.
                if (code == 1 || code == 2) { Wait(); }
                return code;
            }
        } catch (Exception e) {
            Console.WriteLine("Windows PowerShell could not be started: " + e.Message);
            Wait();
            return 2;
        }
    }

    // A command-line argument as Windows programs read it back (quotes and the backslashes before them).
    static string Quote(string s) {
        if (s.Length > 0 && s.IndexOfAny(new char[] { ' ', '\t', '"' }) < 0) { return s; }
        StringBuilder b = new StringBuilder("\"");
        int slashes = 0;
        foreach (char c in s) {
            if (c == '\\') { slashes++; continue; }
            if (c == '"') { b.Append('\\', slashes * 2 + 1); } else { b.Append('\\', slashes); }
            slashes = 0;
            b.Append(c);
        }
        b.Append('\\', slashes * 2);
        b.Append('"');
        return b.ToString();
    }

    static void Wait() {
        Console.WriteLine();
        Console.Write("Press Enter to close.");
        try { Console.ReadLine(); } catch { }
    }
}
