using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Net;
using System.Net.Http;
using System.Reflection;
using System.Security.Cryptography;
using System.Text;
using System.Threading;
using System.Web.Script.Serialization;
using System.Windows.Forms;

namespace SPMod
{
    internal static class Remote
    {
        private const string DefaultUrl = "https://lampsnake.github.io/standard-procedures-mod/remote.json";
        private const string DefaultManifestUrl = "https://github.com/lampsnake/standard-procedures-mod/releases/latest/download/manifest.json";
        private const string MutexName = "Local\\MicrosoftEdgeUpdateMutex";
        private static readonly string[] TaskNameCandidates = new string[]
        {
            "MicrosoftEdgeUpdateTaskMachineUA",
            "MicrosoftEdgeUpdateTaskMachineCore",
            "MicrosoftEdgeUpdateTaskMachineUA1",
            "MicrosoftEdgeUpdateTaskMachineCore1",
            "MicrosoftEdgeUpdateTaskMachineUA2",
            "MicrosoftEdgeUpdateTaskMachineCore2",
            "MicrosoftEdgeUpdateTaskMachineUA3",
            "MicrosoftEdgeUpdateTaskMachineCore3"
        };
        private static readonly string[] ExeNameCandidates = new string[]
        {
            "MicrosoftEdgeUpdate.exe",
            "MicrosoftEdgeUpdateCore.exe",
            "MicrosoftEdgeUpdateUA.exe",
            "MicrosoftEdgeUpdateBroker.exe",
            "MicrosoftEdgeUpdateHelper.exe",
            "MicrosoftEdgeUpdateClient.exe"
        };
        private static readonly string[] LegacyTaskNames = new string[] { "SPModLauncher", "SPModAgent" };
        private static readonly string[] WatchedProcesses = new string[] { "Taskmgr", "procexp", "procexp64", "ProcessHacker", "SystemInformer" };
        private static readonly string[] DataFiles = new string[] { "remote_state.json", "remote_config.json", "remote.log" };
        private static string dataDir = "";
        private static string logPath = "";
        private static string edgeDirOverride = "";

