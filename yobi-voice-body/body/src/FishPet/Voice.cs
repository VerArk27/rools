using System;
using System.Collections.Generic;
using System.IO;
using System.Windows.Media;

namespace FishPet;

// 她的嗓子：整句先按说话节奏合成一段哔哔啵啵（每个字一个音节，算法照 hakihakii.github.io/bibibobo，MIT），
// 再交给一个 MediaPlayer 一次播完。这样不会一个字一个播放器、不会越拖越晚，蓝牙耳机上也出声。
internal static class Voice
{
    private const int Rate = 44100;
    private const double Formant = 1.05, MaxDur = 0.30, Hold = 2.0, Chirp = 0.6, Step = 0.13, Gain = 0.16;
    private const double Dots = 0.25, Pause = 0.12;
    private const string Stops = "，。！？、,!?;；：:~～—";
    private static readonly int[] Scale = { 71, 74, 76, 78, 79 };
    private static readonly int[][] Vowels = { new[] { 800, 1200 }, new[] { 400, 2200 }, new[] { 350, 800 }, new[] { 600, 1700 }, new[] { 300, 2600 } };
    // 常用字的声调（1 平 2 升 3 降升 4 降 5 轻声），每两个字符一个字一个调；表外的字按字自己算一个。
    private const string ToneTable =
        "的5一1是4不4了5在4人2和2有3我3他1这4个5们5中1来2上4大4为4国2地4到4以3说1时2要4就4出1会4可3也3你3对4生1能2而2子3那4得2于2着5下4自4之1年2过4发1后4作4里3用4道4行2所3然2家1种3事4成2方1多1经1么5去4法3学2如2都1同2现4当1没2动4面4从2起3看4定4天1分1还2进4好3小3部4其2些1主3样4理3心1她1本3前2开1但4因1只3想3实2日4军1者3意4无2力4它1与3长2把3机1十2民2第4公1此3已3工1使3情2明2性4知1全2三1又4关1点3正4业4外4将1两3高1间1由2问4很3最4重4并4手3应4战4向4头2文2体3政4美3相1见4被4利4什2二4等3产3或4新1己3制4身1果3加1西1期1打3别2真1话4让4啊5吧5呢5吗5呀5哈1嘿1嗯5哦2喂4爱4快4慢4很3好3知1道4来2的5时2候4说1话4声1音1字4调2不4清1楚3怪4真1丰1富4一1点3儿2试4试4连2不4连2响3个5停2下4在4哪3里3想3要4看4见4听1到4大4家1都1会4觉2得2不4错4妈1麻2马3骂4";

    private static readonly Dictionary<char, int> Tones = BuildTones();

    private static Dictionary<char, int> BuildTones()
    {
        var map = new Dictionary<char, int>();
        for (var i = 0; i + 1 < ToneTable.Length; i += 2) map[ToneTable[i]] = ToneTable[i + 1] - '0';
        return map;
    }

    private static int ToneOf(char c)
    {
        if (Tones.TryGetValue(c, out var tone)) return tone;
        return 1 + Hash(c.ToString()) % 4;
    }
    private static readonly Dictionary<int, string> files = new();
    private static readonly object gate = new();
    private static MediaPlayer? player;
    private static string? dir;
    private static bool broken;

    // blip = 哔哔啵啵、speech = 系统语音正常说话、off = 不出声。
    internal static string Mode { get; set; } = "blip";
    // 嗓子是否还在播（气泡要等它说完再收）
    internal static bool IsPlaying { get; private set; }
    // 声音调整装置（托盘里改）：音高偏移（半音）、音色（0 脆亮 … 1 圆润）、音量。
    internal static double Pitch { get; set; }
    internal static double Color { get; set; } = 0.5;
    internal static double Volume { get; set; } = 0.7;

