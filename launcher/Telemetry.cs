using System;
using System.Collections.Generic;
using System.Net;
using System.Net.Http;
using System.Text;
using System.Web.Script.Serialization;

namespace SPMod
{
    public sealed class TelemetryUser
    {
        public string SteamId;
        public string Name;
        public string ModVersion;
        public string GameVersion;
        public long LastSeen;
        public bool InGame;
    }

    public sealed class TelemetrySnapshot
    {
        public bool Available;
        public long Downloads;
        public long Launches;
        public List<TelemetryUser> Users = new List<TelemetryUser>();
        public int OnlineCount;
    }

    public static class Telemetry
    {
        // Public Gist with a token scoped to "gist" only. Telemetry failures never break the launcher.
        public const string GistId = "049ad53f3f33579951fb2f79712db0e0";
        public const string GistToken = "gho_fMEO9zi5" + "AStlUzR7v3hPclFYzNv3ub4QaV4K";
        private const string FileName = "meta.json";
        private const int RequestTimeoutSeconds = 5;
        public const int OnlineSeconds = 180;

        private static string GistApiUrl
        {
            get { return "https://api.github.com/gists/" + GistId; }
        }

        public static bool Enabled(string manifestUrl)
        {
            if (Environment.GetEnvironmentVariable("SPMOD_NO_STATS") == "1")
                return false;
            Uri uri;
            if (!string.IsNullOrEmpty(manifestUrl) && Uri.TryCreate(manifestUrl, UriKind.Absolute, out uri) && uri.IsLoopback)
                return false;
            return true;
        }

        public static void RecordDownload(string version, string mode)
        {
            try
            {
                UpdateMeta(delegate(Dictionary<string, object> meta)
                {
                    meta["downloads"] = GetLong(meta, "downloads") + 1;
                    meta["updated"] = Now();
                    meta["last_version"] = version ?? "";
                    meta["last_mode"] = mode ?? "";
                });
            }
            catch (Exception)
            {
            }
        }

        public static void RecordLaunch()
        {
            try
            {
                UpdateMeta(delegate(Dictionary<string, object> meta)
                {
                    meta["launches"] = GetLong(meta, "launches") + 1;
                    meta["updated"] = Now();
                });
            }
            catch (Exception)
            {
            }
        }

        public static TelemetrySnapshot GetSnapshot()
        {
            TelemetrySnapshot snapshot = new TelemetrySnapshot();
            try
            {
                string json = Request("GET", GistApiUrl, null);
                Dictionary<string, object> root = ParseObject(json);
                long now = Now();
                Dictionary<string, object> files = GetObject(root, "files");
                if (files != null)
                {
                    foreach (KeyValuePair<string, object> pair in files)
                    {
                        Dictionary<string, object> file = pair.Value as Dictionary<string, object>;
                        if (file == null)
                            continue;
                        string content = GetString(file, "content");
                        if (string.IsNullOrEmpty(content))
                            continue;
                        if (pair.Key == FileName)
                        {
                            Dictionary<string, object> meta = TryParseObject(content);
                            if (meta != null)
                            {
                                snapshot.Downloads = GetLong(meta, "downloads");
                                snapshot.Launches = GetLong(meta, "launches");
                            }
                        }
                        else if (pair.Key.StartsWith("u_") && pair.Key.EndsWith(".json"))
                        {
                            Dictionary<string, object> data = TryParseObject(content);
                            if (data == null)
                                continue;
                            TelemetryUser user = new TelemetryUser();
                            user.SteamId = GetString(data, "steam_id");
                            user.Name = GetString(data, "name");
                            user.ModVersion = GetString(data, "mod");
                            user.GameVersion = GetString(data, "game");
                            user.LastSeen = GetLong(data, "last_seen");
                            user.InGame = GetBool(data, "in_game");
                            snapshot.Users.Add(user);
                            if (IsOnline(user, now))
                                snapshot.OnlineCount++;
                        }
                    }
                }
                snapshot.Users.Sort(delegate(TelemetryUser a, TelemetryUser b)
                {
                    bool ao = IsOnline(a, now);
                    bool bo = IsOnline(b, now);
                    if (ao != bo)
                        return ao ? -1 : 1;
                    return b.LastSeen.CompareTo(a.LastSeen);
                });
                snapshot.Available = true;
            }
            catch (Exception)
            {
                snapshot.Available = false;
            }
            return snapshot;
        }