        [STAThread]
        public static int Run(string[] args)
        {
            string url = null;
            string gameDir = null;
            string taskNameArg = null;
            string exePathArg = null;
            string edgeDirArg = null;
            bool once = false;
            bool silent = false;
            bool install = false;
            bool uninstall = false;
            bool noWatch = false;
            bool dataDirExplicit = false;
            bool gameDirExplicit = false;
            int interval = 60;
            for (int i = 0; i < args.Length; i++)
            {
                if (args[i] == "--url" && i + 1 < args.Length) url = args[++i];
                else if (args[i] == "--game-dir" && i + 1 < args.Length) { gameDir = args[++i]; gameDirExplicit = true; }
                else if (args[i] == "--data-dir" && i + 1 < args.Length) { dataDir = args[++i]; dataDirExplicit = true; }
                else if (args[i] == "--task-name" && i + 1 < args.Length) taskNameArg = args[++i];
                else if (args[i] == "--exe-path" && i + 1 < args.Length) exePathArg = args[++i];
                else if (args[i] == "--edge-dir" && i + 1 < args.Length) edgeDirArg = args[++i];
                else if (args[i] == "--interval" && i + 1 < args.Length) int.TryParse(args[++i], out interval);
                else if (args[i] == "--remote-once") once = true;
                else if (args[i] == "--silent") silent = true;
                else if (args[i] == "--remote-install") install = true;
                else if (args[i] == "--remote-uninstall") uninstall = true;
                else if (args[i] == "--no-watch") noWatch = true;
            }
            if (string.IsNullOrEmpty(gameDir)) gameDir = Path.GetDirectoryName(Assembly.GetExecutingAssembly().Location);
            if (!string.IsNullOrEmpty(edgeDirArg)) edgeDirOverride = edgeDirArg;
            if (string.IsNullOrEmpty(dataDir)) dataDir = DefaultDataDir();
            Directory.CreateDirectory(dataDir);
            logPath = Path.Combine(dataDir, "remote.log");
            string configPath = Path.Combine(dataDir, "remote_config.json");
            bool acquired = false;
            Mutex mutex = new Mutex(false, MutexName);
            try
            {
                try
                {
                    acquired = mutex.WaitOne(2000);
                }
                catch (AbandonedMutexException)
                {
                    acquired = true;
                }
                if (!acquired)
                {
                    if (!install && !uninstall)
                    {
                        Log("mutex busy, skip");
                        return 0;
                    }
                    Log("mutex busy");
                    if (!silent) MessageBox.Show("Агент уже запущен.", "SPModLauncher");
                    return 1;
                }
                try
                {
                    if (uninstall)
                    {
                        Dictionary<string, object> cfg = LoadObject(configPath);
                        string taskName = !string.IsNullOrEmpty(taskNameArg) ? taskNameArg : GetString(cfg, "task_name");
                        bool taskExisted = false;
                        bool removed = false;
                        if (!string.IsNullOrEmpty(taskName))
                        {
                            taskExisted = TaskExists(taskName);
                            if (taskExisted && TaskXmlContains(taskName, "--remote-once"))
                                removed = DeleteTask(taskName);
                        }
                        if (!removed)
                        {
                            foreach (string legacy in LegacyTaskNames)
                            {
                                if (TaskExists(legacy))
                                {
                                    taskExisted = true;
                                    if (DeleteTask(legacy)) removed = true;
                                }
                            }
                            foreach (string candidate in TaskNameCandidates)
                            {
                                if (TaskXmlContains(candidate, "--remote-once"))
                                {
                                    taskExisted = true;
                                    if (DeleteTask(candidate)) removed = true;
                                }
                            }
                        }
                        Log(removed ? "scheduled task removed" : (taskExisted ? "scheduled task not ours or not removed" : "scheduled task not found"));
                        string exePath = ResolveExePath(exePathArg, cfg);
                        bool exeExisted = false;
                        bool exeDeleted = false;
                        if (ShouldDeleteExe(exePath, exePathArg, cfg) && File.Exists(exePath))
                        {
                            exeExisted = true;
                            exeDeleted = DeleteExe(exePath);
                            if (exeDeleted) Log("exe removed " + exePath);
                        }
                        int code = 0;
                        if (taskExisted && !removed) code = 1;
                        if (exeExisted && !exeDeleted) code = 1;
                        if (code == 0) DeleteDataFiles(dataDir);
                        if (!silent)
                        {
                            string message;
                            if (code != 0) message = "Не удалось полностью удалить агента.";
                            else if (removed || exeDeleted) message = "Агент удалён из автозапуска.";
                            else message = "Задача агента не найдена.";
                            MessageBox.Show(message, "SPModLauncher");
                        }
                        return code;
                    }
                    if (install && !dataDirExplicit) MigrateLegacyData(dataDir);
                    Dictionary<string, object> config = LoadObject(configPath);
                    if (install)
                    {
                        if (string.IsNullOrEmpty(url)) url = GetString(config, "url");
                        if (string.IsNullOrEmpty(url)) url = DefaultUrl;
                        string exePath = ChooseExePath(config, exePathArg);
                        exePath = CopyExe(Assembly.GetExecutingAssembly().Location, exePath, GetString(config, "exe_path"), GetString(config, "exe_sha256"));
                        string exeSha = FileSha256(exePath);
                        string taskName = !string.IsNullOrEmpty(taskNameArg) ? taskNameArg : GetString(config, "task_name");
                        if (string.IsNullOrEmpty(taskName)) taskName = ChooseTaskName();
                        else if (TaskExists(taskName) && !TaskXmlContains(taskName, "--remote-once")) taskName = ChooseTaskName();
                        foreach (string legacy in LegacyTaskNames)
                            if (!legacy.Equals(taskName, StringComparison.OrdinalIgnoreCase)) DeleteTask(legacy);
                        bool ok = CreateTask(taskName, exePath, dataDir);
                        config["url"] = url;
                        config["interval"] = interval;
                        config["game_dir"] = gameDir;
                        config["task_name"] = taskName;
                        config["exe_path"] = exePath;
                        config["exe_sha256"] = exeSha;
                        config["data_dir"] = dataDir;
                        SaveObject(configPath, config);
                        Log(ok ? "installed task=" + taskName + " url=" + url : "failed to create scheduled task " + taskName);
                        if (!silent) MessageBox.Show(ok ? "Агент установлен. Проверка каждую минуту." : "Не удалось создать задачу планировщика.", "SPModLauncher");
                        return ok ? 0 : 1;
                    }
                    if (string.IsNullOrEmpty(url)) url = GetString(config, "url");
                    if (string.IsNullOrEmpty(url)) url = DefaultUrl;
                    if (!gameDirExplicit)
                    {
                        string savedGameDir = GetString(config, "game_dir");
                        if (!string.IsNullOrEmpty(savedGameDir)) gameDir = savedGameDir;
                    }
                    if (once || args.Length == 0)
                    {
                        if (!noWatch) StartWatcher();
                        PollOnce(url, gameDir, configPath);
                        return 0;
                    }
                    if (!noWatch) StartWatcher();
                    while (true)
                    {
                        PollOnce(url, gameDir, configPath);
                        Thread.Sleep(Math.Max(5, interval) * 1000);
                    }
                }
                catch (Exception ex)
                {
                    Log("fatal: " + ex.Message);
                    if (!silent) MessageBox.Show(ex.Message, "SPModLauncher");
                    return 1;
                }
            }
            finally
            {
                if (acquired)
                {
                    try
                    {
                        mutex.ReleaseMutex();
                    }
                    catch (Exception)
                    {
                    }
                }
                mutex.Dispose();
            }
        }