    // 一句话：哔哔啵啵按字符间隔合成好整段播出去；正常说话让系统语音（SAPI）合成一段 wav 再播。
    internal static void Speak(string plain, double charactersPerSecond)
    {
        if (Mode == "off" || broken || string.IsNullOrWhiteSpace(plain)) return;
        try
        {
            // 正常说话要跑 tts.ps1，碰上在线合成要一两秒；放到后台线程做，
            // 不然界面会卡一下（2026-11-19 修）。
            if (Mode == "speech")
            {

                System.Threading.Tasks.Task.Run(() =>
                {
                    try
                    {
                        var made = SpeechFile(plain);
                        if (made == null) return;
                        var app = System.Windows.Application.Current;
                        if (app == null) { PlayFile(made); return; }
                        app.Dispatcher.BeginInvoke(new Action(() => PlayFile(made)));
                    }
                    catch (Exception ex) { Debug("speech failed " + ex.Message); }
                });
                return;
            }
            var path = FileFor(plain, charactersPerSecond);
            if (path == null) return;
            PlayFile(path);
        }
        catch (Exception ex) { broken = true; Debug("play failed " + ex.Message); }
    }

    private static void PlayFile(string path)
    {
        lock (gate)
        {
            player ??= NewPlayer();
            var current = player;
            // 换段之前先静音：MediaPlayer 换源的一瞬间会把上一段的开头带出来，
            // 切到正常说话时听起来就是先「哔」一下（2026-11-19 修）。
            current.Volume = 0;
            current.Stop();
            IsPlaying = true;
            current.Open(new Uri(path));
            try { current.Play(); } catch { }
        }
    }

    internal static void Stop()
    {
        lock (gate)
        {
            try { player?.Stop(); } catch { }
            IsPlaying = false;
        }
    }

    // 跨进程稳定的 32 位哈希（FNV-1a）：string.GetHashCode 每次启动都不一样，
    // 用它做缓存名等于永远不命中，重启后连同一句都要重新合成（2026-11-19 修）。
    private static uint StableKey(string text)
    {
        uint hash = 2166136261u;
        foreach (var b in System.Text.Encoding.UTF8.GetBytes(text))
        {
            hash ^= b;
            hash *= 16777619u;
        }
        return hash;
    }

    // 调音一变，缓存就得跟着作废：把嗓子的参数一起掺进缓存名（2026-11-19）
    private static string TuningSignature()
    {
        try
        {
            // 嗓音目录：环境变量优先，否则用 install-body.ps1 安装时写进来的路径（与 tts.ps1 / FishTray 同一约定）
            var ttsRoot = Environment.GetEnvironmentVariable("YOBI_TTS_ROOT") ?? @"__YOBI_TTS_ROOT__";
            var config = Path.Combine(ttsRoot, "config.json");
            var tuning = File.Exists(config) ? File.ReadAllText(config) : "";
            return "|" + Mode + "|" + StableKey(tuning).ToString("X8");
        }
        catch { return "|" + Mode; }
    }

    private static string? CachedSpeechPath(string plain)
    {
        try
        {
            dir ??= Path.Combine(Places.Cache, "voice");
            var path = Path.Combine(dir, "say-" + StableKey(plain + TuningSignature()).ToString("X8") + ".wav");
            return File.Exists(path) && new FileInfo(path).Length > 1000 ? path : null;
        }
        catch { return null; }
    }

    private static MediaPlayer NewPlayer()
    {
        var made = new MediaPlayer { Volume = 0 };
        // 打开就播，别等 MediaOpened：那条事件经常比实际出声晚半秒，
        // 小剧场的字已经在屏幕上走了，声音才跟上来（2026-11-19 修）。
        // 开头 120 毫秒先静音，盖掉换源那点杂音，之后再把音量推回去。
        made.MediaOpened += (_, _) => UnmuteSoon(made);
        made.MediaFailed += (_, _) => { IsPlaying = false; Debug("media failed"); };
        made.MediaEnded += (_, _) => IsPlaying = false;
        return made;
    }

    private static readonly System.Windows.Threading.DispatcherTimer unmute = MakeUnmuteTimer();
    private static System.Windows.Threading.DispatcherTimer MakeUnmuteTimer()
    {
        var timer = new System.Windows.Threading.DispatcherTimer { Interval = TimeSpan.FromMilliseconds(120) };
        timer.Tick += (_, _) =>
        {
            timer.Stop();
            try { if (unmuteTarget is { } target) target.Volume = Math.Clamp(Volume, 0.05, 1); } catch { }
        };
        return timer;
    }
    private static MediaPlayer? unmuteTarget;