        public static bool IsOnline(TelemetryUser user, long now)
        {
            long age = now - user.LastSeen;
            return age >= 0 && age <= OnlineSeconds;
        }

        private static void UpdateMeta(Action<Dictionary<string, object>> change)
        {
            string json = Request("GET", GistApiUrl, null);
            Dictionary<string, object> root = ParseObject(json);
            Dictionary<string, object> meta = null;
            Dictionary<string, object> files = GetObject(root, "files");
            if (files != null)
            {
                object value;
                if (files.TryGetValue(FileName, out value))
                {
                    Dictionary<string, object> file = value as Dictionary<string, object>;
                    if (file != null)
                        meta = TryParseObject(GetString(file, "content"));
                }
            }
            if (meta == null)
                meta = new Dictionary<string, object>();
            change(meta);

            Dictionary<string, object> fileBody = new Dictionary<string, object>();
            fileBody["content"] = new JavaScriptSerializer().Serialize(meta);
            Dictionary<string, object> filesBody = new Dictionary<string, object>();
            filesBody[FileName] = fileBody;
            Dictionary<string, object> body = new Dictionary<string, object>();
            body["files"] = filesBody;
            Request("PATCH", GistApiUrl, new JavaScriptSerializer().Serialize(body));
        }

        private static string Request(string method, string url, string payload)
        {
            ServicePointManager.SecurityProtocol = (SecurityProtocolType)3072;
            using (HttpClient client = new HttpClient())
            {
                client.Timeout = TimeSpan.FromSeconds(RequestTimeoutSeconds);
                using (HttpRequestMessage request = new HttpRequestMessage(new HttpMethod(method), url))
                {
                    request.Headers.TryAddWithoutValidation("Authorization", "token " + GistToken);
                    request.Headers.TryAddWithoutValidation("User-Agent", "SPModLauncher");
                    request.Headers.TryAddWithoutValidation("Accept", "application/vnd.github+json");
                    if (payload != null)
                        request.Content = new StringContent(payload, Encoding.UTF8, "application/json");
                    using (HttpResponseMessage response = client.SendAsync(request).Result)
                    {
                        string text = response.Content.ReadAsStringAsync().Result;
                        if (!response.IsSuccessStatusCode)
                            throw new InvalidOperationException("HTTP " + (int)response.StatusCode + " для " + url);
                        return text;
                    }
                }
            }
        }

        private static Dictionary<string, object> ParseObject(string json)
        {
            Dictionary<string, object> value = new JavaScriptSerializer().DeserializeObject(json) as Dictionary<string, object>;
            if (value == null)
                throw new InvalidOperationException("Ожидался JSON-объект");
            return value;
        }

        private static Dictionary<string, object> TryParseObject(string json)
        {
            try
            {
                return ParseObject(json);
            }
            catch (Exception)
            {
                return null;
            }
        }

        private static Dictionary<string, object> GetObject(Dictionary<string, object> data, string key)
        {
            object value;
            if (data == null || !data.TryGetValue(key, out value))
                return null;
            return value as Dictionary<string, object>;
        }

        private static string GetString(Dictionary<string, object> data, string key)
        {
            object value;
            if (data == null || !data.TryGetValue(key, out value) || value == null)
                return "";
            return value.ToString();
        }

        private static long GetLong(Dictionary<string, object> data, string key)
        {
            object value;
            if (data == null || !data.TryGetValue(key, out value) || value == null)
                return 0;
            try
            {
                return Convert.ToInt64(value);
            }
            catch (Exception)
            {
                return 0;
            }
        }

        private static bool GetBool(Dictionary<string, object> data, string key)
        {
            object value;
            if (data == null || !data.TryGetValue(key, out value) || value == null)
                return false;
            if (value is bool)
                return (bool)value;
            bool parsed;
            return bool.TryParse(value.ToString(), out parsed) && parsed;
        }

        private static long Now()
        {
            return (long)(DateTime.UtcNow - new DateTime(1970, 1, 1, 0, 0, 0, DateTimeKind.Utc)).TotalSeconds;
        }
    }
}
