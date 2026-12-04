// slotmod.exe —— Slotbound 品级概率 + 转动保底修改器
// 复用 slotbound-trainer 的 Lua 桥（slotbound_lua.dll，命名管道 slotbound_lua）。
// 用法：
//   slotmod.exe                图形界面
//   slotmod.exe --apply        读取 config.json 并应用（概率 + 保底）
//   slotmod.exe --status       读取状态
//   slotmod.exe --restore      恢复游戏原逻辑
//   slotmod.exe --watch        后台监视：游戏启动后自动注入并应用（每次启动自动生效）
using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.Diagnostics;
using System.Drawing;
using System.Globalization;
using System.IO;
using System.IO.Pipes;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Threading.Tasks;
using System.Web.Script.Serialization;
using System.Windows.Forms;

[assembly: AssemblyTitle("slotbound-slotmod")]
[assembly: AssemblyVersion("1.2.0.0")]

namespace SlotMod
{
    internal static class Program
    {
        [STAThread]
        public static int Main(string[] args)
        {
            if (args.Length > 0) return CommandLine(args);
            Native.SetProcessDPIAware();
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            Application.ThreadException += delegate(object s, ThreadExceptionEventArgs e) {
                MessageBox.Show(e.Exception.Message, "slotmod", MessageBoxButtons.OK, MessageBoxIcon.Error);
            };
            try { Application.Run(new MainForm()); return 0; }
            catch (Exception e) { MessageBox.Show(e.Message, "slotmod", MessageBoxButtons.OK, MessageBoxIcon.Error); return 1; }
        }

        private static int CommandLine(string[] args)
        {
            using (var output = new StreamWriter(Console.OpenStandardOutput(), new UTF8Encoding(false)))
            {
                output.AutoFlush = true;
                try
                {
                    string action = args[0].TrimStart('-').ToLowerInvariant();
                    var store = new ConfigStore(AppDomain.CurrentDomain.BaseDirectory);
                    if (action == "watch")
                    {
                        Watcher.Run(store, delegate(string line) { output.WriteLine(line); }, null);
                        return 0;
                    }
                    if (action != "apply" && action != "status" && action != "restore")
                        throw new ArgumentException("用法：slotmod.exe --apply | --status | --restore | --watch");
                    Config config = action == "apply" ? store.Load() : null;
                    string text = Localize(Controller.Run(action, config));
                    output.WriteLine(text);
                    return 0;
                }
                catch (Exception e) { output.WriteLine("错误：" + e.Message); return 1; }
            }
        }

        public static string Localize(string text)
        {
            text = text
                .Replace("Custom ordinary unit rolls enabled", "自定义单位品级概率已启用")
                .Replace("Original game unit rolls", "当前使用游戏原始品级概率")
                .Replace("Applied ordinary unit grade percentages", "已应用单位品级概率与保底")
                .Replace("Restored original grade-roll function and pity hooks", "已恢复游戏原始抽取与保底逻辑")
                .Replace("Already using original game unit rolls", "当前已是游戏原始逻辑")
                .Replace("Grade hook was replaced; reapply after restarting the game", "品级挂钩已被替换；请重启游戏后重新应用")
                .Replace("Unsupported game build: grade-roll function not found", "游戏版本不匹配：未找到品级抽取函数，请更新修改器")
                .Replace("Battlefield unavailable", "战场模块不可用，等游戏完全加载后重试")
                .Replace("Slot machine unavailable", "老虎机未就绪，进入游戏界面后重试")
                .Replace("pityInstalled", "保底")
                .Replace("种类权重已生效(实时投影权重)", "单位种类概率已生效（实时投影）")
                .Replace("种类权重已生效(符号权重表)", "单位种类概率已生效")
                .Replace("种类权重已还原", "已恢复游戏原始种类概率")
                .Replace("Unsupported symbol set:", "游戏版本不匹配：符号集合异常")
                .Replace("Class percentages must sum to 100", "六项种类概率合计必须为 100")
                .Replace("Invalid class weight:", "无效的种类概率")
                .Replace("Invalid joker percent", "无效的小丑概率");
            for (int i = 0; i < Config.Keys.Length; i++) text = text.Replace(Config.Keys[i] + ":", Config.Labels[i] + "：");
            for (int i = 0; i < Config.ClassKeys.Length; i++) text = text.Replace(Config.ClassKeys[i] + ":", Config.ClassLabels[i] + "：");
            return text.Replace("\n", Environment.NewLine);
        }
    }

