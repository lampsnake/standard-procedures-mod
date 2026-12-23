using System;
using System.Collections.Generic;
using System.IO;
using System.Security.Cryptography;
using System.Text;

namespace SPMod
{
    public static class Pck
    {
        private const int HeaderSize = 40;
        private const int OutBase = 128;
        private const uint PackVersion = 4;

        private sealed class Entry
        {
            public byte[] NameBytes;
            public string Name;
            public ulong Offset;
            public ulong Length;
            public byte[] Md5;
            public uint Flags;
            public string OverlayFile;
            public ulong NewOffset;
            public ulong NewLength;
            public byte[] NewMd5;
        }

        public static void Pack(string basePck, string overlayDir, string outPck)
        {
            if (string.IsNullOrEmpty(basePck))
                throw new ArgumentNullException("basePck");
            if (string.IsNullOrEmpty(overlayDir))
                throw new ArgumentNullException("overlayDir");
            if (string.IsNullOrEmpty(outPck))
                throw new ArgumentNullException("outPck");
            if (!File.Exists(basePck))
                throw new FileNotFoundException("Base PCK not found", basePck);
            if (!Directory.Exists(overlayDir))
                throw new DirectoryNotFoundException("Overlay directory not found: " + overlayDir);

            string outFull = Path.GetFullPath(outPck);
            string outDir = Path.GetDirectoryName(outFull);
            if (!string.IsNullOrEmpty(outDir))
                Directory.CreateDirectory(outDir);
            string tempPck = outFull + ".tmp";

            try
            {
                using (FileStream input = new FileStream(basePck, FileMode.Open, FileAccess.Read, FileShare.Read))
                {
                    BinaryReader reader = new BinaryReader(input, Encoding.UTF8);
                    uint major, minor, patch, flags;
                    ulong baseOffset, indexOffset;
                    List<Entry> entries = ReadIndex(reader, input.Length, out major, out minor, out patch, out flags, out baseOffset, out indexOffset);

                    ApplyOverlay(entries, overlayDir);
                    ulong indexOffsetOut;
                    Layout(entries, out indexOffsetOut);

                    using (FileStream output = new FileStream(tempPck, FileMode.Create, FileAccess.Write))
                    using (BinaryWriter writer = new BinaryWriter(output, Encoding.UTF8))
                    {
                        WriteHeader(writer, major, minor, patch, flags, indexOffsetOut);
                        byte[] buffer = new byte[81920];
                        foreach (Entry entry in entries)
                        {
                            if (entry.OverlayFile != null)
                            {
                                using (FileStream overlay = new FileStream(entry.OverlayFile, FileMode.Open, FileAccess.Read, FileShare.Read))
                                    CopyExactly(overlay, writer, entry.NewLength, buffer);
                            }
                            else
                            {
                                input.Seek((long)(baseOffset + entry.Offset), SeekOrigin.Begin);
                                CopyExactly(input, writer, entry.NewLength, buffer);
                            }
                        }
                        WriteIndex(writer, entries);
                        writer.Flush();
                    }
                }

                if (File.Exists(outFull))
                    File.Delete(outFull);
                File.Move(tempPck, outFull);
            }
            catch
            {
                if (File.Exists(tempPck))
                    File.Delete(tempPck);
                throw;
            }
        }

        private static List<Entry> ReadIndex(BinaryReader reader, long fileLength, out uint major, out uint minor, out uint patch, out uint flags, out ulong baseOffset, out ulong indexOffset)
        {
            byte[] magic = ReadExactly(reader, 4);
            if (magic[0] != (byte)'G' || magic[1] != (byte)'D' || magic[2] != (byte)'P' || magic[3] != (byte)'C')
                throw new InvalidDataException("Not a Godot PCK file");
            uint packVersion = reader.ReadUInt32();
            if (packVersion != PackVersion)
                throw new InvalidDataException("Unsupported PCK version: " + packVersion);
            major = reader.ReadUInt32();
            minor = reader.ReadUInt32();
            patch = reader.ReadUInt32();
            flags = reader.ReadUInt32();
            baseOffset = reader.ReadUInt64();
            indexOffset = reader.ReadUInt64();

            if (baseOffset < HeaderSize || baseOffset > indexOffset || indexOffset > (ulong)fileLength)
                throw new InvalidDataException("Invalid PCK header offsets");
            if (indexOffset + 4 > (ulong)fileLength)
                throw new InvalidDataException("PCK index is outside the file");

            reader.BaseStream.Seek((long)indexOffset, SeekOrigin.Begin);
            uint count = reader.ReadUInt32();
            long remaining = fileLength - (long)indexOffset - 4;
            if ((long)count > remaining / 44)
                throw new InvalidDataException("Invalid PCK entry count: " + count);

            List<Entry> entries = new List<Entry>((int)count);
            for (uint i = 0; i < count; i++)
            {
                uint nameLength = reader.ReadUInt32();
                if (nameLength == 0 || nameLength > remaining)
                    throw new InvalidDataException("Invalid PCK entry name length: " + nameLength);
                Entry entry = new Entry();
                entry.NameBytes = ReadExactly(reader, (int)nameLength);
                entry.Name = Encoding.UTF8.GetString(entry.NameBytes).TrimEnd('\0');
                entry.Offset = reader.ReadUInt64();
                entry.Length = reader.ReadUInt64();
                entry.Md5 = ReadExactly(reader, 16);
                entry.Flags = reader.ReadUInt32();
                if (entry.Offset > indexOffset - baseOffset || entry.Length > indexOffset - baseOffset - entry.Offset)
                    throw new InvalidDataException("PCK entry is outside the data area: " + entry.Name);
                entries.Add(entry);
            }
            return entries;
        }

