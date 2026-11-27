// probe.exe —— Slotbound Lua 桥探针
// 用法：probe.exe <注入DLL路径> <Lua脚本路径>
//   或：probe.exe <注入DLL路径> --code "return 1+1"
// 向游戏内注入 slotbound_lua.dll（若未注入），执行 Lua 代码并打印结果。
using System;
using System.Diagnostics;
using System.IO;
using System.IO.Pipes;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;

internal static class Probe
{
    private static int Main(string[] args)
    {
        if (args.Length < 2) { Console.Error.WriteLine("用法: probe.exe <dll路径> <lua文件|--code <代码>>"); return 2; }
        string dll = Path.GetFullPath(args[0]);
        string code = args[1] == "--code" ? args[2] : File.ReadAllText(args[1], Encoding.UTF8);
        try
        {
            using (Process game = FindGame())
            {
                Injector.Ensure(game, dll);
                string reply = Bridge.Exchange(code, 15000);
                Console.Out.Write(reply);
                return reply.StartsWith("1") ? 1 : 0;
            }
        }
        catch (Exception e) { Console.Error.WriteLine("错误: " + e.Message); return 1; }
    }

    private static Process FindGame()
    {
        Process[] games = Process.GetProcessesByName("Slotbound");
        if (games.Length != 1)
        {
            foreach (var p in games) p.Dispose();
            throw new InvalidOperationException(games.Length == 0 ? "Slotbound 未运行" : "检测到多个 Slotbound 实例");
        }
        return games[0];
    }
}

internal static class Bridge
{
    public static string Exchange(string code, int timeoutMs)
    {
        using (var pipe = new NamedPipeClientStream(".", "slotbound_lua", PipeDirection.InOut, PipeOptions.Asynchronous))
        {
            pipe.Connect(timeoutMs);
            byte[] body = Encoding.UTF8.GetBytes(code);
            byte[] len = BitConverter.GetBytes(body.Length);
            pipe.Write(len, 0, 4);
            pipe.Write(body, 0, body.Length);
            var header = Read(pipe, 4);
            int size = BitConverter.ToInt32(header, 0);
            if (size < 1 || size > 16 * 1024 * 1024) throw new IOException("无效响应长度 " + size);
            var data = Read(pipe, size);
            return Encoding.UTF8.GetString(data, 1, data.Length - 1);
        }
    }
    private static byte[] Read(Stream s, int count)
    {
        var buf = new byte[count]; int off = 0;
        while (off < count) { int r = s.Read(buf, off, count - off); if (r == 0) throw new IOException("连接断开"); off += r; }
        return buf;
    }
}

internal static class Injector
{
    public static void Ensure(Process game, string dllPath)
    {
        IntPtr process = Native.OpenProcess(0x43A, false, game.Id);
        if (process == IntPtr.Zero) throw new InvalidOperationException("无法打开游戏进程(权限不足?)");
        try
        {
            bool loaded = false;
            foreach (ProcessModule m in game.Modules)
            {
                string n = m.ModuleName.ToLowerInvariant();
                if (n.StartsWith("slotbound_lua") && n.EndsWith(".dll")) loaded = true;
            }
            if (loaded) return;
            Load(game, process, dllPath);
        }
        finally { Native.CloseHandle(process); }
    }

    private static void Load(Process game, IntPtr process, string dll)
    {
        IntPtr local = Native.GetProcAddress(Native.GetModuleHandle("kernel32.dll"), "LoadLibraryW");
        IntPtr owner;
        if (!Native.GetModuleHandleEx(6, local, out owner)) throw new InvalidOperationException("无法定位 kernel32");
        var name = new StringBuilder(32768);
        Native.GetModuleFileName(owner, name, name.Capacity);
        string ownerName = Path.GetFileName(name.ToString());
        long offset = local.ToInt64() - owner.ToInt64();
        IntPtr remoteLoad = IntPtr.Zero;
        foreach (ProcessModule m in game.Modules)
            if (string.Equals(m.ModuleName, ownerName, StringComparison.OrdinalIgnoreCase))
                remoteLoad = new IntPtr(m.BaseAddress.ToInt64() + offset);
        if (remoteLoad == IntPtr.Zero) throw new InvalidOperationException("游戏内未找到 kernel32");
        byte[] path = Encoding.Unicode.GetBytes(dll + "\0");
        IntPtr remote = Native.VirtualAllocEx(process, IntPtr.Zero, (UIntPtr)path.Length, 0x3000, 4);
        if (remote == IntPtr.Zero) throw new InvalidOperationException("VirtualAllocEx 失败");
        IntPtr thread = IntPtr.Zero;
        try
        {
            UIntPtr written;
            if (!Native.WriteProcessMemory(process, remote, path, (UIntPtr)path.Length, out written)) throw new InvalidOperationException("WriteProcessMemory 失败");
            thread = Native.CreateRemoteThread(process, IntPtr.Zero, UIntPtr.Zero, remoteLoad, remote, 0, IntPtr.Zero);
            if (thread == IntPtr.Zero) throw new InvalidOperationException("CreateRemoteThread 失败");
            if (Native.WaitForSingleObject(thread, 10000) != 0) throw new TimeoutException("DLL 加载超时");
            uint result;
            Native.GetExitCodeThread(thread, out result);
            if (result == 0) throw new IOException("DLL 安装失败（游戏版本不匹配或窗口未就绪）");
        }
        finally
        {
            if (thread != IntPtr.Zero) Native.CloseHandle(thread);
            Native.VirtualFreeEx(process, remote, UIntPtr.Zero, 0x8000);
        }
    }
}

internal static class Native
{
    [DllImport("kernel32.dll", SetLastError = true)] internal static extern IntPtr OpenProcess(uint access, bool inherit, int pid);
    [DllImport("kernel32.dll", SetLastError = true)] internal static extern IntPtr VirtualAllocEx(IntPtr process, IntPtr address, UIntPtr size, uint type, uint protect);
    [DllImport("kernel32.dll", SetLastError = true)] internal static extern bool VirtualFreeEx(IntPtr process, IntPtr address, UIntPtr size, uint type);
    [DllImport("kernel32.dll", SetLastError = true)] internal static extern bool WriteProcessMemory(IntPtr process, IntPtr address, byte[] data, UIntPtr size, out UIntPtr written);
    [DllImport("kernel32.dll", SetLastError = true)] internal static extern IntPtr CreateRemoteThread(IntPtr process, IntPtr attributes, UIntPtr stack, IntPtr start, IntPtr parameter, uint flags, IntPtr id);
    [DllImport("kernel32.dll", SetLastError = true)] internal static extern uint WaitForSingleObject(IntPtr handle, uint milliseconds);
    [DllImport("kernel32.dll", SetLastError = true)] internal static extern bool GetExitCodeThread(IntPtr thread, out uint result);
    [DllImport("kernel32.dll", SetLastError = true)] internal static extern bool CloseHandle(IntPtr handle);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)] internal static extern IntPtr GetModuleHandle(string name);
    [DllImport("kernel32.dll", CharSet = CharSet.Ansi, ExactSpelling = true, SetLastError = true)] internal static extern IntPtr GetProcAddress(IntPtr module, string name);
    [DllImport("kernel32.dll", EntryPoint = "GetModuleHandleExW", SetLastError = true)] internal static extern bool GetModuleHandleEx(uint flags, IntPtr address, out IntPtr module);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)] internal static extern uint GetModuleFileName(IntPtr module, StringBuilder path, int size);
}
