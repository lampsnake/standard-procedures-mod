using System;
using System.Collections.Generic;
using System.IO;
using System.IO.Compression;
using System.Net;
using System.Net.Http;
using System.Net.Http.Headers;
using System.Security.Cryptography;
using System.Text;
using System.Web.Script.Serialization;

namespace SPMod
{
    public sealed class UpdateException : Exception
    {
        // True only when the manifest itself could not be fetched (offline, timeout, HTTP error).
        public readonly bool FetchFailed;

        public UpdateException(string message) : this(message, false)
        {
        }

        public UpdateException(string message, bool fetchFailed) : base(message)
        {
            FetchFailed = fetchFailed;
        }
    }

    public sealed class UpdateResult
    {
        public bool Updated;
        public string Version;
        public string Notes;
        public string Mode;
        public string Message;
    }

    internal static class Downloads
    {
        private const int ManifestTimeoutSeconds = 15;
        private const int FileTimeoutSeconds = 1800;

        public static string GetString(string url)
        {
            using (HttpClient client = CreateClient(ManifestTimeoutSeconds))
            {
                try
                {
                    using (HttpResponseMessage response = client.GetAsync(url).Result)
                    {
                        if (!response.IsSuccessStatusCode)
                            throw new UpdateException("Сервер вернул HTTP " + (int)response.StatusCode + " для " + url, true);
                        return response.Content.ReadAsStringAsync().Result;
                    }
                }
                catch (UpdateException)
                {
                    throw;
                }
                catch (Exception ex)
                {
                    throw new UpdateException("Не удалось скачать манифест: " + Updater.Describe(ex), true);
                }
            }
        }

        public static void DownloadFile(string url, string path, string sha256, long size, Action<int, string> progress)
        {
            using (HttpClient client = CreateClient(FileTimeoutSeconds))
            {
                try
                {
                    using (HttpResponseMessage response = client.GetAsync(url, HttpCompletionOption.ResponseHeadersRead).Result)
                    {
                        if (!response.IsSuccessStatusCode)
                            throw new UpdateException("Сервер вернул HTTP " + (int)response.StatusCode + ": " + url);
                        long total = response.Content.Headers.ContentLength.HasValue ? response.Content.Headers.ContentLength.Value : -1;
                        using (Stream input = response.Content.ReadAsStreamAsync().Result)
                        using (FileStream output = new FileStream(path, FileMode.Create, FileAccess.Write))
                        {
                            byte[] buffer = new byte[81920];
                            long done = 0;
                            while (true)
                            {
                                int read = input.Read(buffer, 0, buffer.Length);
                                if (read <= 0)
                                    break;
                                output.Write(buffer, 0, read);
                                done += read;
                                if (progress != null && total > 0)
                                    progress((int)(done * 100 / total), "Скачивание: " + Path.GetFileName(path));
                            }
                        }
                    }
                }
                catch (UpdateException)
                {
                    throw;
                }
                catch (Exception ex)
                {
                    throw new UpdateException("Ошибка скачивания " + url + ": " + Updater.Describe(ex));
                }
            }

            long actualSize = new FileInfo(path).Length;
            if (size > 0 && actualSize != size)
                throw new UpdateException("Неверный размер " + url + ": " + actualSize + " вместо " + size);
            if (!Updater.HashEquals(Updater.Sha256(path), sha256))
                throw new UpdateException("SHA-256 не совпал: " + url);
        }

        private static HttpClient CreateClient(int seconds)
        {
            // TLS 1.2 (3072) by number: old reference assemblies have no SecurityProtocolType.Tls12.
            ServicePointManager.SecurityProtocol = (SecurityProtocolType)3072;
            HttpClient client = new HttpClient();
            client.Timeout = TimeSpan.FromSeconds(seconds);
            client.DefaultRequestHeaders.CacheControl = new CacheControlHeaderValue { NoCache = true };
            return client;
        }
    }

    public static class Updater
    {
        public const string PckName = "Standard_Procedures.pck";
        public const string StateName = "spmod_state.json";
        public const string BackupSuffix = ".modbak";
        public const string OrigSuffix = ".orig";