        private static void ApplyOverlay(List<Entry> entries, string overlayDir)
        {
            Dictionary<string, Entry> byName = new Dictionary<string, Entry>(StringComparer.Ordinal);
            foreach (Entry entry in entries)
                byName[entry.Name] = entry;

            string root = Path.GetFullPath(overlayDir).TrimEnd(Path.DirectorySeparatorChar, Path.AltDirectorySeparatorChar);
            string[] files = Directory.GetFiles(root, "*", SearchOption.AllDirectories);
            Array.Sort(files, StringComparer.Ordinal);
            foreach (string file in files)
            {
                string relative = file.Substring(root.Length + 1).Replace('\\', '/');
                Entry entry;
                if (!byName.TryGetValue(relative, out entry))
                    throw new InvalidDataException("Overlay file is not in the base PCK: " + relative);
                if (entry.OverlayFile != null)
                    throw new InvalidDataException("Duplicate overlay file: " + relative);
                entry.OverlayFile = file;
            }
        }

        private static void Layout(List<Entry> entries, out ulong indexOffset)
        {
            ulong position = 0;
            foreach (Entry entry in entries)
            {
                entry.NewOffset = position;
                if (entry.OverlayFile == null)
                {
                    entry.NewLength = entry.Length;
                    entry.NewMd5 = entry.Md5;
                }
                else
                {
                    entry.NewLength = (ulong)new FileInfo(entry.OverlayFile).Length;
                    using (FileStream stream = new FileStream(entry.OverlayFile, FileMode.Open, FileAccess.Read, FileShare.Read))
                    using (MD5 md5 = MD5.Create())
                        entry.NewMd5 = md5.ComputeHash(stream);
                }
                if (position > ulong.MaxValue - entry.NewLength)
                    throw new InvalidDataException("PCK is too large");
                position += entry.NewLength;
            }
            if (position > (ulong)long.MaxValue - OutBase)
                throw new InvalidDataException("PCK is too large");
            indexOffset = OutBase + position;
        }

        private static void WriteHeader(BinaryWriter writer, uint major, uint minor, uint patch, uint flags, ulong indexOffset)
        {
            writer.Write((byte)'G');
            writer.Write((byte)'D');
            writer.Write((byte)'P');
            writer.Write((byte)'C');
            writer.Write(PackVersion);
            writer.Write(major);
            writer.Write(minor);
            writer.Write(patch);
            writer.Write(flags);
            writer.Write((ulong)OutBase);
            writer.Write(indexOffset);
            for (int i = HeaderSize; i < OutBase; i++)
                writer.Write((byte)0);
        }

        private static void WriteIndex(BinaryWriter writer, List<Entry> entries)
        {
            writer.Write((uint)entries.Count);
            foreach (Entry entry in entries)
            {
                writer.Write((uint)entry.NameBytes.Length);
                writer.Write(entry.NameBytes);
                writer.Write(entry.NewOffset);
                writer.Write(entry.NewLength);
                writer.Write(entry.NewMd5);
                writer.Write(entry.Flags);
            }
        }

        private static void CopyExactly(Stream input, BinaryWriter writer, ulong count, byte[] buffer)
        {
            while (count > 0)
            {
                int want = count > (ulong)buffer.Length ? buffer.Length : (int)count;
                int read = input.Read(buffer, 0, want);
                if (read <= 0)
                    throw new InvalidDataException("Unexpected end of PCK data");
                writer.Write(buffer, 0, read);
                count -= (ulong)read;
            }
        }

        private static byte[] ReadExactly(BinaryReader reader, int count)
        {
            byte[] bytes = reader.ReadBytes(count);
            if (bytes.Length != count)
                throw new InvalidDataException("Unexpected end of PCK file");
            return bytes;
        }
    }
}
