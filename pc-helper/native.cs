// The list of programs with one question to Windows instead of several slow ones. readers.ps1 loads this file, and goes on
// the slower way of version 18 when anything in here does not work. C# 5, because Windows PowerShell 5.1 compiles it.
using System;
using System.Collections.Generic;
using System.Globalization;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.RegularExpressions;

namespace Pcm {
    public sealed class Proc {
        public int Id, Parent, Threads, Priority;
        public string Name;
        public long Created;    // 100 ns since 1601, UTC
        public long Cpu;        // 100 ns of processor time
        public long Memory;     // private working set, in bytes
        public long Io;         // bytes read and written
    }

    public static class Native {
        [DllImport("ntdll.dll")] static extern int NtQuerySystemInformation(int kind, IntPtr data, int size, out int needed);
        [DllImport("ntdll.dll")] static extern int NtQueryInformationProcess(IntPtr process, int kind, IntPtr data, int size, out int needed);
        [DllImport("kernel32.dll")] static extern IntPtr OpenProcess(int access, bool inherit, int id);
        [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr h);
        [DllImport("kernel32.dll")] static extern int WTSGetActiveConsoleSessionId();
        [DllImport("iphlpapi.dll")] static extern int GetExtendedTcpTable(IntPtr table, ref int size, bool order, int family, int kind, int reserved);
        [DllImport("pdh.dll", CharSet = CharSet.Unicode)] static extern int PdhOpenQueryW(string source, IntPtr user, out IntPtr query);
        [DllImport("pdh.dll", CharSet = CharSet.Unicode)] static extern int PdhAddEnglishCounterW(IntPtr query, string path, IntPtr user, out IntPtr counter);
        [DllImport("pdh.dll")] static extern int PdhCollectQueryData(IntPtr query);
        [DllImport("pdh.dll")] static extern int PdhCloseQuery(IntPtr query);
        [DllImport("pdh.dll", CharSet = CharSet.Unicode)] static extern int PdhGetFormattedCounterArrayW(IntPtr counter, int format, ref int size, ref int count, IntPtr data);

        public static int ActiveSession() { return WTSGetActiveConsoleSessionId(); }

        // ---- Programs ----
        // SYSTEM_PROCESS_INFORMATION on 64-bit Windows: 256 bytes, then its threads, then the next program.
        public static List<Proc> Parse(IntPtr data, int length) {
            var all = new List<Proc>(300);
            int at = 0;
            while (true) {
                if (at < 0 || at + 256 > length) throw new InvalidOperationException("The list of programs is cut off");
                IntPtr p = new IntPtr(data.ToInt64() + at);
                var x = new Proc();
                x.Id = (int)Marshal.ReadInt64(p, 80);
                x.Parent = (int)Marshal.ReadInt64(p, 88);
                x.Threads = Marshal.ReadInt32(p, 4);
                x.Priority = Marshal.ReadInt32(p, 72);
                x.Memory = Marshal.ReadInt64(p, 8);
                x.Created = Marshal.ReadInt64(p, 32);
                x.Cpu = Marshal.ReadInt64(p, 40) + Marshal.ReadInt64(p, 48);
                x.Io = Marshal.ReadInt64(p, 232) + Marshal.ReadInt64(p, 240);
                int letters = (ushort)Marshal.ReadInt16(p, 56) / 2;
                IntPtr name = Marshal.ReadIntPtr(p, 64);
                x.Name = letters > 0 && name != IntPtr.Zero ? Marshal.PtrToStringUni(name, letters) : (x.Id == 0 ? "Idle" : "");
                if (x.Name.EndsWith(".exe", StringComparison.OrdinalIgnoreCase)) x.Name = x.Name.Substring(0, x.Name.Length - 4);
                all.Add(x);
                int next = Marshal.ReadInt32(p, 0);
                if (next == 0) return all;
                at += next;
            }
        }

        static int room = 1 << 20;
        public static List<Proc> Snapshot() {
            if (IntPtr.Size != 8) throw new PlatformNotSupportedException();
            for (int tries = 0; tries < 6; tries++) {
                IntPtr data = Marshal.AllocHGlobal(room);
                try {
                    int needed, said = NtQuerySystemInformation(5, data, room, out needed);
                    if (said == 0) { var all = Parse(data, room); Check(all); return all; }
                    if (said != unchecked((int)0xC0000004)) throw new InvalidOperationException("Windows said " + said.ToString("x"));
                    room = Math.Max(room * 2, needed + 65536);
                } finally { Marshal.FreeHGlobal(data); }
            }
            throw new InvalidOperationException("The list of programs kept growing");
        }