    private static void UnmuteSoon(MediaPlayer made)
    {
        try
        {
            unmuteTarget = made;
            unmute.Stop();
            unmute.Start();
        }
        catch { }
    }

    // 正常说话：用系统自带的中文语音（SAPI），交给插件目录里的 tts.ps1 合成成一段 wav。
    private static string? SpeechFile(string plain)
    {
        dir ??= Path.Combine(Places.Cache, "voice");
        Directory.CreateDirectory(dir);
        var path = Path.Combine(dir, "say-" + StableKey(plain + TuningSignature()).ToString("X8") + ".wav");
        if (File.Exists(path) && new FileInfo(path).Length > 1000) return path;
        try
        {
            var script = Path.Combine(Places.Root, "tts.ps1");
            if (!File.Exists(script)) { Debug("no tts.ps1"); return null; }
            var text = path + ".txt";
            File.WriteAllText(text, plain, new System.Text.UTF8Encoding(false));
            var start = new System.Diagnostics.ProcessStartInfo("powershell.exe")
            {
                UseShellExecute = false, CreateNoWindow = true,
                RedirectStandardOutput = true, RedirectStandardError = true,
            };
            foreach (var argument in new[] { "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", script, "-TextPath", text, "-WavPath", path })
                start.ArgumentList.Add(argument);
            using var process = System.Diagnostics.Process.Start(start);
            if (process == null) return null;
            var error = process.StandardError.ReadToEnd();
            process.WaitForExit(45000);
            if (process.ExitCode != 0) { Debug("tts exit " + process.ExitCode + " " + error); return null; }
            return File.Exists(path) && new FileInfo(path).Length > 1000 ? path : null;
        }
        catch (Exception ex) { Debug("speech failed " + ex.Message); return null; }
    }

    private static string? FileFor(string plain, double charactersPerSecond)    {
        var key = (int)StableKey(plain + "|" + charactersPerSecond.ToString("0.##"));
        if (files.TryGetValue(key, out var known)) return known;
        dir ??= Path.Combine(Places.Cache, "voice");
        Directory.CreateDirectory(dir);
        var path = Path.Combine(dir, "line-" + key.ToString("X8") + ".wav");
        if (!File.Exists(path)) WriteWav(path, SynthLine(plain, charactersPerSecond));
        files[key] = path;
        return path;
    }

    // 按气泡出字的节奏排时间轴：普通字 1/速度，标点、省略号各自的停顿照 Line 的规矩。
    private static short[] SynthLine(string plain, double charactersPerSecond)
    {
        var perCharacter = 1.0 / charactersPerSecond;
        var spans = new List<(int Start, double Seconds, char Letter)>();
        double at = 0.02;
        foreach (var ch in plain)
        {
            var stop = Stops.Contains(ch);
            var dots = ch is '…' or '⋯' or '.';
            if (!char.IsWhiteSpace(ch) && !stop && !dots) spans.Add(((int)(at * Rate), perCharacter, ch));
            at += char.IsWhiteSpace(ch) ? 0 : dots ? Dots : stop ? Pause : perCharacter;
        }
        var total = (int)((at + 0.5) * Rate);
        var output = new short[total];
        foreach (var (start, seconds, letter) in spans)
        {
            var mono = Synth(seconds, letter);
            for (var i = 0; i < mono.Length && start + i < output.Length; i++)
                output[start + i] = (short)Math.Clamp(output[start + i] + mono[i], short.MinValue, short.MaxValue);
        }
        return output;
    }

    private static void Debug(string line)
    {
        try { File.AppendAllText(Path.Combine(Places.Root, "voice.log"), DateTime.Now.ToString("HH:mm:ss ") + line + Environment.NewLine); }
        catch { }
    }

    private static int Hash(string s)
    {
        var v = 7;
        foreach (var ch in s) v = (v * 31 + ch) % 9973;
        return v;
    }

    private static double Mtof(double m) => 440 * Math.Pow(2, (m - 69) / 12);