        // Read-only update check for the GUI: fetches the manifest and reports whether
        // the installed mod is current, without downloading or replacing anything.
        public static UpdateResult Check(string gameDir, string manifestUrl)
        {
            if (string.IsNullOrEmpty(gameDir))
                throw new ArgumentNullException("gameDir");
            gameDir = Path.GetFullPath(gameDir);
            string pck = Path.Combine(gameDir, PckName);
            Manifest manifest = Manifest.Load(manifestUrl);
            string currentSha = File.Exists(pck) ? Sha256(pck) : null;
            string[] state = ReadState(Path.Combine(gameDir, StateName));
            bool sameVersion = state != null && state[0] == manifest.Version;
            bool newer = state != null && IsNewer(state[0], manifest.Version);
            bool upToDate = File.Exists(pck) && (newer || (sameVersion && HashEquals(state[1], currentSha)) || HashEquals(currentSha, manifest.Pck.Sha256));
            UpdateResult result = new UpdateResult();
            result.Version = newer ? state[0] : manifest.Version;
            result.Notes = manifest.Notes ?? "";
            result.Updated = false;
            result.Mode = upToDate ? "none" : "available";
            if (upToDate)
                result.Message = newer
                    ? "Установлена версия " + state[0] + " (новее опубликованной " + manifest.Version + ")"
                    : "Установлена последняя версия " + manifest.Version;
            else if (state != null)
                result.Message = "Установлено: " + state[0] + ". Доступно: " + manifest.Version;
            else
                result.Message = "Доступно обновление: " + manifest.Version;
            return result;
        }

        public static UpdateResult Run(string gameDir, string manifestUrl, Action<int, string> progress, Func<bool> gameRunning, bool allowLaunchExisting)
        {
            if (string.IsNullOrEmpty(gameDir))
                throw new ArgumentNullException("gameDir");
            gameDir = Path.GetFullPath(gameDir);
            string pck = Path.Combine(gameDir, PckName);

            Report(progress, 0, "Проверка обновлений...");
            Manifest manifest;
            try
            {
                manifest = Manifest.Load(manifestUrl);
            }
            catch (UpdateException ex)
            {
                if (ex.FetchFailed && allowLaunchExisting && File.Exists(pck))
                {
                    UpdateResult existing = new UpdateResult();
                    existing.Mode = "none";
                    existing.Notes = "";
                    existing.Message = "Манифест недоступен, запуск установленной игры: " + ex.Message;
                    return existing;
                }
                throw;
            }

            string expectedSha = manifest.Pck.Sha256;
            Report(progress, 5, "Версия " + manifest.Version);
            string currentSha = File.Exists(pck) ? Sha256(pck) : null;
            string[] state = ReadState(Path.Combine(gameDir, StateName));
            bool sameVersion = state != null && state[0] == manifest.Version;
            bool newer = state != null && IsNewer(state[0], manifest.Version);
            if (File.Exists(pck) && (newer || (sameVersion && HashEquals(state[1], currentSha)) || HashEquals(currentSha, expectedSha)))
            {
                string installedVersion = newer ? state[0] : manifest.Version;
                WriteState(Path.Combine(gameDir, StateName), installedVersion, currentSha);
                UpdateResult current = new UpdateResult();
                current.Mode = "none";
                current.Version = installedVersion;
                current.Notes = manifest.Notes ?? "";
                current.Message = newer
                    ? "Установлена более новая версия " + state[0] + ", откат на " + manifest.Version + " не нужен"
                    : "Уже установлена версия " + manifest.Version;
                return current;
            }

            if (gameRunning != null && gameRunning())
                throw new UpdateException("Закройте игру Standard Procedures (Standard_Procedures.exe) и повторите обновление.");
            ValidateGameDir(gameDir);

            // Rebase the overlay onto whatever game PCK is installed now: the mod does not
            // depend on a specific game version, so a game update never downgrades it.
            string orig = pck + OrigSuffix;
            string basePck = File.Exists(pck) ? pck : (File.Exists(orig) ? orig : null);
            // If our mod is currently installed (state matches the installed PCK), build from
            // the clean .orig so files dropped from the overlay in a new mod version disappear.
            if (state != null && currentSha != null && HashEquals(state[1], currentSha) && File.Exists(orig))
                basePck = orig;
            string newPck = pck + ".new";
            string tempDir = Path.Combine(Path.GetTempPath(), "spmod_update_" + Guid.NewGuid().ToString("N"));
            try
            {
                Directory.CreateDirectory(tempDir);
                string mode = null;
                string deltaError = null;
                if (basePck != null && manifest.Overlay != null)
                {
                    try
                    {
                        ApplyDelta(basePck, manifest, tempDir, newPck, progress);
                        mode = "delta";
                    }
                    catch (Exception ex)
                    {
                        deltaError = ex.Message;
                        DeleteFile(newPck);
                    }
                }

                if (mode == null)
                {
                    if (manifest.Full == null || string.IsNullOrEmpty(manifest.Full.Url))
                        throw new UpdateException("Не удалось обновить мод" + (deltaError != null ? ": " + deltaError : ": в манифесте нет full.url"));
                    if (!HashEquals(manifest.Full.Sha256, expectedSha))
                        throw new UpdateException("В манифесте full.sha256 не совпадает с pck.sha256");
                    DeleteFile(newPck);
                    Downloads.DownloadFile(manifest.Full.Url, newPck, manifest.Full.Sha256, manifest.Full.Size, Map(progress, 10, 90));
                    mode = "full";
                }

                Report(progress, 94, "Очистка старых модов...");
                try
                {
                    CleanOldMods(gameDir, false, false);
                }
                catch (Exception ex)
                {
                    throw new UpdateException("Не удалось удалить старые моды: " + Describe(ex));
                }
                // Keep a pristine copy of the current game PCK for rollback/uninstall.
                // After a game update (installed PCK changed since our last state) it replaces the stale backup.
                if (mode == "delta" && File.Exists(pck) && (!File.Exists(orig) || (state != null && !HashEquals(state[1], currentSha))))
                {
                    try
                    {
                        File.Copy(pck, orig, true);
                    }
                    catch (Exception)
                    {
                    }
                }
                Report(progress, 96, "Установка...");
                if (File.Exists(pck))
                    File.Replace(newPck, pck, null);
                else
                    File.Move(newPck, pck);
                WriteState(Path.Combine(gameDir, StateName), manifest.Version, Sha256(pck));
                if (Telemetry.Enabled(manifestUrl))
                    Telemetry.RecordDownload(manifest.Version, mode);

                UpdateResult result = new UpdateResult();
                result.Updated = true;
                result.Version = manifest.Version;
                result.Notes = manifest.Notes ?? "";
                result.Mode = mode;
                result.Message = "Установлена версия " + manifest.Version + " (" + mode + ")";
                Report(progress, 100, result.Message);
                return result;
            }
            finally
            {
                DeleteFile(newPck);
                try
                {
                    if (Directory.Exists(tempDir))
                        Directory.Delete(tempDir, true);
                }
                catch (Exception)
                {
                }
            }
        }

