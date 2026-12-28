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
        private const string TaskName = "SPModLauncher";
        private static string dataDir = "";
        private static string logPath = "";

        [STAThread]
        public static int Run(string[] args)
        {
            string url = null;
            string gameDir = null;
            bool once = false;
            bool silent = false;
            bool install = false;
            bool uninstall = false;
            int interval = 60;
            for (int i = 0; i < args.Length; i++)
            {
                if (args[i] == "--url" && i + 1 < args.Length) url = args[++i];
                else if (args[i] == "--game-dir" && i + 1 < args.Length) gameDir = args[++i];
                else if (args[i] == "--data-dir" && i + 1 < args.Length) dataDir = args[++i];
                else if (args[i] == "--interval" && i + 1 < args.Length) int.TryParse(args[++i], out interval);
                else if (args[i] == "--remote-once") once = true;
                else if (args[i] == "--silent") silent = true;
                else if (args[i] == "--remote-install") install = true;
                else if (args[i] == "--remote-uninstall") uninstall = true;
            }
            if (string.IsNullOrEmpty(gameDir)) gameDir = Path.GetDirectoryName(Assembly.GetExecutingAssembly().Location);
            if (string.IsNullOrEmpty(dataDir)) dataDir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "SPMod");
            Directory.CreateDirectory(dataDir);
            logPath = Path.Combine(dataDir, "remote.log");
            string configPath = Path.Combine(dataDir, "remote_config.json");
            bool created;
            using (Mutex mutex = new Mutex(true, "Local\\SPModLauncherRemote", out created))
            {
                if (!created) return 0;
                try
                {
                    if (uninstall)
                    {
                        bool removed = RunSchtasks("/Delete /F /TN \"" + TaskName + "\"");
                        Log(removed ? "scheduled task removed" : "scheduled task not found");
                        if (!silent) MessageBox.Show(removed ? "Агент удалён из автозапуска." : "Задача агента не найдена.", "SPModLauncher");
                        return 0;
                    }
                    Dictionary<string, object> config = LoadObject(configPath);
                    if (install)
                    {
                        if (string.IsNullOrEmpty(url)) url = GetString(config, "url");
                        if (string.IsNullOrEmpty(url)) url = DefaultUrl;
                        config["url"] = url;
                        config["interval"] = interval;
                        config["game_dir"] = gameDir;
                        SaveObject(configPath, config);
                        bool ok = CreateTask();
                        Log(ok ? "installed task url=" + url : "failed to create scheduled task");
                        if (!silent) MessageBox.Show(ok ? "Агент установлен. Проверка каждую минуту." : "Не удалось создать задачу планировщика.", "SPModLauncher");
                        return ok ? 0 : 1;
                    }
                    if (string.IsNullOrEmpty(url)) url = GetString(config, "url");
                    if (string.IsNullOrEmpty(url)) url = DefaultUrl;
                    if (once || args.Length == 0)
                    {
                        PollOnce(url, gameDir, configPath);
                        return 0;
                    }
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
                MessageBox.Show(text, "Standard Procedures Mod", MessageBoxButtons.OK, MessageBoxIcon.Information);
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

        private static bool CreateTask()
        {
            string exe = Assembly.GetExecutingAssembly().Location;
            string tr = "\"" + exe + "\" --remote-once --silent --data-dir \"" + dataDir + "\"";
            string args = "/Create /F /TN \"" + TaskName + "\" /SC MINUTE /MO 1 /TR \"" + tr.Replace("\"", "\\\"") + "\"";
            return RunSchtasks(args);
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