    internal sealed class Config
    {
        public static readonly string[] Keys = { "normal", "advanced", "rare", "legendary", "prism" };
        public static readonly string[] Labels = { "普通", "高级", "稀有", "传说", "凌彩" };
        public static readonly string[] ClassKeys = { "W", "A", "S", "M", "H", "D" };
        public static readonly string[] ClassLabels = { "战士", "弓箭手", "枪兵", "法师", "骑兵", "决斗者" };
        public readonly double[] Values;
        public readonly double[] ClassValues;
        public double Joker;
        public int Pity;
        public Config(double[] values, int pity) : this(values, pity, null, 0) { }
        public Config(double[] values, int pity, double[] classValues, double joker)
        {
            Values = (double[])values.Clone();
            ClassValues = classValues == null ? (double[])DefaultClass().Clone() : (double[])classValues.Clone();
            Joker = joker;
            Pity = pity;
            Validate();
        }
        public static double[] DefaultClass() { return new double[] { 20, 20, 20, 15, 15, 10 }; }
        public static Config Default() { return new Config(new double[] { 30, 30, 20, 10, 10 }, 2, DefaultClass(), 0); }
        public void Validate()
        {
            if (Values.Length != 5) throw new ArgumentException("需要五项品级概率。");
            double total = 0;
            foreach (double v in Values)
            {
                if (Double.IsNaN(v) || Double.IsInfinity(v) || v < 0 || v > 100)
                    throw new ArgumentException("每项概率必须在 0% 到 100% 之间。");
                total += v;
            }
            if (Math.Abs(total - 100) > 0.00001) throw new ArgumentException("五项概率合计必须为 100%。");
            if (ClassValues.Length != 6) throw new ArgumentException("需要六项种类概率。");
            double ctotal = 0;
            foreach (double v in ClassValues)
            {
                if (Double.IsNaN(v) || Double.IsInfinity(v) || v < 0 || v > 100)
                    throw new ArgumentException("每项种类概率必须在 0% 到 100% 之间。");
                ctotal += v;
            }
            if (Math.Abs(ctotal - 100) > 0.00001) throw new ArgumentException("六项种类概率合计必须为 100%。");
            if (Double.IsNaN(Joker) || Double.IsInfinity(Joker) || Joker < 0 || Joker > 100)
                throw new ArgumentException("小丑概率必须在 0% 到 100% 之间（0 = 不修改）。");
            if (Pity < 1 || Pity > 50) throw new ArgumentException("保底阈值必须在 1 到 50 次之间。");
        }
        public string ToLua()
        {
            Validate();
            var fields = new List<string>();
            for (int i = 0; i < 5; i++) fields.Add(Keys[i] + "=" + Values[i].ToString("R", CultureInfo.InvariantCulture));
            return "{" + String.Join(",", fields.ToArray()) + "}";
        }
        public string ClassToLua()
        {
            Validate();
            var cfields = new List<string>();
            for (int i = 0; i < 6; i++) cfields.Add(ClassKeys[i] + "=" + ClassValues[i].ToString("R", CultureInfo.InvariantCulture));
            return "{" + String.Join(",", cfields.ToArray()) + "}";
        }
        public string ToJson()
        {
            Validate();
            var fields = new List<string>();
            for (int i = 0; i < 5; i++) fields.Add("  \"" + Keys[i] + "\": " + Values[i].ToString("R", CultureInfo.InvariantCulture));
            var cfields = new List<string>();
            for (int i = 0; i < 6; i++) cfields.Add("    \"" + ClassKeys[i] + "\": " + ClassValues[i].ToString("R", CultureInfo.InvariantCulture));
            return "{\r\n" + String.Join(",\r\n", fields.ToArray()) + ",\r\n  \"pity\": " + Pity.ToString(CultureInfo.InvariantCulture)
                + ",\r\n  \"classWeights\": {\r\n" + String.Join(",\r\n", cfields.ToArray()) + "\r\n  }"
                + ",\r\n  \"joker\": " + Joker.ToString("R", CultureInfo.InvariantCulture) + "\r\n}\r\n";
        }
        public static Config Parse(string json)
        {
            Dictionary<string, object> data;
            try { data = new JavaScriptSerializer().Deserialize<Dictionary<string, object>>(json); }
            catch (Exception e) { throw new ArgumentException("config.json 格式不正确：" + e.Message); }
            if (data == null) throw new ArgumentException("config.json 为空。");
            var values = new double[5];
            for (int i = 0; i < 5; i++)
            {
                object v;
                if (!data.TryGetValue(Config.Keys[i], out v) || !(v is int || v is long || v is decimal || v is double || v is float))
                    throw new ArgumentException("配置缺少有效数字：" + Config.Keys[i]);
                values[i] = Convert.ToDouble(v, CultureInfo.InvariantCulture);
            }
            var classValues = DefaultClass();
            object cw;
            if (data.TryGetValue("classWeights", out cw) && cw is Dictionary<string, object>)
            {
                var cdata = (Dictionary<string, object>)cw;
                for (int i = 0; i < 6; i++)
                {
                    object v;
                    if (cdata.TryGetValue(Config.ClassKeys[i], out v) && (v is int || v is long || v is decimal || v is double || v is float))
                        classValues[i] = Convert.ToDouble(v, CultureInfo.InvariantCulture);
                }
            }
            int pity = 2;
            object p;
            if (data.TryGetValue("pity", out p) && (p is int || p is long || p is decimal || p is double || p is float))
                pity = Convert.ToInt32(p, CultureInfo.InvariantCulture);
            double joker = 0;
            object j;
            if (data.TryGetValue("joker", out j) && (j is int || j is long || j is decimal || j is double || j is float))
                joker = Convert.ToDouble(j, CultureInfo.InvariantCulture);
            return new Config(values, pity, classValues, joker);
        }
    }