        // Removes old mods and stale mod artifacts so a fresh version installs cleanly.
        // The original .pck.orig is kept: delta updates are built from it.
        // The active Standard_Procedures.pck is removed only on explicit --clean and only
        // when .pck.orig can replace it; the updater keeps it until the new PCK is verified.
        public static void CleanOldMods(string gameDir, bool removeInstalledPck, bool removeTempNew)
        {
            if (string.IsNullOrEmpty(gameDir))
                throw new ArgumentNullException("gameDir");
            gameDir = Path.GetFullPath(gameDir);
            ValidateGameDir(gameDir);
            string pck = Path.Combine(gameDir, PckName);
            string mods = Path.Combine(gameDir, "mods");
            if (Directory.Exists(mods))
                Directory.Delete(mods, true);
            string overrideCfg = Path.Combine(gameDir, "override.cfg");
            if (File.Exists(overrideCfg))
                File.Delete(overrideCfg);
            if (File.Exists(pck + BackupSuffix))
                File.Delete(pck + BackupSuffix);
            string state = Path.Combine(gameDir, StateName);
            if (File.Exists(state))
                File.Delete(state);
            if (removeTempNew && File.Exists(pck + ".new"))
                File.Delete(pck + ".new");
            if (removeInstalledPck && File.Exists(pck + OrigSuffix) && File.Exists(pck))
                File.Delete(pck);
        }

        private static void ValidateGameDir(string gameDir)
        {
            string pck = Path.Combine(gameDir, PckName);
            string exe = Path.Combine(gameDir, "Standard_Procedures.exe");
            if (!File.Exists(pck) && !File.Exists(pck + OrigSuffix) && !File.Exists(exe))
                throw new UpdateException("Это не папка игры Standard Procedures (нет Standard_Procedures.exe / .pck / .pck.orig): " + gameDir);
        }

        internal static string Sha256(string path)
        {
            using (FileStream stream = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.Read))
            using (SHA256 sha = SHA256.Create())
                return ToHex(sha.ComputeHash(stream));
        }

        internal static bool HashEquals(string left, string right)
        {
            return !string.IsNullOrEmpty(left) && !string.IsNullOrEmpty(right) && string.Equals(left, right, StringComparison.OrdinalIgnoreCase);
        }

        // True when the installed X.Y.Z is strictly newer than the published one.
        // Prevents the launcher from offering a downgrade after a local/canary build.
        internal static bool IsNewer(string installed, string available)
        {
            int[] a = ParseVersion(installed);
            int[] b = ParseVersion(available);
            if (a == null || b == null)
                return false;
            for (int i = 0; i < 3; i++)
            {
                if (a[i] != b[i])
                    return a[i] > b[i];
            }
            return false;
        }

        private static int[] ParseVersion(string text)
        {
            if (string.IsNullOrEmpty(text))
                return null;
            string[] parts = text.Split('.');
            if (parts.Length != 3)
                return null;
            int[] result = new int[3];
            for (int i = 0; i < 3; i++)
            {
                int value;
                if (!int.TryParse(parts[i], out value) || value < 0)
                    return null;
                result[i] = value;
            }
            return result;
        }