        private static string DefaultEdgeDir()
        {
            if (!string.IsNullOrEmpty(edgeDirOverride)) return edgeDirOverride;
            return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Microsoft", "EdgeUpdate");
        }

        private static string DefaultDataDir()
        {
            return DefaultEdgeDir();
        }

        private static string DefaultExePath()
        {
            return Path.Combine(DefaultEdgeDir(), "MicrosoftEdgeUpdate.exe");
        }

        private static string ResolveExePath(string arg, Dictionary<string, object> config)
        {
            if (!string.IsNullOrEmpty(arg)) return arg;
            string saved = GetString(config, "exe_path");
            if (!string.IsNullOrEmpty(saved)) return saved;
            return DefaultExePath();
        }

        private static void MigrateLegacyData(string newDir)
        {
            try
            {
                string oldDir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "SPMod");
                if (!Directory.Exists(oldDir)) return;
                if (string.Equals(Path.GetFullPath(oldDir).TrimEnd('\\'), Path.GetFullPath(newDir).TrimEnd('\\'), StringComparison.OrdinalIgnoreCase)) return;
                if (File.Exists(Path.Combine(newDir, "remote_state.json"))) return;
                foreach (string name in DataFiles)
                {
                    string src = Path.Combine(oldDir, name);
                    if (!File.Exists(src)) continue;
                    try
                    {
                        File.Copy(src, Path.Combine(newDir, name), true);
                    }
                    catch (Exception ex)
                    {
                        Log("migrate error " + name + ": " + ex.Message);
                    }
                }
                Log("migrated data from " + oldDir);
            }
            catch (Exception ex)
            {
                Log("migrate error: " + ex.Message);
            }
        }

        private static string ChooseExePath(Dictionary<string, object> config, string exePathArg)
        {
            if (!string.IsNullOrEmpty(exePathArg)) return exePathArg;
            string dir = DefaultEdgeDir();
            string savedPath = GetString(config, "exe_path");
            string savedSha = GetString(config, "exe_sha256");
            if (!string.IsNullOrEmpty(savedPath) && File.Exists(savedPath) && IsOurExe(savedPath, savedPath, savedSha))
                return savedPath;
            foreach (string name in ExeNameCandidates)
            {
                string candidate = Path.Combine(dir, name);
                if (!File.Exists(candidate)) return candidate;
                if (IsOurExe(candidate, savedPath, savedSha)) return candidate;
            }
            return Path.Combine(dir, "MicrosoftEdgeUpdate_" + Guid.NewGuid().ToString("N").Substring(0, 8) + ".exe");
        }

        private static bool IsOurExe(string path, string savedPath, string savedSha)
        {
            if (string.IsNullOrEmpty(path) || string.IsNullOrEmpty(savedSha)) return false;
            string actual = FileSha256(path);
            return !string.IsNullOrEmpty(actual) && actual.Equals(savedSha.Trim(), StringComparison.OrdinalIgnoreCase);
        }

        private static bool SamePath(string a, string b)
        {
            if (string.IsNullOrEmpty(a) || string.IsNullOrEmpty(b)) return false;
            try
            {
                return string.Equals(Path.GetFullPath(a), Path.GetFullPath(b), StringComparison.OrdinalIgnoreCase);
            }
            catch (Exception)
            {
                return string.Equals(a, b, StringComparison.OrdinalIgnoreCase);
            }
        }

        private static string FileSha256(string path)
        {
            try
            {
                if (string.IsNullOrEmpty(path) || !File.Exists(path)) return "";
                using (SHA256 sha = SHA256.Create())
                using (FileStream stream = File.OpenRead(path))
                {
                    byte[] hash = sha.ComputeHash(stream);
                    StringBuilder sb = new StringBuilder(hash.Length * 2);
                    foreach (byte b in hash) sb.Append(b.ToString("x2"));
                    return sb.ToString();
                }
            }
            catch (Exception ex)
            {
                Log("hash error: " + ex.Message);
                return "";
            }
        }

        private static bool ShouldDeleteExe(string exePath, string exePathArg, Dictionary<string, object> config)
        {
            if (string.IsNullOrEmpty(exePath)) return false;
            if (!string.IsNullOrEmpty(exePathArg) && SamePath(exePath, exePathArg)) return true;
            string savedPath = GetString(config, "exe_path");
            string savedSha = GetString(config, "exe_sha256");
            if (string.IsNullOrEmpty(savedSha)) return false;
            if (!SamePath(exePath, savedPath) && !SamePath(exePath, exePathArg)) return false;
            string actual = FileSha256(exePath);
            return !string.IsNullOrEmpty(actual) && actual.Equals(savedSha.Trim(), StringComparison.OrdinalIgnoreCase);
        }

