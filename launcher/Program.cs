using System;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Windows.Forms;

namespace SPMod
{
    internal static class Program
    {
        private const string DefaultManifestUrl = "https://github.com/lampsnake/standard-procedures-mod/releases/latest/download/manifest.json";
        private const string PackUsage = "usage: SPModLauncher.exe --pack <base.pck> <overlay_dir> <out.pck>";
        private const string UpdateUsage = "usage: SPModLauncher.exe --update-only [--manifest <url>] [--game-dir <dir>]";
        private const string CleanUsage = "usage: SPModLauncher.exe --clean [--game-dir <dir>]";
        private const string GuiUsage = "usage: SPModLauncher.exe [--manifest <url>] [--no-launch] [--game-dir <dir>]";

        [STAThread]
        private static int Main(string[] args)
        {
            try
            {
                if (args.Length > 0 && (args[0] == "--remote-once" || args[0] == "--remote-install" || args[0] == "--remote-uninstall"))
                    return Remote.Run(args);
                if (args.Length > 0 && args[0] == "--pack")
                {
                    if (args.Length != 4)
                    {
                        Console.Error.WriteLine(PackUsage);
                        return 2;
                    }
                    Pck.Pack(args[1], args[2], args[3]);
                    return 0;
                }
                if (args.Length > 0 && args[0] == "--update-only")
                    return UpdateOnly(args);
                if (args.Length > 0 && args[0] == "--clean")
                    return CleanOnly(args);
                if (args.Length > 0 && args[0] == "--stats")
                    return StatsOnly();
                return RunGui(args);
            }
            catch (Exception ex)
            {
                Console.Error.WriteLine("error: " + ex.Message);
                return 1;
            }
        }

        private static int RunGui(string[] args)
        {
            string manifestUrl = DefaultManifestUrl;
            string gameDir = Path.GetDirectoryName(Assembly.GetExecutingAssembly().Location);
            bool noLaunch = false;
            for (int i = 0; i < args.Length; i++)
            {
                if (args[i] == "--manifest" && i + 1 < args.Length)
                    manifestUrl = args[++i];
                else if (args[i] == "--game-dir" && i + 1 < args.Length)
                    gameDir = args[++i];
                else if (args[i] == "--no-launch")
                    noLaunch = true;
                else
                {
                    Console.Error.WriteLine(PackUsage);
                    Console.Error.WriteLine(UpdateUsage);
                    Console.Error.WriteLine(GuiUsage);
                    return 2;
                }
            }

            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            Application.Run(new LauncherForm(gameDir, manifestUrl, noLaunch));
            return Environment.ExitCode;
        }

        private static int UpdateOnly(string[] args)
        {
            string manifestUrl = DefaultManifestUrl;
            string gameDir = Path.GetDirectoryName(Assembly.GetExecutingAssembly().Location);
            for (int i = 1; i < args.Length; i++)
            {
                if (args[i] == "--manifest" && i + 1 < args.Length)
                    manifestUrl = args[++i];
                else if (args[i] == "--game-dir" && i + 1 < args.Length)
                    gameDir = args[++i];
                else
                {
                    Console.Error.WriteLine(UpdateUsage);
                    return 2;
                }
            }

            try
            {
                UpdateResult result = Updater.Run(gameDir, manifestUrl, Progress, delegate() { return IsGameRunning(gameDir); }, true);
                if (result.Updated)
                    Console.WriteLine("UPDATE_OK mode=" + result.Mode + " version=" + result.Version);
                else if (result.Version != null)
                    Console.WriteLine("UP_TO_DATE version=" + result.Version);
                else
                    Console.WriteLine("LAUNCH_EXISTING");
                return 0;
            }
            catch (Exception ex)
            {
                Console.WriteLine("UPDATE_FAIL " + ex.Message);
                return 1;
            }
        }

        private static int CleanOnly(string[] args)
        {
            string gameDir = Path.GetDirectoryName(Assembly.GetExecutingAssembly().Location);
            for (int i = 1; i < args.Length; i++)
            {
                if (args[i] == "--game-dir" && i + 1 < args.Length)
                    gameDir = args[++i];
                else
                {
                    Console.Error.WriteLine(CleanUsage);
                    return 2;
                }
            }
            try
            {
                if (IsGameRunning(gameDir))
                {
                    Console.WriteLine("CLEAN_FAIL Закройте игру Standard Procedures (Standard_Procedures.exe) и повторите.");
                    return 1;
                }
                Updater.CleanOldMods(gameDir, true, true);
                Console.WriteLine("CLEAN_OK");
                return 0;
            }
            catch (Exception ex)
            {
                Console.WriteLine("CLEAN_FAIL " + ex.Message);
                return 1;
            }
        }

        private static int StatsOnly()
        {
            TelemetrySnapshot snapshot = Telemetry.GetSnapshot();
            if (!snapshot.Available)
            {
                Console.WriteLine("STATS_FAIL");
                return 1;
            }
            Console.WriteLine("STATS downloads=" + snapshot.Downloads + " launches=" + snapshot.Launches
                + " online=" + snapshot.OnlineCount + " users=" + snapshot.Users.Count);
            foreach (TelemetryUser user in snapshot.Users)
            {
                Console.WriteLine("USER steam=" + user.SteamId + " name=" + user.Name + " mod=" + user.ModVersion
                    + " game=" + user.GameVersion + " last=" + user.LastSeen + " in_game=" + user.InGame);
            }
            return 0;
        }

        private static void Progress(int percent, string message)
        {
            Console.Error.WriteLine(message + " (" + percent + "%)");
        }

        internal static bool IsGameRunning(string gameDir)
        {
            string dir = Path.GetFullPath(gameDir).TrimEnd(Path.DirectorySeparatorChar);
            foreach (Process process in Process.GetProcessesByName("Standard_Procedures"))
            {
                try
                {
                    // Only the copy launched from this folder uses this Standard_Procedures.pck.
                    string processDir = Path.GetDirectoryName(process.MainModule.FileName).TrimEnd(Path.DirectorySeparatorChar);
                    if (string.Equals(processDir, dir, StringComparison.OrdinalIgnoreCase))
                        return true;
                }
                catch (Exception)
                {
                    return true;
                }
                finally
                {
                    process.Dispose();
                }
            }
            return false;
        }
    }
}