        // This program itself must be in the list as .NET sees it. If Windows ever changes the form of the list, the slower way is used.
        static void Check(List<Proc> all) {
            using (var me = System.Diagnostics.Process.GetCurrentProcess()) {
                foreach (var x in all) {
                    if (x.Id != me.Id) continue;
                    if (string.Equals(x.Name, me.ProcessName, StringComparison.OrdinalIgnoreCase) && x.Memory > 0 && x.Threads > 0 && Math.Abs(x.Created - me.StartTime.ToFileTimeUtc()) < 20000000) return;
                    break;
                }
            }
            throw new InvalidOperationException("The list of programs has another form");
        }

        // ---- Which script a program works on: only the name of a .py file, as Get-WorkFile in readers.ps1 does it ----
        static readonly Regex Script = new Regex("(?:\"([^\"]+\\.py)\"|(?<![^\\s])([^\\s\"]+\\.py)(?![^\\s]))", RegexOptions.IgnoreCase);
        public static string WorkFile(string command) {
            var m = Script.Match(command ?? "");
            if (!m.Success) return "";
            string path = m.Groups[1].Success ? m.Groups[1].Value : m.Groups[2].Value;
            return path.Substring(path.LastIndexOfAny(new[] { '\\', '/', '=' }) + 1);
        }

        static string CommandLine(int id) {
            IntPtr h = OpenProcess(0x1000, false, id);
            if (h == IntPtr.Zero) return "";
            IntPtr data = IntPtr.Zero;
            try {
                int size = 70000, needed;   // the longest command line is 32767 letters
                data = Marshal.AllocHGlobal(size);
                if (NtQueryInformationProcess(h, 60, data, size, out needed) != 0) return "";
                int letters = (ushort)Marshal.ReadInt16(data, 0) / 2;
                IntPtr text = Marshal.ReadIntPtr(data, IntPtr.Size);
                return letters > 0 && text != IntPtr.Zero ? Marshal.PtrToStringUni(text, letters) : "";
            } finally { if (data != IntPtr.Zero) Marshal.FreeHGlobal(data); CloseHandle(h); }
        }

        static Dictionary<string, string> files = new Dictionary<string, string>();   // asked once for each program that started

        // ---- Graphics card, by process id: percent of its busiest part, and bytes of its memory ----
        static IntPtr query, load, memory;
        static DateTime gpuAt, gpuNone;
        static Dictionary<int, double[]> gpuLast;
        public static Dictionary<int, double[]> Gpu() {
            if (query == IntPtr.Zero) {
                // Without these counters, asking again for every list would only cost time.
                if (Math.Abs((DateTime.UtcNow - gpuNone).TotalMinutes) < 5) return null;
                IntPtr q;
                if (PdhOpenQueryW(null, IntPtr.Zero, out q) != 0) return null;
                if (PdhAddEnglishCounterW(q, "\\GPU Engine(*)\\Utilization Percentage", IntPtr.Zero, out load) != 0 ||
                    PdhAddEnglishCounterW(q, "\\GPU Process Memory(*)\\Dedicated Usage", IntPtr.Zero, out memory) != 0 || PdhCollectQueryData(q) != 0) { PdhCloseQuery(q); gpuNone = DateTime.UtcNow; return null; }
                query = q; gpuAt = DateTime.UtcNow;
                System.Threading.Thread.Sleep(250);   // a load needs two looks
            }
            else if (gpuLast != null && Math.Abs((DateTime.UtcNow - gpuAt).TotalMilliseconds) < 250) return gpuLast;
            else if (Math.Abs((DateTime.UtcNow - gpuAt).TotalSeconds) > 30) { PdhCollectQueryData(query); System.Threading.Thread.Sleep(250); }
            gpuAt = DateTime.UtcNow;
            if (PdhCollectQueryData(query) != 0) { PdhCloseQuery(query); query = IntPtr.Zero; gpuLast = null; return null; }
            return gpuLast = Sum(Values(load), Values(memory));
        }

