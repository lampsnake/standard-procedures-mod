using System;
using System.Collections.Generic;
using System.Globalization;
using System.Web.Script.Serialization;

namespace SPMod
{
    public sealed class Item
    {
        public string Url;
        public string Sha256;
        public long Size;
    }

    public sealed class Manifest
    {
        public string Version;
        public string Notes;
        public string ManifestUrl;
        public Item Base;
        public Item Pck;
        public Item Overlay;
        public Item Full;
        public string[] OverlayFiles;

        public static Manifest Load(string url)
        {
            Uri manifestUri = ParseUrl(url);
            string json = Downloads.GetString(url);

            Dictionary<string, object> root;
            try
            {
                root = new JavaScriptSerializer().DeserializeObject(json) as Dictionary<string, object>;
            }
            catch (Exception ex)
            {
                throw new UpdateException("Битый манифест: " + ex.Message);
            }
            if (root == null)
                throw new UpdateException("Битый манифест: ожидался JSON-объект");

            Manifest manifest = new Manifest();
            manifest.ManifestUrl = url;
            manifest.Version = RequiredString(root, "version");
            manifest.Notes = OptionalString(root, "notes");

            manifest.Pck = ReadItem(GetObject(root, "pck"), manifestUri, "pck");
            if (manifest.Pck == null || string.IsNullOrEmpty(manifest.Pck.Sha256))
                throw new UpdateException("В манифесте нет pck.sha256");
            manifest.Base = ReadItem(GetObject(root, "base"), manifestUri, "base");
            if (manifest.Base != null && string.IsNullOrEmpty(manifest.Base.Sha256))
                throw new UpdateException("В манифесте нет base.sha256");
            manifest.Overlay = ReadItem(GetObject(root, "overlay"), manifestUri, "overlay");
            if (manifest.Overlay != null)
            {
                if (string.IsNullOrEmpty(manifest.Overlay.Url))
                    throw new UpdateException("В манифесте нет overlay.url");
                manifest.OverlayFiles = ReadFiles(GetObject(root, "overlay"));
            }
            manifest.Full = ReadItem(GetObject(root, "full"), manifestUri, "full");
            if (manifest.Full != null && string.IsNullOrEmpty(manifest.Full.Url))
                throw new UpdateException("В манифесте нет full.url");
            return manifest;
        }

        private static Uri ParseUrl(string url)
        {
            if (string.IsNullOrEmpty(url))
                throw new UpdateException("Пустой URL манифеста");
            Uri uri;
            if (!Uri.TryCreate(url, UriKind.Absolute, out uri) || !IsHttp(uri))
                throw new UpdateException("Некорректный URL манифеста: " + url);
            return uri;
        }

        private static bool IsHttp(Uri uri)
        {
            return uri.Scheme == Uri.UriSchemeHttp || uri.Scheme == Uri.UriSchemeHttps;
        }

        private static Item ReadItem(Dictionary<string, object> data, Uri manifestUri, string name)
        {
            if (data == null)
                return null;
            Item item = new Item();
            item.Url = ResolveUrl(OptionalString(data, "url"), manifestUri, name);
            item.Sha256 = OptionalString(data, "sha256");
            item.Size = OptionalLong(data, "size");
            return item;
        }

        private static string ResolveUrl(string url, Uri manifestUri, string name)
        {
            if (string.IsNullOrEmpty(url))
                return null;
            Uri absolute;
            if (Uri.TryCreate(url, UriKind.Absolute, out absolute))
            {
                if (!IsHttp(absolute))
                    throw new UpdateException("Некорректный url в " + name + ": " + url);
                return absolute.ToString();
            }
            Uri resolved;
            if (!Uri.TryCreate(manifestUri, url, out resolved) || !IsHttp(resolved))
                throw new UpdateException("Некорректный url в " + name + ": " + url);
            return resolved.ToString();
        }

        private static string[] ReadFiles(Dictionary<string, object> overlay)
        {
            object value;
            if (!overlay.TryGetValue("files", out value) || value == null)
                throw new UpdateException("В манифесте нет overlay.files");
            object[] items = value as object[];
            if (items == null)
                throw new UpdateException("В манифесте overlay.files должен быть массивом строк");
            string[] files = new string[items.Length];
            for (int i = 0; i < items.Length; i++)
            {
                string file = items[i] as string;
                if (string.IsNullOrEmpty(file))
                    throw new UpdateException("В манифесте overlay.files содержит пустое значение");
                files[i] = file;
            }
            return files;
        }

        private static Dictionary<string, object> GetObject(Dictionary<string, object> root, string key)
        {
            object value;
            if (!root.TryGetValue(key, out value) || value == null)
                return null;
            Dictionary<string, object> data = value as Dictionary<string, object>;
            if (data == null)
                throw new UpdateException("Битый манифест: " + key + " должен быть объектом");
            return data;
        }

        private static string RequiredString(Dictionary<string, object> data, string key)
        {
            string value = OptionalString(data, key);
            if (string.IsNullOrEmpty(value))
                throw new UpdateException("В манифесте нет " + key);
            return value;
        }

        private static string OptionalString(Dictionary<string, object> data, string key)
        {
            object value;
            if (!data.TryGetValue(key, out value) || value == null)
                return null;
            string text = value as string;
            if (text == null)
                throw new UpdateException("Битый манифест: " + key + " должен быть строкой");
            return text;
        }

        private static long OptionalLong(Dictionary<string, object> data, string key)
        {
            object value;
            if (!data.TryGetValue(key, out value) || value == null)
                return 0;
            try
            {
                return Convert.ToInt64(value, CultureInfo.InvariantCulture);
            }
            catch (Exception)
            {
                throw new UpdateException("Битый манифест: " + key + " должен быть числом");
            }
        }
    }
}