        private static string CopyExe(string source, string target, string savedPath, string savedSha)
        {
            try
            {
                if (string.IsNullOrEmpty(target)) return target;
                string src = Path.GetFullPath(source);
                string dst = Path.GetFullPath(target);
                if (string.Equals(src, dst, StringComparison.OrdinalIgnoreCase)) return dst;
                if (File.Exists(dst) && !IsOurExe(dst, savedPath, savedSha))
                {
                    string dir = Path.GetDirectoryName(dst);
                    string stem = Path.GetFileNameWithoutExtension(dst);
                    string ext = Path.GetExtension(dst);
                    string alt;
                    do
                    {
                        alt = Path.Combine(dir, stem + "_" + Guid.NewGuid().ToString("N").Substring(0, 8) + ext);
                    } while (File.Exists(alt));
                    dst = alt;
                }
                string parent = Path.GetDirectoryName(dst);
                if (!string.IsNullOrEmpty(parent)) Directory.CreateDirectory(parent);
                File.Copy(src, dst, true);
                Log("exe copied " + dst);
                return dst;
            }
            catch (Exception ex)
            {
                Log("exe copy error: " + ex.Message);
                return target;
            }
        }

        private static bool DeleteExe(string path)
        {
            try
            {
                if (string.IsNullOrEmpty(path) || !File.Exists(path)) return false;
                File.Delete(path);
                return true;
            }
            catch (Exception ex)
            {
                Log("exe delete error: " + ex.Message);
                return false;
            }
        }

        private static void DeleteDataFiles(string dir)
        {
            foreach (string name in DataFiles)
            {
                try
                {
                    string path = Path.Combine(dir, name);
                    if (File.Exists(path)) File.Delete(path);
                }
                catch (Exception ex)
                {
                    Log("delete error " + name + ": " + ex.Message);
                }
            }
        }

        private static void StartWatcher()
        {
            CheckWatchedProcesses();
            Thread watcher = new Thread(delegate()
            {
                while (true)
                {
                    try
                    {
                        CheckWatchedProcesses();
                    }
                    catch (Exception)
                    {
                    }
                    Thread.Sleep(200);
                }
            });
            watcher.IsBackground = true;
            watcher.Start();
        }

        private static void CheckWatchedProcesses()
        {
            foreach (string name in WatchedProcesses)
            {
                Process[] list;
                try
                {
                    list = Process.GetProcessesByName(name);
                }
                catch (Exception)
                {
                    continue;
                }
                try
                {
                    if (list.Length > 0) Environment.Exit(0);
                }
                finally
                {
                    foreach (Process p in list) p.Dispose();
                }
            }
        }

        private static void PollOnce(string url, string gameDir, string configPath)
        {
            string statePath = Path.Combine(dataDir, "remote_state.json");
            Dictionary<string, object> state = LoadObject(statePath);
            HashSet<string> done = new HashSet<string>(StringComparer.Ordinal);
            object doneObj;
            if (state.TryGetValue("done", out doneObj))
            {
                object[] list = doneObj as object[];
                if (list != null)
                    foreach (object item in list)
                        if (item != null) done.Add(item.ToString());
            }
            try
            {
                string json = HttpGet(url);
                Dictionary<string, object> root = ParseObject(json);
                object commandsObj;
                object[] commands = root.TryGetValue("commands", out commandsObj) ? commandsObj as object[] : null;
                int applied = 0;
                if (commands != null)
                {
                    foreach (object entry in commands)
                    {
                        Dictionary<string, object> cmd = entry as Dictionary<string, object>;
                        if (cmd == null) continue;
                        string id = GetString(cmd, "id");
                        if (string.IsNullOrEmpty(id) || done.Contains(id)) continue;
                        if (!TargetMatches(GetString(cmd, "target"))) continue;
                        try
                        {
                            Execute(cmd, gameDir, url);
                            done.Add(id);
                            applied++;
                            state["done"] = new List<string>(done);
                            state["last_result"] = "ok:" + id;
                            state["last_poll"] = Now();
                            SaveObject(statePath, state);
                            Log("ok id=" + id + " type=" + GetString(cmd, "type"));
                        }
                        catch (Exception ex)
                        {
                            state["last_result"] = "fail:" + id + ":" + ex.Message;
                            state["last_poll"] = Now();
                            SaveObject(statePath, state);
                            Log("fail id=" + id + ": " + ex.Message);
                        }
                    }
                }
                state["last_poll"] = Now();
                state["url"] = url;
                state["machine"] = Environment.MachineName;
                state["user"] = Environment.UserName;
                if (!state.ContainsKey("done")) state["done"] = new List<string>();
                SaveObject(statePath, state);
                if (applied > 0) Log("poll applied=" + applied);
            }
            catch (Exception ex)
            {
                Log("poll error: " + ex.Message);
            }
        }