    internal sealed class ConfigStore
    {
        public readonly string FilePath;
        public ConfigStore(string directory)
        {
            FilePath = Path.Combine(directory, "config.json");
        }
        public Config Load()
        {
            if (!File.Exists(FilePath)) return Config.Default();
            return Config.Parse(File.ReadAllText(FilePath, Encoding.UTF8));
        }
        public void Save(Config config)
        {
            string temp = FilePath + "." + Guid.NewGuid().ToString("N") + ".tmp";
            try
            {
                File.WriteAllText(temp, config.ToJson(), new UTF8Encoding(false));
                if (File.Exists(FilePath)) File.Replace(temp, FilePath, null);
                else File.Move(temp, FilePath);
            }
            finally { if (File.Exists(temp)) File.Delete(temp); }
        }
    }

    internal static class Resources
    {
        public static string Lua(string action, Config config)
        {
            if (action != "apply" && action != "restore" && action != "status")
                throw new ArgumentException("未知操作。");
            if (action == "apply" && config == null) throw new ArgumentException("没有提供配置。");
            string dir = AppDomain.CurrentDomain.BaseDirectory;
            string path = Path.Combine(dir, "mod.lua");
            if (!File.Exists(path)) throw new InvalidOperationException("缺少 mod.lua：" + path);
            string text = File.ReadAllText(path, Encoding.UTF8);
            return text
                .Replace("__ACTION__", "\"" + action + "\"")
                .Replace("__WEIGHTS__", config == null ? "{}" : config.ToLua())
                .Replace("__PITY__", (config == null ? 2 : config.Pity).ToString(CultureInfo.InvariantCulture))
                .Replace("__CLASS_WEIGHTS__", config == null ? "{}" : config.ClassToLua())
                .Replace("__JOKER__", (config == null ? 0 : config.Joker).ToString("R", CultureInfo.InvariantCulture));
        }
        public static string DllPath()
        {
            string path = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "slotbound_lua.dll");
            if (!File.Exists(path)) throw new InvalidOperationException("缺少 slotbound_lua.dll：" + path);
            return path;
        }
    }

    internal static class Controller
    {
        public static string Run(string action, Config config)
        {
            return Run(action, config, 10000);
        }
        public static string Run(string action, Config config, int timeout)
        {
            string script = Resources.Lua(action, config);
            using (Process game = FindGame())
            {
                Injector.Ensure(game, Resources.DllPath());
                string result;
                try { result = Bridge.Exchange(script, timeout); }
                finally
                {
                    // 关键：操作完成后立即卸载 Lua 桥。
                    // 注入的桥会让游戏的原生文件写入层静默丢弃写盘（存档/报告/设置全部丢失），
                    // 卸载后 IAT 恢复原状，游戏自己的保存机制不受影响；Lua 修改仍留在游戏内生效。
                    Injector.UnloadBridge(game);
                }
                return result;
            }
        }
        private static Process FindGame()
        {
            Process[] games = Process.GetProcessesByName("Slotbound");
            if (games.Length != 1)
            {
                foreach (Process p in games) p.Dispose();
                throw new InvalidOperationException(games.Length == 0 ? "请先启动 Slotbound，等待进入游戏后重试。" : "检测到多个 Slotbound 进程，请只保留一个游戏实例。");
            }
            return games[0];
        }
    }

    internal static class Watcher
    {
        private static int lastPid = -1;
        public static volatile bool StopRequested;
        public static void Run(ConfigStore store, Action<string> log, Func<bool> shouldStop)
        {
            log("自动生效模式已启动：监视 Slotbound，进入游戏后自动注入并应用。");
            while (!StopRequested && !(shouldStop != null && shouldStop()))
            {
                try
                {
                    Process[] games = Process.GetProcessesByName("Slotbound");
                    if (games.Length == 1)
                    {
                        int pid = games[0].Id;
                        if (pid != lastPid)
                        {
                            try
                            {
                                Config config = store.Load();
                                string text = Controller.Run("apply", config, 4000);
                                lastPid = pid;
                                log("[" + DateTime.Now.ToString("HH:mm:ss") + "] 已自动应用（PID " + pid + "）：\n" + Program.Localize(text));
                            }
                            catch (Exception e)
                            {
                                // 游戏尚未加载完 / 需要提权：不打断监视，稍后重试
                                log("[" + DateTime.Now.ToString("HH:mm:ss") + "] 等待中：" + e.Message);
                            }
                        }
                    }
                    else if (games.Length == 0)
                    {
                        lastPid = -1;
                    }
                    foreach (Process p in games) p.Dispose();
                }
                catch (Exception e) { log("监视错误：" + e.Message); }
                for (int i = 0; i < 10; i++)
                {
                    if (StopRequested) break;
                    Thread.Sleep(300);
                }
            }
            log("自动生效模式已停止。");
        }
    }

    internal static class Bridge
    {
        public static string Exchange(string code, int timeout)
        {
            using (var pipe = new NamedPipeClientStream(".", "slotbound_lua", PipeDirection.InOut, PipeOptions.Asynchronous))
            {
                try { pipe.Connect(timeout); }
                catch (TimeoutException) { throw new TimeoutException("连接游戏超时，请等待游戏加载完成后重试。"); }
                byte[] body = Encoding.UTF8.GetBytes(code);
                if (body.Length > 16 * 1024 * 1024) throw new IOException("请求过大。");
                byte[] length = BitConverter.GetBytes(body.Length);
                var deadline = Stopwatch.StartNew();
                Await(pipe.WriteAsync(length, 0, length.Length), deadline, timeout);
                Await(pipe.WriteAsync(body, 0, body.Length), deadline, timeout);
                byte[] header = Read(pipe, 4, deadline, timeout);
                int size = BitConverter.ToInt32(header, 0);
                if (size < 1 || size > 16 * 1024 * 1024) throw new IOException("游戏返回的数据长度无效。");
                byte[] data = Read(pipe, size, deadline, timeout);
                string result = Encoding.UTF8.GetString(data, 1, data.Length - 1);
                if (data[0] != (byte)'0') throw new InvalidOperationException("游戏未执行此操作：" + result);
                return result;
            }
        }
        private static byte[] Read(Stream stream, int count, Stopwatch deadline, int timeout)
        {
            var buffer = new byte[count];
            int offset = 0;
            while (offset < count)
            {
                Task<int> task = stream.ReadAsync(buffer, offset, count - offset);
                Await(task, deadline, timeout);
                int read = task.Result;
                if (read == 0) throw new IOException("与游戏的连接已断开，请重试。");
                offset += read;
            }
            return buffer;
        }
        private static void Await(Task task, Stopwatch deadline, int timeout)
        {
            int left = Math.Max(0, timeout - (int)deadline.ElapsedMilliseconds);
            try { if (!task.Wait(left)) throw new TimeoutException("游戏响应超时，请切回游戏等待加载完成后重试。"); }
            catch (AggregateException e) { throw e.GetBaseException(); }
        }
    }

    internal static class Injector
    {
        public static void Ensure(Process game, string dllPath)
        {
            if (!Environment.Is64BitProcess) throw new InvalidOperationException("请使用 64 位 Windows 运行本程序。");
            IntPtr process = Native.OpenProcess(0x43A, false, game.Id);
            if (process == IntPtr.Zero) Error("无法访问游戏。如果游戏以管理员身份运行，请用相同权限启动修改器。");
            try
            {
                bool wow64;
                if (!Native.IsWow64Process(process, out wow64)) Error("无法检测游戏位数。");
                if (wow64) throw new InvalidOperationException("当前只支持 64 位 Slotbound。");
                bool bridgeLoaded = false, love = false, lua = false;
                foreach (ProcessModule module in game.Modules)
                {
                    string name = module.ModuleName.ToLowerInvariant();
                    if (name == "love.dll") love = true;
                    if (name == "lua51.dll") lua = true;
                    if (name.StartsWith("slotbound_lua", StringComparison.Ordinal) && name.EndsWith(".dll", StringComparison.Ordinal)) bridgeLoaded = true;
                }
                if (!love || !lua) throw new InvalidOperationException("游戏尚未加载完成，或不是受支持的 Slotbound 版本。");
                if (bridgeLoaded) return;
                Load(game, process, dllPath);
            }
            finally { Native.CloseHandle(process); }
        }
        private static void Load(Process game, IntPtr process, string dll)
        {
            IntPtr local = Native.GetProcAddress(Native.GetModuleHandle("kernel32.dll"), "LoadLibraryW");
            if (local == IntPtr.Zero) Error("无法获取系统 DLL 加载接口。");
            IntPtr owner;
            if (!Native.GetModuleHandleEx(0x00000006, local, out owner)) Error("无法定位系统 DLL 模块。");
            var name = new StringBuilder(32768);
            if (Native.GetModuleFileName(owner, name, name.Capacity) == 0) Error("无法读取系统模块路径。");
            string ownerName = Path.GetFileName(name.ToString());
            long offset = local.ToInt64() - owner.ToInt64();
            IntPtr remoteLoad = IntPtr.Zero;
            foreach (ProcessModule m in game.Modules)
                if (String.Equals(m.ModuleName, ownerName, StringComparison.OrdinalIgnoreCase))
                    remoteLoad = new IntPtr(m.BaseAddress.ToInt64() + offset);
            if (remoteLoad == IntPtr.Zero) throw new InvalidOperationException("未找到游戏中的系统加载接口。");
            byte[] path = Encoding.Unicode.GetBytes(dll + "\0");
            IntPtr remote = Native.VirtualAllocEx(process, IntPtr.Zero, (UIntPtr)path.Length, 0x3000, 4);
            if (remote == IntPtr.Zero) Error("无法为 Lua 桥分配内存。");
            IntPtr thread = IntPtr.Zero;
            bool finished = false;
            try
            {
                UIntPtr written;
                if (!Native.WriteProcessMemory(process, remote, path, (UIntPtr)path.Length, out written) || written.ToUInt64() != (ulong)path.Length)
                    Error("无法写入 Lua 桥路径。");
                thread = Native.CreateRemoteThread(process, IntPtr.Zero, UIntPtr.Zero, remoteLoad, remote, 0, IntPtr.Zero);
                if (thread == IntPtr.Zero) Error("无法加载 Lua 桥。");
                if (Native.WaitForSingleObject(thread, 10000) != 0) throw new TimeoutException("Lua 桥加载超时，请重启游戏后重试。");
                finished = true;
                uint result;
                if (!Native.GetExitCodeThread(thread, out result)) Error("无法读取 Lua 桥加载结果。");
                if (result == 0) throw new IOException("Lua 桥加载失败，请检查游戏版本或文件访问权限。");
            }
            finally
            {
                if (thread != IntPtr.Zero) Native.CloseHandle(thread);
                if (finished || thread == IntPtr.Zero) Native.VirtualFreeEx(process, remote, UIntPtr.Zero, 0x8000);
            }
        }
        private static void Error(string message) { throw new Win32Exception(Marshal.GetLastWin32Error(), message); }

        // 通知 Lua 桥卸载（桥卸载时会恢复 IAT 挂钩，游戏写入层恢复工作）
        public static void UnloadBridge(Process game)
        {
            try
            {
                IntPtr h = Native.OpenEventW(0x0002, false, "Local\\slotbound_lua_unload");
                if (h == IntPtr.Zero) return;
                Native.SetEvent(h);
                Native.CloseHandle(h);
            }
            catch { }
        }
    }

    internal static class Native
    {
        [DllImport("user32.dll")] internal static extern bool SetProcessDPIAware();
        [DllImport("kernel32.dll", SetLastError=true)] internal static extern IntPtr OpenProcess(uint access, bool inherit, int pid);
        [DllImport("kernel32.dll", SetLastError=true)] internal static extern bool IsWow64Process(IntPtr process, out bool wow64);
        [DllImport("kernel32.dll", SetLastError=true)] internal static extern IntPtr VirtualAllocEx(IntPtr process, IntPtr address, UIntPtr size, uint type, uint protect);
        [DllImport("kernel32.dll", SetLastError=true)] internal static extern bool VirtualFreeEx(IntPtr process, IntPtr address, UIntPtr size, uint type);
        [DllImport("kernel32.dll", SetLastError=true)] internal static extern bool WriteProcessMemory(IntPtr process, IntPtr address, byte[] data, UIntPtr size, out UIntPtr written);
        [DllImport("kernel32.dll", SetLastError=true)] internal static extern IntPtr CreateRemoteThread(IntPtr process, IntPtr attributes, UIntPtr stack, IntPtr start, IntPtr parameter, uint flags, IntPtr id);
        [DllImport("kernel32.dll", SetLastError=true)] internal static extern uint WaitForSingleObject(IntPtr handle, uint milliseconds);
        [DllImport("kernel32.dll", SetLastError=true)] internal static extern bool GetExitCodeThread(IntPtr thread, out uint result);
        [DllImport("kernel32.dll", SetLastError=true)] internal static extern bool CloseHandle(IntPtr handle);
        [DllImport("kernel32.dll", CharSet=CharSet.Unicode, SetLastError=true)] internal static extern IntPtr GetModuleHandle(string name);
        [DllImport("kernel32.dll", CharSet=CharSet.Ansi, ExactSpelling=true, SetLastError=true)] internal static extern IntPtr GetProcAddress(IntPtr module, string name);
        [DllImport("kernel32.dll", EntryPoint="GetModuleHandleExW", SetLastError=true)] internal static extern bool GetModuleHandleEx(uint flags, IntPtr address, out IntPtr module);
        [DllImport("kernel32.dll", CharSet=CharSet.Unicode, SetLastError=true)] internal static extern uint GetModuleFileName(IntPtr module, StringBuilder path, int size);
        [DllImport("kernel32.dll", EntryPoint="OpenEventW", SetLastError=true, CharSet=CharSet.Unicode)] internal static extern IntPtr OpenEventW(uint access, bool inherit, string name);
        [DllImport("kernel32.dll", SetLastError=true)] internal static extern bool SetEvent(IntPtr handle);
    }

    internal sealed class MainForm : Form
    {
        private readonly ConfigStore store;
        private readonly NumericUpDown[] fields = new NumericUpDown[5];
        private readonly NumericUpDown[] classFields = new NumericUpDown[6];
        private readonly NumericUpDown pityField = new NumericUpDown();
        private readonly NumericUpDown jokerField = new NumericUpDown();
        private readonly CheckBox autoBox = new CheckBox();
        private readonly Label total = new Label();
        private readonly Label classTotal = new Label();
        private readonly Label connection = new Label();
        private readonly TextBox output = new TextBox();
        private readonly List<Button> buttons = new List<Button>();
        private readonly System.Windows.Forms.Timer timer = new System.Windows.Forms.Timer();
        private Thread watchThread;
        private volatile bool closing;
        private readonly Color ink = Color.FromArgb(28, 39, 57);
        private readonly Color muted = Color.FromArgb(104, 117, 137);
        private bool busy;

        public MainForm()
        {
            Text = "slotmod · Slotbound 概率与保底修改器";
            Font = new Font("Microsoft YaHei UI", 10F);
            BackColor = Color.FromArgb(246, 248, 252);
            ForeColor = ink;
            AutoScaleDimensions = new SizeF(96F, 96F);
            AutoScaleMode = AutoScaleMode.Dpi;
            ClientSize = new Size(744, 1060);
            FormBorderStyle = FormBorderStyle.FixedSingle;
            MaximizeBox = false;
            StartPosition = FormStartPosition.CenterScreen;
            Icon = SystemIcons.Application;
            store = new ConfigStore(AppDomain.CurrentDomain.BaseDirectory);

            AddLabel("slotbound-slotmod", 28, 18, 520, 50, 19F, ink, FontStyle.Bold);
            AddLabel("单位品级概率 + 单位种类概率 + 转动保底修改器", 30, 70, 650, 30, 11F, muted, FontStyle.Regular);
            connection.SetBounds(30, 110, 680, 28); connection.ForeColor = muted; Controls.Add(connection);

            var card = new Panel { BackColor = Color.White };
            card.SetBounds(28, 146, 688, 300); Controls.Add(card);
            var heading = new Label { Text = "品级分配", Font = new Font(Font, FontStyle.Bold) };
            heading.SetBounds(20, 16, 230, 26); card.Controls.Add(heading);
            var caption = new Label { Text = "五项合计需为 100%", ForeColor = muted, TextAlign = ContentAlignment.MiddleRight };
            caption.SetBounds(410, 16, 252, 26); card.Controls.Add(caption);
            Color[] colors = { muted, Color.FromArgb(44, 145, 92), Color.FromArgb(58, 121, 211), Color.FromArgb(184, 120, 24), Color.FromArgb(147, 71, 196) };
            for (int i = 0; i < 5; i++)
            {
                int y = 53 + i * 37;
                var dot = new Panel { BackColor = colors[i] }; dot.SetBounds(23, y + 8, 5, 14); card.Controls.Add(dot);
                var label = new Label { Text = Config.Labels[i], ForeColor = ink }; label.SetBounds(40, y + 3, 180, 28); card.Controls.Add(label);
                fields[i] = new NumericUpDown { Minimum = 0, Maximum = 100, DecimalPlaces = 3, Increment = 1, TextAlign = HorizontalAlignment.Right };
                fields[i].SetBounds(472, y, 144, 30); fields[i].ValueChanged += delegate { UpdateTotal(); }; card.Controls.Add(fields[i]);
                var percent = new Label { Text = "%", ForeColor = muted }; percent.SetBounds(630, y + 3, 30, 26); card.Controls.Add(percent);
            }
            var pityLabel = new Label { Text = "保底：连续 N 次转动没出单位，下一次必出", ForeColor = ink };
            pityLabel.SetBounds(40, 243, 420, 28); card.Controls.Add(pityLabel);
            pityField.Minimum = 1; pityField.Maximum = 50; pityField.Increment = 1; pityField.TextAlign = HorizontalAlignment.Right;
            pityField.SetBounds(472, 240, 144, 30); card.Controls.Add(pityField);
            var pityUnit = new Label { Text = "次", ForeColor = muted }; pityUnit.SetBounds(630, 243, 30, 26); card.Controls.Add(pityUnit);
            total.SetBounds(22, 272, 630, 26); total.TextAlign = ContentAlignment.MiddleRight; card.Controls.Add(total);

            var card2 = new Panel { BackColor = Color.White };
            card2.SetBounds(28, 456, 688, 296); Controls.Add(card2);
            var heading2 = new Label { Text = "单位种类概率", Font = new Font(Font, FontStyle.Bold) };
            heading2.SetBounds(20, 14, 230, 26); card2.Controls.Add(heading2);
            var caption2 = new Label { Text = "六项合计需为 100%", ForeColor = muted, TextAlign = ContentAlignment.MiddleRight };
            caption2.SetBounds(410, 14, 252, 26); card2.Controls.Add(caption2);
            Color[] classColors = { Color.FromArgb(196, 88, 60), Color.FromArgb(58, 141, 121), Color.FromArgb(88, 108, 196), Color.FromArgb(147, 71, 196), Color.FromArgb(184, 140, 24), Color.FromArgb(104, 117, 137) };
            for (int i = 0; i < 6; i++)
            {
                int y = 48 + i * 34;
                var dot = new Panel { BackColor = classColors[i] }; dot.SetBounds(23, y + 7, 5, 14); card2.Controls.Add(dot);
                var label = new Label { Text = Config.ClassLabels[i], ForeColor = ink }; label.SetBounds(40, y + 2, 180, 28); card2.Controls.Add(label);
                classFields[i] = new NumericUpDown { Minimum = 0, Maximum = 100, DecimalPlaces = 3, Increment = 1, TextAlign = HorizontalAlignment.Right };
                classFields[i].SetBounds(472, y, 144, 30); classFields[i].ValueChanged += delegate { UpdateTotal(); }; card2.Controls.Add(classFields[i]);
                var percent = new Label { Text = "%", ForeColor = muted }; percent.SetBounds(630, y + 2, 30, 26); card2.Controls.Add(percent);
            }
            var jokerLabel = new Label { Text = "小丑（特殊符号）出现概率，0 = 不修改", ForeColor = ink };
            jokerLabel.SetBounds(40, 250, 420, 28); card2.Controls.Add(jokerLabel);
            jokerField.Minimum = 0; jokerField.Maximum = 100; jokerField.DecimalPlaces = 3; jokerField.Increment = 1; jokerField.TextAlign = HorizontalAlignment.Right;
            jokerField.SetBounds(472, 247, 144, 30); card2.Controls.Add(jokerField);
            var jokerUnit = new Label { Text = "%", ForeColor = muted }; jokerUnit.SetBounds(630, 250, 30, 26); card2.Controls.Add(jokerUnit);
            classTotal.SetBounds(22, 272, 630, 22); classTotal.TextAlign = ContentAlignment.MiddleRight; card2.Controls.Add(classTotal);

            autoBox.Text = "自动生效：监视游戏启动，自动注入并应用（每次开游戏无需手动操作）";
            autoBox.SetBounds(40, 766, 620, 28); Controls.Add(autoBox);

            Button apply = AddButton("应用并保存", 28, 806, 214, true);
            apply.Click += async delegate { await Act("apply"); };
            Button status = AddButton("读取当前状态", 256, 806, 214, false);
            status.Click += async delegate { await Act("status"); };
            Button restore = AddButton("恢复游戏原概率", 484, 806, 232, false);
            restore.Click += async delegate { await Act("restore"); };

            output.SetBounds(28, 862, 688, 110);
            output.Multiline = true; output.ReadOnly = true; output.BorderStyle = BorderStyle.FixedSingle;
            output.BackColor = Color.White; output.ForeColor = ink; output.ScrollBars = ScrollBars.Vertical;
            Controls.Add(output);
            AddLabel("保底说明：连续 N 次转动没出英雄单位时，下一次转动强制出单位（出单位后重新计数）。", 28, 980, 690, 24, 9F, muted, FontStyle.Regular);
            AddLabel("种类说明：种类 = 转盘符号（战士/弓箭手/枪兵/法师/骑兵/决斗者），小丑为特殊符号，默认只在特定核心下出现。", 28, 1002, 690, 24, 9F, muted, FontStyle.Regular);
            AddLabel("游戏重启后：概率失效；若勾选自动生效则会自动重新应用。核心道具升品等沿用游戏逻辑。", 28, 1024, 690, 22, 9F, muted, FontStyle.Regular);
            try
            {
                Config c = store.Load();
                SetValues(c);
                output.Text = "已载入配置（概率与保底）。点击“应用并保存”使其在游戏中生效。";
                autoBox.Checked = true;
            }
            catch (Exception e) { SetValues(Config.Default()); output.Text = "配置读取失败，已填入默认值；尚未应用。\r\n" + e.Message; }
            timer.Interval = 2000; timer.Tick += delegate { UpdateConnection(); }; timer.Start();
            UpdateConnection();
            if (autoBox.Checked) StartWatcher();
            autoBox.CheckedChanged += delegate { if (autoBox.Checked) StartWatcher(); };
            FormClosing += delegate(object s, FormClosingEventArgs e) {
                closing = true;
                Watcher.StopRequested = true;
                timer.Stop();
                // 不再取消关闭：后台线程为后台级，进程立即退出；应用中的操作会被放弃
            };
        }
        private void StartWatcher()
        {
            if (watchThread != null && watchThread.IsAlive) return;
            watchThread = new Thread(delegate() {
                try { Watcher.Run(store, delegate(string line) { SafeLog(line); }, delegate() { return closing; }); } catch { }
            });
            watchThread.IsBackground = true;
            watchThread.Start();
        }
        private void SafeLog(string line)
        {
            if (closing || IsDisposed || !IsHandleCreated) return;
            try
            {
                if (InvokeRequired) { BeginInvoke((MethodInvoker)delegate { SafeLog(line); }); return; }
                output.AppendText(Environment.NewLine + line.Replace("\n", Environment.NewLine));
            }
            catch (ObjectDisposedException) { }
            catch (InvalidOperationException) { }
        }
        private void AddLabel(string text, int x, int y, int w, int h, float size, Color color, FontStyle style)
        {
            var label = new Label { Text = text, ForeColor = color, Font = new Font("Microsoft YaHei UI", size, style) };
            label.SetBounds(x,y,w,h); Controls.Add(label);
        }
        private Button AddButton(string text, int x, int y, int width, bool primary)
        {
            var b = new Button { Text = text, FlatStyle = FlatStyle.Flat, BackColor = primary ? Color.FromArgb(49, 103, 222) : Color.White,
                ForeColor = primary ? Color.White : ink, Cursor = Cursors.Hand };
            b.FlatAppearance.BorderColor = primary ? b.BackColor : Color.FromArgb(216, 222, 233);
            b.SetBounds(x, y, width, 42); Controls.Add(b); buttons.Add(b); return b;
        }
        private void SetValues(Config config)
        {
            for (int i = 0; i < 5; i++) fields[i].Value = (decimal)config.Values[i];
            for (int i = 0; i < 6; i++) classFields[i].Value = (decimal)config.ClassValues[i];
            pityField.Value = Math.Max(1, Math.Min(50, config.Pity));
            jokerField.Value = (decimal)Math.Max(0, Math.Min(100, config.Joker));
            UpdateTotal();
        }
        private void UpdateTotal()
        {
            decimal sum = 0; foreach (NumericUpDown f in fields) if (f != null) sum += f.Value;
            total.Text = "合计  " + sum.ToString("0.###", CultureInfo.CurrentCulture) + "%";
            total.ForeColor = sum == 100 ? Color.FromArgb(31, 132, 83) : Color.FromArgb(194, 60, 52);
            decimal csum = 0; foreach (NumericUpDown f in classFields) if (f != null) csum += f.Value;
            classTotal.Text = "种类合计  " + csum.ToString("0.###", CultureInfo.CurrentCulture) + "%";
            classTotal.ForeColor = csum == 100 ? Color.FromArgb(31, 132, 83) : Color.FromArgb(194, 60, 52);
        }
        private void UpdateConnection()
        {
            Process[] games = Process.GetProcessesByName("Slotbound");
            connection.Text = games.Length == 1 ? "●  已检测到 Slotbound" : games.Length == 0 ? "○  等待游戏启动" : "●  请只保留一个 Slotbound 实例";
            connection.ForeColor = games.Length == 1 ? Color.FromArgb(31, 132, 83) : muted;
            foreach (Process p in games) p.Dispose();
        }
        private async System.Threading.Tasks.Task Act(string action)
        {
            if (busy || closing) return;
            busy = true;
            foreach (Button b in buttons) b.Enabled = false;
            foreach (NumericUpDown f in fields) f.Enabled = false;
            foreach (NumericUpDown f in classFields) f.Enabled = false;
            try
            {
                Config config = null;
                if (action == "apply")
                {
                    var values = new double[5]; for (int i=0;i<5;i++) values[i]=(double)fields[i].Value;
                    var classValues = new double[6]; for (int i=0;i<6;i++) classValues[i]=(double)classFields[i].Value;
                    config = new Config(values, (int)pityField.Value, classValues, (double)jokerField.Value);
                    store.Save(config);
                }
                output.Text = action == "apply" ? "配置已保存，正在应用到游戏…" : "正在连接游戏…";
                Config selected = config;
                string result = await System.Threading.Tasks.Task.Run(delegate { return Controller.Run(action, selected); });
                if (IsDisposed) return;
                output.Text = Program.Localize(result);
                if (action == "restore") output.AppendText("\r\n保留输入框中的配置，方便之后再次应用。");
            }
            catch (Exception e) { if (!IsDisposed) output.Text = "操作失败：" + e.Message; }
            finally
            {
                busy = false;
                if (!IsDisposed)
                {
                    foreach (Button b in buttons) b.Enabled = true;
                    foreach (NumericUpDown f in fields) f.Enabled = true;
                    foreach (NumericUpDown f in classFields) f.Enabled = true;
                    UpdateConnection();
                }
            }
        }
        protected override void Dispose(bool disposing) { if (disposing) timer.Dispose(); base.Dispose(); }
    }
}