        internal static string Describe(Exception ex)
        {
            while (ex is AggregateException && ex.InnerException != null)
                ex = ex.InnerException;
            return ex.Message;
        }

        private static string[] ReadState(string path)
        {
            if (!File.Exists(path))
                return null;
            try
            {
                Dictionary<string, object> data = new JavaScriptSerializer().Deserialize<Dictionary<string, object>>(File.ReadAllText(path, Encoding.UTF8));
                object version;
                object sha;
                if (data != null && data.TryGetValue("version", out version) && data.TryGetValue("pck_sha256", out sha) && version != null && sha != null)
                    return new string[] { version.ToString(), sha.ToString() };
            }
            catch (Exception)
            {
            }
            return null;
        }

        private static void ApplyDelta(string basePck, Manifest manifest, string tempDir, string outPck, Action<int, string> progress)
        {
            Report(progress, 10, "Скачивание обновления...");
            string zip = Path.Combine(tempDir, "overlay.zip");
            Downloads.DownloadFile(manifest.Overlay.Url, zip, manifest.Overlay.Sha256, manifest.Overlay.Size, Map(progress, 10, 55));
            Report(progress, 60, "Распаковка обновления...");
            string overlayDir = Path.Combine(tempDir, "overlay");
            ExtractOverlay(zip, overlayDir, manifest.OverlayFiles);
            Report(progress, 70, "Сборка PCK...");
            Pck.Pack(basePck, overlayDir, outPck);
            // The output hash depends on the user's game PCK version, so it cannot be
            // compared with manifest.pck.sha256; a non-empty output is enough here.
            if (!File.Exists(outPck) || new FileInfo(outPck).Length == 0)
                throw new UpdateException("Собранный PCK пуст");
        }

        private static void ExtractOverlay(string zipPath, string destDir, string[] allowed)
        {
            HashSet<string> allow = new HashSet<string>(StringComparer.Ordinal);
            foreach (string file in allowed)
                allow.Add(SafeEntryName(file));

            Directory.CreateDirectory(destDir);
            HashSet<string> seen = new HashSet<string>(StringComparer.Ordinal);
            using (ZipArchive archive = ZipFile.OpenRead(zipPath))
            {
                foreach (ZipArchiveEntry entry in archive.Entries)
                {
                    string name = SafeEntryName(entry.FullName);
                    if (name.Length == 0)
                        continue;
                    if (!allow.Contains(name))
                        throw new UpdateException("Лишний файл в overlay: " + entry.FullName);
                    if (!seen.Add(name))
                        throw new UpdateException("Дубликат в overlay: " + name);
                    string target = Path.Combine(destDir, name.Replace('/', Path.DirectorySeparatorChar));
                    Directory.CreateDirectory(Path.GetDirectoryName(target));
                    entry.ExtractToFile(target, false);
                }
            }
            foreach (string file in allow)
            {
                if (!seen.Contains(file))
                    throw new UpdateException("В overlay нет файла: " + file);
            }
        }

        private static string SafeEntryName(string raw)
        {
            string name = (raw ?? "").Replace('\\', '/');
            bool directory = name.EndsWith("/");
            name = name.TrimEnd('/');
            if (name.Length == 0)
            {
                if (directory)
                    return "";
                throw new UpdateException("Пустое имя файла в overlay");
            }
            if (name.StartsWith("/") || name.IndexOf(':') >= 0)
                throw new UpdateException("Небезопасный путь в overlay: " + raw);
            foreach (string part in name.Split('/'))
            {
                if (part.Length == 0 || part == "." || part == "..")
                    throw new UpdateException("Небезопасный путь в overlay: " + raw);
            }
            return name;
        }

        private static void WriteState(string path, string version, string sha256)
        {
            Dictionary<string, object> state = new Dictionary<string, object>();
            state["version"] = version;
            state["pck_sha256"] = sha256.ToLowerInvariant();
            string json = new JavaScriptSerializer().Serialize(state);
            File.WriteAllText(path, json, new UTF8Encoding(false));
        }

        private static Action<int, string> Map(Action<int, string> progress, int from, int to)
        {
            if (progress == null)
                return null;
            return delegate(int percent, string message)
            {
                progress(from + (to - from) * percent / 100, message);
            };
        }

        private static void Report(Action<int, string> progress, int percent, string message)
        {
            if (progress != null)
                progress(percent, message);
        }

        private static void DeleteFile(string path)
        {
            try
            {
                if (File.Exists(path))
                    File.Delete(path);
            }
            catch (Exception)
            {
            }
        }

        private static string ToHex(byte[] bytes)
        {
            StringBuilder builder = new StringBuilder(bytes.Length * 2);
            foreach (byte b in bytes)
                builder.Append(b.ToString("x2"));
            return builder.ToString();
        }
    }
}