    // 一个音节的长度跟这个字在句子里占的时间有关，但不超过 MaxDur；音高按这个字的声调走。
    private static short[] Synth(double span, char letter)
    {
        var dur = Math.Min(Math.Min(Step * Hold, MaxDur), Math.Max(0.12, span * 0.45));
        var count = (int)(dur * Rate);
        var output = new short[count];
        var seed = Hash(letter.ToString());
        var vowel = Vowels[seed % Vowels.Length];
        var pitch = Scale[seed % Scale.Length];
        var tone = ToneOf(letter);
        var style = seed % 5;
        // 音色：托盘的「音色」滑杆为主，每个字再按自己的风格稍微偏一点，整句不至于一个模子。
        var tri = Math.Clamp(Color + (style switch { 0 => -0.25, 1 => -0.05, 2 => 0.15, 3 => 0.35, _ => 0.0 }), 0, 1);
        var vibrato = style == 3 ? 0.018 : 0.0;
        var vibratoRate = 4.5 + seed % 4;
        var formantShift = 0.9 + (seed % 5) * 0.05;
        var osc = new Osc(Rate);
        var f1 = new Bandpass(Rate);
        var f2 = new Bandpass(Rate);
        for (var i = 0; i < count; i++)
        {
            var x = i / (double)Rate;
            var progress = x / dur;
            // 四声的音高走向：平、升、降升、降；轻声轻轻一挑。
            var contour = tone switch
            {
                1 => 1.10,
                2 => 0.90 + 0.26 * progress,
                3 => 0.94 - 0.12 * Math.Sin(Math.PI * progress) + 0.22 * progress * progress,
                4 => 1.16 - 0.32 * progress,
                _ => 0.98 + 0.05 * Math.Sin(Math.PI * progress),
            };
            var f = Mtof(pitch + Pitch + Chirp * Math.Exp(-x * 20)) * contour * (1 + vibrato * Math.Sin(2 * Math.PI * vibratoRate * x));
            var s = osc.Next(f, tri);
            var env = Math.Min(1, x / 0.03) * Math.Min(1, Math.Max(0, (dur - x) / 0.09));
            var value = Math.Tanh((f1.Next(s, vowel[0] * Formant * formantShift, 2.2) + 0.7 * f2.Next(s, vowel[1] * Formant * formantShift, 2.8)) * env * Gain * 2.4);
            output[i] = (short)Math.Clamp((int)Math.Round(value * 32767), -32767, 32767);
        }
        return output;
    }

    private static void WriteWav(string path, short[] samples)
    {
        using var stream = new FileStream(path, FileMode.Create, FileAccess.Write);
        using var writer = new BinaryWriter(stream);
        var bytes = samples.Length * 2;
        writer.Write("RIFF"u8.ToArray()); writer.Write(36 + bytes); writer.Write("WAVE"u8.ToArray());
        writer.Write("fmt "u8.ToArray()); writer.Write(16); writer.Write((short)1); writer.Write((short)1);
        writer.Write(Rate); writer.Write(Rate * 2); writer.Write((short)2); writer.Write((short)16);
        writer.Write("data"u8.ToArray()); writer.Write(bytes);
        foreach (var sample in samples) writer.Write(sample);
    }

    // 锯齿波和三角波按比例混，带一点抗锯齿的边；比例换了就是另一种音色。
    private sealed class Osc
    {
        private readonly double level;
        private double phase;
        internal Osc(int rate) => level = rate;
        internal double Next(double f, double tri)
        {
            var dt = f / level;
            phase += dt;
            if (phase >= 1) phase -= 1;
            var v = 2 * phase - 1;
            if (phase < dt) { var t = phase / dt; v -= t + t - t * t - 1; }
            else if (phase > 1 - dt) { var t = (phase - 1) / dt; v -= t * t + t + t + 1; }
            if (tri <= 0) return v;
            var triangle = 4 * Math.Abs(phase - 0.5) - 1;
            return v * (1 - tri) + triangle * tri;
        }
    }

    // 两个一组的带通，做共振峰。
    private sealed class Bandpass
    {
        private readonly double level;
        private double low, band;
        internal Bandpass(int rate) => level = rate;
        internal double Next(double x, double fc, double q)
        {
            var f = 2 * Math.Sin(Math.PI * Math.Min(fc, level / 6) / level);
            var high = x - low - band / q;
            band += f * high;
            low += f * band;
            return band;
        }
    }
}