        public static List<KeyValuePair<string, double>> Values(IntPtr counter) {
            var all = new List<KeyValuePair<string, double>>();
            for (int tries = 0; tries < 4; tries++) {
                int size = 0, count = 0;
                int said = PdhGetFormattedCounterArrayW(counter, 0x200, ref size, ref count, IntPtr.Zero);
                if (said != unchecked((int)0x800007D2) || size <= 0) return all;   // no program uses the graphics card
                IntPtr data = Marshal.AllocHGlobal(size += 4096);
                try {
                    said = PdhGetFormattedCounterArrayW(counter, 0x200, ref size, ref count, data);
                    if (said == unchecked((int)0x800007D2)) continue;
                    if (said != 0) return all;
                    for (int i = 0; i < count; i++) {
                        IntPtr p = new IntPtr(data.ToInt64() + i * 24L);
                        int state = Marshal.ReadInt32(p, 8);
                        if (state != 0 && state != 1) continue;
                        all.Add(new KeyValuePair<string, double>(Marshal.PtrToStringUni(Marshal.ReadIntPtr(p, 0)), BitConverter.Int64BitsToDouble(Marshal.ReadInt64(p, 16))));
                    }
                    return all;
                } finally { Marshal.FreeHGlobal(data); }
            }
            return all;
        }

        // Names are like pid_1234_luid_0x0_0xB2F1_phys_0_eng_0_engtype_3D. Parts of the same kind count together.
        public static Dictionary<int, double[]> Sum(IEnumerable<KeyValuePair<string, double>> loads, IEnumerable<KeyValuePair<string, double>> memories) {
            var kinds = new Dictionary<string, double>(); var use = new Dictionary<int, double[]>();
            foreach (var x in loads) {
                int id, kind = x.Key.IndexOf("engtype_", StringComparison.Ordinal);
                if (kind < 0 || !Pid(x.Key, out id)) continue;
                string key = id + "|" + x.Key.Substring(kind);
                double sum; kinds.TryGetValue(key, out sum); kinds[key] = sum += x.Value;
                double[] u; if (!use.TryGetValue(id, out u)) use[id] = u = new double[2];
                if (sum > u[0]) u[0] = sum;
            }
            foreach (var x in memories) {
                int id; if (!Pid(x.Key, out id)) continue;
                double[] u; if (!use.TryGetValue(id, out u)) use[id] = u = new double[2];
                u[1] += x.Value;
            }
            return use;
        }
        static bool Pid(string name, out int id) {
            id = 0;
            if (!name.StartsWith("pid_", StringComparison.Ordinal)) return false;
            int end = name.IndexOf('_', 4);
            return end > 4 && int.TryParse(name.Substring(4, end - 4), NumberStyles.None, CultureInfo.InvariantCulture, out id);
        }

        // ---- Open connections by process id ----
        // Kind 5 lists every connection with its process. State 5 is an open connection.
        static void Add(Dictionary<int, int> count, int family, int row, int state, int owner) {
            int size = 0;
            GetExtendedTcpTable(IntPtr.Zero, ref size, false, family, 5, 0);
            IntPtr p = Marshal.AllocHGlobal(size += 4096);
            try {
                if (GetExtendedTcpTable(p, ref size, false, family, 5, 0) != 0) return;
                int n = Marshal.ReadInt32(p);
                for (int i = 0; i < n; i++) {
                    int at = 4 + i * row;
                    if (Marshal.ReadInt32(p, at + state) != 5) continue;
                    int id = Marshal.ReadInt32(p, at + owner), old;
                    count.TryGetValue(id, out old); count[id] = old + 1;
                }
            } finally { Marshal.FreeHGlobal(p); }
        }
        public static Dictionary<int, int> Connections() { var c = new Dictionary<int, int>(); Add(c, 2, 24, 0, 20); Add(c, 23, 56, 48, 52); return c; }

        // ---- The answer ----
        static Dictionary<string, long[]> before;   // by program and start: processor time and bytes at the last look
        static System.Diagnostics.Stopwatch since;
        static string Key(Proc p) { return p.Id + "-" + p.Created; }
        static void Remember(List<Proc> all) { before = new Dictionary<string, long[]>(all.Count); foreach (var p in all) before[Key(p)] = new[] { p.Cpu, p.Io }; since = System.Diagnostics.Stopwatch.StartNew(); }

        // The first of two looks, when the last one is too long ago. Called before Gpu, so that both waits are one.
        public static void Look() { if (before == null || since.Elapsed.TotalSeconds > 30) Remember(Snapshot()); }