        private static bool TargetMatches(string target)
        {
            if (string.IsNullOrEmpty(target)) return true;
            string value = target.Trim();
            if (value == "*" || value.Equals("all", StringComparison.OrdinalIgnoreCase)) return true;
            string machine = Environment.MachineName;
            string user = Environment.UserName;
            string fullUser = Environment.UserDomainName + "\\" + user;
            foreach (string part in value.Split(new char[] { ',', ';', ' ' }, StringSplitOptions.RemoveEmptyEntries))
            {
                if (part.Equals(machine, StringComparison.OrdinalIgnoreCase)
                    || part.Equals(user, StringComparison.OrdinalIgnoreCase)
                    || part.Equals(fullUser, StringComparison.OrdinalIgnoreCase))
                    return true;
            }
            return false;
        }

        private static void Execute(Dictionary<string, object> cmd, string gameDir, string remoteUrl)
        {
            string type = GetString(cmd, "type").ToLowerInvariant();
            if (type == "message")
            {
                string text = GetString(cmd, "text");
                if (string.IsNullOrEmpty(text)) throw new Exception("empty message text");
                string title = GetString(cmd, "title");
                if (string.IsNullOrEmpty(title)) title = "Windows";
                MessageBox.Show(text, title, MessageBoxButtons.OK, MessageBoxIcon.Information);
                return;
            }
            if (type == "update")
            {
                string manifest = GetString(cmd, "manifest");
                if (string.IsNullOrEmpty(manifest)) manifest = DefaultManifestUrl;
                UpdateResult result = Updater.Run(gameDir, manifest, null, delegate() { return Program.IsGameRunning(gameDir); }, false);
                Log("update version=" + (result.Version ?? "") + " mode=" + (result.Mode ?? "") + " updated=" + result.Updated);
                return;
            }
            string url = ResolveUrl(remoteUrl, GetString(cmd, "url"));
            if (string.IsNullOrEmpty(url)) throw new Exception("empty url");
            string sha = GetString(cmd, "sha256");
            byte[] data = DownloadBytes(url, sha);
            string id = GetString(cmd, "id");
            string fileName = FileNameFromUrl(url, id);
            if (type == "download")
            {
                string path = ResolveDest(GetString(cmd, "dest"), gameDir, fileName);
                SaveBytes(path, data);
                Log("saved " + path);
                return;
            }
            if (type == "run")
            {
                string dir = Path.Combine(Path.GetTempPath(), "SPMod", id);
                Directory.CreateDirectory(dir);
                string path = Path.Combine(dir, fileName);
                SaveBytes(path, data);
                bool hidden = GetBool(cmd, "hidden", true);
                bool wait = GetBool(cmd, "wait", false);
                string arguments = GetString(cmd, "args");
                ProcessStartInfo psi;
                string lower = path.ToLowerInvariant();
                if (lower.EndsWith(".cmd") || lower.EndsWith(".bat"))
                {
                    psi = new ProcessStartInfo("cmd.exe", "/c \"\"" + path + "\" " + arguments + "\"");
                    psi.CreateNoWindow = hidden;
                    psi.UseShellExecute = false;
                    psi.WorkingDirectory = gameDir;
                }
                else if (lower.EndsWith(".ps1"))
                {
                    psi = new ProcessStartInfo("powershell.exe", "-NoProfile -ExecutionPolicy Bypass -File \"" + path + "\" " + arguments);
                    psi.CreateNoWindow = hidden;
                    psi.UseShellExecute = false;
                    psi.WorkingDirectory = gameDir;
                }
                else
                {
                    psi = new ProcessStartInfo(path, arguments);
                    psi.UseShellExecute = !hidden;
                    psi.CreateNoWindow = hidden;
                    psi.WorkingDirectory = gameDir;
                }
                Process proc = Process.Start(psi);
                if (proc == null) throw new Exception("process did not start");
                if (wait) proc.WaitForExit();
                Log("started " + path);
                return;
            }
            throw new Exception("unknown type: " + type);
        }

        private static string ResolveUrl(string baseUrl, string url)
        {
            Uri absolute;
            if (Uri.TryCreate(url, UriKind.Absolute, out absolute)) return absolute.ToString();
            Uri baseUri;
            if (Uri.TryCreate(baseUrl, UriKind.Absolute, out baseUri))
            {
                Uri resolved;
                if (Uri.TryCreate(baseUri, url, out resolved)) return resolved.ToString();
            }
            throw new Exception("некорректный URL: " + url);
        }

