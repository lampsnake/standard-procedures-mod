using System;

namespace SPMod
{
    internal static class Program
    {
        private static int Main(string[] args)
        {
            try
            {
                if (args.Length == 4 && args[0] == "--pack")
                {
                    Pck.Pack(args[1], args[2], args[3]);
                    return 0;
                }
                Console.Error.WriteLine("usage: SPModLauncher.exe --pack <base.pck> <overlay_dir> <out.pck>");
                return 2;
            }
            catch (Exception ex)
            {
                Console.Error.WriteLine("error: " + ex.Message);
                return 1;
            }
        }
    }
}