        // Everything about the running programs as text for the phone. Loads are the average since the last look; after a break
        // it looks twice, a quarter of a second apart. gpu and open may be missing.
        public static string Programs(string windowsParts, ICollection<string> watched, ICollection<string> paused, Dictionary<int, double[]> gpu, Dictionary<int, int> open, int self, int cores) {
            Look();
            if (since.ElapsedMilliseconds < 200) System.Threading.Thread.Sleep(250);
            var all = Snapshot();
            double seconds = since.Elapsed.TotalSeconds; var old = before;
            Remember(all);
            var alive = new Dictionary<string, string>(all.Count);
            foreach (var p in all) { string k = Key(p), f; if (!files.TryGetValue(k, out f)) f = p.Id > 4 ? WorkFile(CommandLine(p.Id)) : ""; alive[k] = f; }
            files = alive;
            return Write(all, old, seconds, DateTime.UtcNow.ToFileTimeUtc(), files, windowsParts, watched, paused, gpu, open, self, cores);
        }

        public static string Write(List<Proc> all, Dictionary<string, long[]> old, double seconds, long now, Dictionary<string, string> work, string windowsParts,
            ICollection<string> watched, ICollection<string> paused, Dictionary<int, double[]> gpu, Dictionary<int, int> open, int self, int cores) {
            var part = new Regex(windowsParts, RegexOptions.IgnoreCase);
            var names = new Dictionary<int, string>(all.Count);
            foreach (var p in all) names[p.Id] = p.Id == 0 ? "System Idle Process" : p.Name;
            var to = new StringBuilder(all.Count * 260);
            to.Append('[');
            foreach (var p in all) {
                if (p.Id == 0) continue;
                long[] was; old.TryGetValue(Key(p), out was);
                double took = seconds;
                // A program that started since then: all of its time is new.
                if (was == null) { was = new long[2]; took = Math.Min(seconds, (now - p.Created) / 1e7); }
                took = Math.Max(took, 0.05);
                double cpu = Math.Max(0, Math.Min(100, (p.Cpu - was[0]) / 1e5 / took / cores));
                long start = p.Created > 0 ? (p.Created - 116444736000000000L) / 10000 : 0;
                string id = p.Id + "-" + start, parent, file; double[] use = null; int links = 0;
                if (!names.TryGetValue(p.Parent, out parent)) parent = "";
                if (!work.TryGetValue(Key(p), out file)) file = "";
                if (gpu != null) gpu.TryGetValue(p.Id, out use);
                if (open != null) open.TryGetValue(p.Id, out links);
                if (to.Length > 1) to.Append(',');
                to.Append("{\"pid\":").Append(p.Id).Append(",\"name\":"); Text(to, p.Name);
                to.Append(",\"start\":").Append(start).Append(",\"ppid\":").Append(p.Parent).Append(",\"parent\":"); Text(to, parent);
                to.Append(",\"file\":"); Text(to, file);
                to.Append(",\"cpu\":").Append(Number(cpu)).Append(",\"mem\":").Append(p.Memory).Append(",\"threads\":").Append(p.Threads);
                to.Append(",\"io\":").Append((long)Math.Max(0, (p.Io - was[1]) / took)).Append(",\"up\":").Append(p.Created > 0 ? Math.Max(0, (now - p.Created) / 10000000) : 0);
                to.Append(",\"gpu\":").Append(Number(use == null ? 0 : Math.Min(100, use[0]))).Append(",\"vram\":").Append(use == null ? 0 : (long)use[1]);
                to.Append(",\"conn\":"); if (open == null) to.Append("null"); else to.Append(links);
                Flag(to, "low", p.Priority == 6); Flag(to, "self", p.Id == self); Flag(to, "win", part.IsMatch(p.Name) && !p.Name.Equals("powershell", StringComparison.OrdinalIgnoreCase));
                Flag(to, "watched", watched.Contains(id)); Flag(to, "paused", paused.Contains(id));
                to.Append('}');
            }
            return to.Append(']').ToString();
        }

        static string Number(double v) { return Math.Round(v, 1).ToString("0.0", CultureInfo.InvariantCulture); }
        static void Flag(StringBuilder to, string name, bool on) { to.Append(",\"").Append(name).Append("\":").Append(on ? "true" : "false"); }
        static void Text(StringBuilder to, string s) {
            to.Append('"');
            foreach (char c in s) {
                if (c == '"' || c == '\\') to.Append('\\').Append(c);
                else if (c < ' ' || c == '<' || c == '>' || c == '&' || c == '\'' || c > '~') to.Append("\\u").Append(((int)c).ToString("x4"));
                else to.Append(c);
            }
            to.Append('"');
        }

        // The helper's own private memory in bytes, as Task Manager shows it. 0 when unknown.
        public static long Memory(int self) { foreach (var p in Snapshot()) if (p.Id == self) return p.Memory; return 0; }
    }
}