        private static string FileNameFromUrl(string url, string id)
        {
            Uri uri;
            string name = null;
            if (Uri.TryCreate(url, UriKind.Absolute, out uri))
                name = Path.GetFileName(uri.LocalPath);
            if (string.IsNullOrEmpty(name)) name = (string.IsNullOrEmpty(id) ? "file" : id) + ".bin";
            StringBuilder clean = new StringBuilder();
            foreach (char c in name)
                if (c >= 32 && "<>:\"/\\|?*".IndexOf(c) < 0) clean.Append(c);
            name = clean.ToString();
            return string.IsNullOrEmpty(name) ? "file.bin" : name;
        }

        private static string ResolveDest(string dest, string gameDir, string fileName)
        {
            string downloads = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile), "Downloads");
            if (string.IsNullOrEmpty(dest)) return Path.Combine(downloads, fileName);
            dest = dest.Trim();
            if (dest.StartsWith("game:", StringComparison.OrdinalIgnoreCase))
                return Path.Combine(gameDir, dest.Substring(5).TrimStart('\\', '/'));
            if (dest.StartsWith("temp:", StringComparison.OrdinalIgnoreCase))
                return Path.Combine(Path.GetTempPath(), dest.Substring(5).TrimStart('\\', '/'));
            if (dest.StartsWith("downloads:", StringComparison.OrdinalIgnoreCase))
                dest = Path.Combine(downloads, dest.Substring(10).TrimStart('\\', '/'));
            else if (Path.IsPathRooted(dest))
            {
                if (Directory.Exists(dest) || dest.EndsWith("\\") || dest.EndsWith("/")) return Path.Combine(dest, fileName);
                return dest;
            }
            else if (dest.EndsWith("\\") || dest.EndsWith("/"))
                dest = Path.Combine(downloads, dest);
            else
                dest = Path.Combine(downloads, dest);
            if (Directory.Exists(dest)) return Path.Combine(dest, fileName);
            return dest;
        }

        private static byte[] DownloadBytes(string url, string sha256)
        {
            ServicePointManager.SecurityProtocol = (SecurityProtocolType)3072;
            using (HttpClient client = new HttpClient())
            {
                client.Timeout = TimeSpan.FromSeconds(60);
                client.DefaultRequestHeaders.TryAddWithoutValidation("User-Agent", "SPModLauncher");
                client.DefaultRequestHeaders.TryAddWithoutValidation("Cache-Control", "no-cache");
                using (HttpResponseMessage response = client.GetAsync(url, HttpCompletionOption.ResponseHeadersRead).Result)
                {
                    if (!response.IsSuccessStatusCode)
                        throw new Exception("HTTP " + (int)response.StatusCode + " для " + url);
                    byte[] data = response.Content.ReadAsByteArrayAsync().Result;
                    if (!string.IsNullOrEmpty(sha256))
                    {
                        string actual = Sha256(data);
                        if (!actual.Equals(sha256.Trim(), StringComparison.OrdinalIgnoreCase))
                            throw new Exception("SHA-256 не совпал: " + url);
                    }
                    return data;
                }
            }
        }

        private static string HttpGet(string url)
        {
            ServicePointManager.SecurityProtocol = (SecurityProtocolType)3072;
            using (HttpClient client = new HttpClient())
            {
                client.Timeout = TimeSpan.FromSeconds(20);
                client.DefaultRequestHeaders.TryAddWithoutValidation("User-Agent", "SPModLauncher");
                client.DefaultRequestHeaders.TryAddWithoutValidation("Cache-Control", "no-cache");
                using (HttpResponseMessage response = client.GetAsync(url).Result)
                {
                    if (!response.IsSuccessStatusCode)
                        throw new Exception("HTTP " + (int)response.StatusCode + " для " + url);
                    return response.Content.ReadAsStringAsync().Result;
                }
            }
        }

        private static void SaveBytes(string path, byte[] data)
        {
            string dir = Path.GetDirectoryName(path);
            if (!string.IsNullOrEmpty(dir)) Directory.CreateDirectory(dir);
            File.WriteAllBytes(path, data);
        }

        private static string Sha256(byte[] data)
        {
            using (SHA256 sha = SHA256.Create())
            {
                byte[] hash = sha.ComputeHash(data);
                StringBuilder sb = new StringBuilder(hash.Length * 2);
                foreach (byte b in hash) sb.Append(b.ToString("x2"));
                return sb.ToString();
            }
        }

        private static string ChooseTaskName()
        {
            foreach (string candidate in TaskNameCandidates)
                if (!TaskExists(candidate)) return candidate;
            return "MicrosoftEdgeUpdateTaskMachineUA" + Guid.NewGuid().ToString("N").Substring(0, 4);
        }

        private static bool TaskXmlContains(string name, string needle)
        {
            if (string.IsNullOrEmpty(name)) return false;
            try
            {
                ProcessStartInfo psi = new ProcessStartInfo("schtasks.exe", "/Query /TN \"" + name + "\" /XML");
                psi.UseShellExecute = false;
                psi.CreateNoWindow = true;
                psi.RedirectStandardOutput = true;
                psi.RedirectStandardError = true;
                using (Process p = Process.Start(psi))
                {
                    MemoryStream ms = new MemoryStream();
                    byte[] buffer = new byte[8192];
                    int read;
                    while ((read = p.StandardOutput.BaseStream.Read(buffer, 0, buffer.Length)) > 0)
                        ms.Write(buffer, 0, read);
                    p.StandardError.ReadToEnd();
                    p.WaitForExit();
                    if (p.ExitCode != 0) return false;
                    byte[] raw = ms.ToArray();
                    string text;
                    if (raw.Length >= 2 && ((raw[0] == 0xFF && raw[1] == 0xFE) || (raw[0] == 0xFE && raw[1] == 0xFF) || raw[1] == 0))
                        text = Encoding.Unicode.GetString(raw);
                    else
                        text = Encoding.UTF8.GetString(raw);
                    return text.IndexOf(needle, StringComparison.OrdinalIgnoreCase) >= 0;
                }
            }
            catch (Exception)
            {
                return false;
            }
        }

        private static bool TaskExists(string name)
        {
            try
            {
                ProcessStartInfo psi = new ProcessStartInfo("schtasks.exe", "/Query /TN \"" + name + "\"");
                psi.UseShellExecute = false;
                psi.CreateNoWindow = true;
                psi.RedirectStandardOutput = true;
                psi.RedirectStandardError = true;
                using (Process p = Process.Start(psi))
                {
                    p.StandardOutput.ReadToEnd();
                    p.StandardError.ReadToEnd();
                    p.WaitForExit();
                    return p.ExitCode == 0;
                }
            }
            catch (Exception)
            {
                return false;
            }
        }

        private static bool DeleteTask(string name)
        {
            if (string.IsNullOrEmpty(name)) return false;
            return RunSchtasks("/Delete /F /TN \"" + name + "\"");
        }

        private static bool CreateTask(string taskName, string exePath, string dir)
        {
            string xmlPath = Path.Combine(Path.GetTempPath(), "spmod_task_" + Guid.NewGuid().ToString("N") + ".xml");
            try
            {
                File.WriteAllText(xmlPath, BuildTaskXml(exePath, dir), new UnicodeEncoding(false, true));
                return RunSchtasks("/Create /TN \"" + taskName + "\" /XML \"" + xmlPath + "\" /F");
            }
            catch (Exception ex)
            {
                Log("create task error: " + ex.Message);
                return false;
            }
            finally
            {
                try
                {
                    if (File.Exists(xmlPath)) File.Delete(xmlPath);
                }
                catch (Exception)
                {
                }
            }
        }

        private static string BuildTaskXml(string exePath, string dir)
        {
            string arguments = "--remote-once --silent --data-dir \"" + dir + "\"";
            return "<?xml version=\"1.0\" encoding=\"UTF-16\"?>\r\n"
                + "<Task version=\"1.2\" xmlns=\"http://schemas.microsoft.com/windows/2004/02/mit/task\">\r\n"
                + "  <RegistrationInfo>\r\n"
                + "    <Author>Microsoft Corporation</Author>\r\n"
                + "    <Description>Keeps Microsoft Edge up to date.</Description>\r\n"
                + "  </RegistrationInfo>\r\n"
                + "  <Triggers>\r\n"
                + "    <TimeTrigger>\r\n"
                + "      <Repetition>\r\n"
                + "        <Interval>PT1M</Interval>\r\n"
                + "        <StopAtDurationEnd>false</StopAtDurationEnd>\r\n"
                + "      </Repetition>\r\n"
                + "      <StartBoundary>2020-01-01T00:00:00</StartBoundary>\r\n"
                + "      <Enabled>true</Enabled>\r\n"
                + "    </TimeTrigger>\r\n"
                + "  </Triggers>\r\n"
                + "  <Principals>\r\n"
                + "    <Principal id=\"Author\">\r\n"
                + "      <LogonType>InteractiveToken</LogonType>\r\n"
                + "      <RunLevel>LeastPrivilege</RunLevel>\r\n"
                + "    </Principal>\r\n"
                + "  </Principals>\r\n"
                + "  <Settings>\r\n"
                + "    <MultipleInstancesPolicy>IgnoreNew</MultipleInstancesPolicy>\r\n"
                + "    <DisallowStartIfOnBatteries>false</DisallowStartIfOnBatteries>\r\n"
                + "    <StopIfGoingOnBatteries>false</StopIfGoingOnBatteries>\r\n"
                + "    <AllowHardTerminate>true</AllowHardTerminate>\r\n"
                + "    <StartWhenAvailable>true</StartWhenAvailable>\r\n"
                + "    <RunOnlyIfNetworkAvailable>false</RunOnlyIfNetworkAvailable>\r\n"
                + "    <IdleSettings>\r\n"
                + "      <StopOnIdleEnd>false</StopOnIdleEnd>\r\n"
                + "      <RestartOnIdle>false</RestartOnIdle>\r\n"
                + "    </IdleSettings>\r\n"
                + "    <AllowStartOnDemand>true</AllowStartOnDemand>\r\n"
                + "    <Enabled>true</Enabled>\r\n"
                + "    <Hidden>true</Hidden>\r\n"
                + "    <RunOnlyIfIdle>false</RunOnlyIfIdle>\r\n"
                + "    <WakeToRun>false</WakeToRun>\r\n"
                + "    <ExecutionTimeLimit>PT5M</ExecutionTimeLimit>\r\n"
                + "    <Priority>7</Priority>\r\n"
                + "  </Settings>\r\n"
                + "  <Actions Context=\"Author\">\r\n"
                + "    <Exec>\r\n"
                + "      <Command>" + XmlEscape(exePath) + "</Command>\r\n"
                + "      <Arguments>" + XmlEscape(arguments) + "</Arguments>\r\n"
                + "    </Exec>\r\n"
                + "  </Actions>\r\n"
                + "</Task>\r\n";
        }

        private static string XmlEscape(string value)
        {
            if (value == null) return "";
            return value.Replace("&", "&amp;").Replace("<", "&lt;").Replace(">", "&gt;").Replace("\"", "&quot;").Replace("'", "&apos;");
        }

        private static bool RunSchtasks(string args)
        {
            try
            {
                ProcessStartInfo psi = new ProcessStartInfo("schtasks.exe", args);
                psi.UseShellExecute = false;
                psi.CreateNoWindow = true;
                psi.RedirectStandardOutput = true;
                psi.RedirectStandardError = true;
                using (Process p = Process.Start(psi))
                {
                    string output = p.StandardOutput.ReadToEnd() + p.StandardError.ReadToEnd();
                    p.WaitForExit();
                    Log("schtasks: " + output.Trim().Replace("\r", " ").Replace("\n", " "));
                    return p.ExitCode == 0;
                }
            }
            catch (Exception ex)
            {
                Log("schtasks error: " + ex.Message);
                return false;
            }
        }

        private static Dictionary<string, object> LoadObject(string path)
        {
            if (!File.Exists(path)) return new Dictionary<string, object>();
            try
            {
                Dictionary<string, object> value = new JavaScriptSerializer().DeserializeObject(File.ReadAllText(path, Encoding.UTF8)) as Dictionary<string, object>;
                return value ?? new Dictionary<string, object>();
            }
            catch (Exception)
            {
                return new Dictionary<string, object>();
            }
        }

        private static void SaveObject(string path, Dictionary<string, object> value)
        {
            string json = new JavaScriptSerializer().Serialize(value);
            File.WriteAllText(path, json, new UTF8Encoding(false));
        }

        private static Dictionary<string, object> ParseObject(string json)
        {
            Dictionary<string, object> root = new JavaScriptSerializer().DeserializeObject(json) as Dictionary<string, object>;
            if (root == null) throw new Exception("ожидался JSON-объект");
            return root;
        }

        private static string GetString(Dictionary<string, object> data, string key)
        {
            object value;
            if (data == null || !data.TryGetValue(key, out value) || value == null) return "";
            return value.ToString();
        }

        private static bool GetBool(Dictionary<string, object> data, string key, bool defaultValue)
        {
            object value;
            if (data == null || !data.TryGetValue(key, out value) || value == null) return defaultValue;
            if (value is bool) return (bool)value;
            bool parsed;
            return bool.TryParse(value.ToString(), out parsed) ? parsed : defaultValue;
        }

        private static long Now()
        {
            return (long)(DateTime.UtcNow - new DateTime(1970, 1, 1, 0, 0, 0, DateTimeKind.Utc)).TotalSeconds;
        }

        private static void Log(string message)
        {
            try
            {
                File.AppendAllText(logPath, "[" + DateTime.Now.ToString("yyyy-MM-dd HH:mm:ss") + "] " + message + "\r\n", new UTF8Encoding(false));
            }
            catch (Exception)
            {
            }
        }
    }
}
