// VHRAccessSpeech - speech and tone server for VHRAccess (Victory Heat Rally accessibility mod)
// Commands on stdin (one per line), replies on stdout:
//   S|flags|lang|base64utf8   speak (flags: i = interrupt, q = queue)
//   X                         stop speech
//   C|key|value[|value2]      rate (-10..10), volume (0..100), output (sapi|onecore|sr), voice|lang|name
//   B|freq|dur|pan|vol|wave|endfreq|delay   tone (wave 0 sine,1 triangle,2 square,3 noise)
//   L|text                    log line
//   Q                         quit
// Replies: R|n (ready, n voices), D1/D0 (speech starts/ends), E|output|name (active output), V (voices file written)
using System;
using System.Collections;
using System.Collections.Generic;
using System.IO;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;

namespace VHRAccessSpeech
{
    static class Log
    {
        static StreamWriter w;
        static readonly object lk = new object();
        public static void Open(string path)
        {
            try { w = new StreamWriter(path, false, new UTF8Encoding(false)); w.AutoFlush = true; } catch { }
        }
        public static void Write(string s)
        {
            lock (lk) { try { if (w != null) w.WriteLine(DateTime.Now.ToString("HH:mm:ss.fff") + " " + s); } catch { } }
        }
    }

    // ---------------------------------------------------------------- tone mixer (waveOut)
    class Mixer
    {
        const int Rate = 44100;
        const int Frames = 1024;
        const int NBuf = 4;
        [StructLayout(LayoutKind.Sequential)]
        struct WAVEFORMATEX { public ushort wFormatTag, nChannels; public uint nSamplesPerSec, nAvgBytesPerSec; public ushort nBlockAlign, wBitsPerSample, cbSize; }
        [StructLayout(LayoutKind.Sequential)]
        struct WAVEHDR { public IntPtr lpData; public uint dwBufferLength, dwBytesRecorded; public IntPtr dwUser; public uint dwFlags, dwLoops; public IntPtr lpNext, reserved; }
        [DllImport("winmm.dll")] static extern int waveOutOpen(out IntPtr h, int dev, ref WAVEFORMATEX f, IntPtr cb, IntPtr inst, int flags);
        [DllImport("winmm.dll")] static extern int waveOutPrepareHeader(IntPtr h, IntPtr hdr, int size);
        [DllImport("winmm.dll")] static extern int waveOutWrite(IntPtr h, IntPtr hdr, int size);
        [DllImport("winmm.dll")] static extern int waveOutReset(IntPtr h);
        [DllImport("winmm.dll")] static extern int waveOutClose(IntPtr h);

        class Voice { public double f0, f1, dur, pan, vol, t, delay; public int wave; public double phase; public uint rnd = 12345; }
        class Pcm { public short[] data; public double pos; public double step; public double vol; public long gen; }

        readonly List<Voice> voices = new List<Voice>();
        readonly LinkedList<Pcm> speech = new LinkedList<Pcm>();
        readonly object lk = new object();
        IntPtr hwo;
        IntPtr[] hdrs = new IntPtr[NBuf];
        IntPtr[] bufs = new IntPtr[NBuf];
        Thread th;
        volatile bool running;
        public double ToneVolume = 1.0;
        public double SpeechVolume = 1.0;
        public bool SpeechActive { get { lock (lk) return speech.Count > 0; } }

        public bool Start()
        {
            var f = new WAVEFORMATEX { wFormatTag = 1, nChannels = 2, nSamplesPerSec = Rate, wBitsPerSample = 16, nBlockAlign = 4, nAvgBytesPerSec = Rate * 4 };
            int r;
            try { r = waveOutOpen(out hwo, -1, ref f, IntPtr.Zero, IntPtr.Zero, 0); } catch (Exception e) { Log.Write("waveOut: " + e.Message); return false; }
            if (r != 0) { Log.Write("waveOutOpen Fehler " + r); return false; }
            int hs = Marshal.SizeOf(typeof(WAVEHDR));
            for (int i = 0; i < NBuf; i++)
            {
                bufs[i] = Marshal.AllocHGlobal(Frames * 4);
                hdrs[i] = Marshal.AllocHGlobal(hs);
                var h = new WAVEHDR { lpData = bufs[i], dwBufferLength = Frames * 4 };
                Marshal.StructureToPtr(h, hdrs[i], false);
                waveOutPrepareHeader(hwo, hdrs[i], hs);
                // mark as done so the loop fills it
                h = (WAVEHDR)Marshal.PtrToStructure(hdrs[i], typeof(WAVEHDR));
                h.dwFlags |= 1; // WHDR_DONE
                Marshal.StructureToPtr(h, hdrs[i], false);
            }
            running = true;
            th = new Thread(Loop) { IsBackground = true, Priority = ThreadPriority.AboveNormal };
            th.Start();
            return true;
        }

        public void Tone(double f0, double dur, double pan, double vol, int wave, double f1, double delay)
        {
            if (dur <= 0) return;
            lock (lk)
            {
                if (voices.Count > 48) voices.RemoveAt(0);
                voices.Add(new Voice { f0 = f0, f1 = f1 > 0 ? f1 : f0, dur = dur / 1000.0, pan = Math.Max(-1, Math.Min(1, pan)), vol = Math.Max(0, vol), wave = wave, delay = delay / 1000.0 });
            }
        }

        public void AddSpeech(short[] mono, int rate, long gen)
        {
            lock (lk) speech.AddLast(new Pcm { data = mono, pos = 0, step = rate / (double)Rate, vol = 1, gen = gen });
        }
        public void StopSpeech() { lock (lk) speech.Clear(); }

        void Loop()
        {
            int hs = Marshal.SizeOf(typeof(WAVEHDR));
            var mix = new float[Frames * 2];
            var outb = new short[Frames * 2];
            while (running)
            {
                bool wrote = false;
                for (int i = 0; i < NBuf; i++)
                {
                    var h = (WAVEHDR)Marshal.PtrToStructure(hdrs[i], typeof(WAVEHDR));
                    if ((h.dwFlags & 1) == 0) continue;
                    Fill(mix);
                    for (int k = 0; k < mix.Length; k++)
                    {
                        float v = mix[k];
                        if (v > 1) v = 1; else if (v < -1) v = -1;
                        outb[k] = (short)(v * 32000);
                    }
                    Marshal.Copy(outb, 0, bufs[i], outb.Length);
                    h.dwFlags &= ~1u;
                    Marshal.StructureToPtr(h, hdrs[i], false);
                    waveOutWrite(hwo, hdrs[i], hs);
                    wrote = true;
                }
                if (!wrote) Thread.Sleep(3);
            }
        }

        void Fill(float[] mix)
        {
            Array.Clear(mix, 0, mix.Length);
            double dt = 1.0 / Rate;
            lock (lk)
            {
                for (int vi = voices.Count - 1; vi >= 0; vi--)
                {
                    var v = voices[vi];
                    // equal-power pan, pushed outwards (StrongPan)
                    double p = v.pan;
                    double sp = Math.Sign(p) * Math.Pow(Math.Abs(p), 0.6);
                    double gl = Math.Cos((sp + 1) * Math.PI / 4), gr = Math.Sin((sp + 1) * Math.PI / 4);
                    double amp = v.vol * ToneVolume * 0.35;
                    for (int n = 0; n < Frames; n++)
                    {
                        if (v.delay > 0) { v.delay -= dt; continue; }
                        if (v.t >= v.dur) break;
                        double prog = v.t / v.dur;
                        double f = v.f0 + (v.f1 - v.f0) * prog;
                        v.phase += f * dt; if (v.phase > 1) v.phase -= Math.Floor(v.phase);
                        double s;
                        switch (v.wave)
                        {
                            case 1: s = 4 * Math.Abs(v.phase - 0.5) - 1; break;
                            case 2: s = v.phase < 0.5 ? 0.6 : -0.6; break;
                            case 3: v.rnd = v.rnd * 1664525 + 1013904223; s = ((v.rnd >> 8) / 8388608.0 - 1) * 0.7; break;
                            default: s = Math.Sin(v.phase * 2 * Math.PI); break;
                        }
                        // envelope: 4 ms attack, 15 ms release
                        double env = 1;
                        double att = Math.Min(0.004, v.dur / 4), rel = Math.Min(0.015, v.dur / 3);
                        if (v.t < att) env = v.t / att; else if (v.dur - v.t < rel) env = (v.dur - v.t) / rel;
                        double o = s * env * amp;
                        mix[2 * n] += (float)(o * gl);
                        mix[2 * n + 1] += (float)(o * gr);
                        v.t += dt;
                    }
                    if (v.delay <= 0 && v.t >= v.dur) voices.RemoveAt(vi);
                }
                int idx = 0;
                while (speech.Count > 0 && idx < Frames)
                {
                    var pc = speech.First.Value;
                    double g = SpeechVolume * 0.9;
                    while (idx < Frames && pc.pos < pc.data.Length - 1)
                    {
                        int i0 = (int)pc.pos; double fr = pc.pos - i0;
                        double s = (pc.data[i0] * (1 - fr) + pc.data[i0 + 1] * fr) / 32768.0 * g;
                        mix[2 * idx] += (float)s; mix[2 * idx + 1] += (float)s;
                        idx++; pc.pos += pc.step;
                    }
                    if (pc.pos >= pc.data.Length - 1) speech.RemoveFirst();
                }
            }
        }

        public void Stop()
        {
            running = false;
            try { waveOutReset(hwo); waveOutClose(hwo); } catch { }
        }
    }

    // ---------------------------------------------------------------- outputs
    interface IOutput
    {
        string Name { get; }
        void Speak(string text, string lang, bool interrupt);
        void Stop();
        bool Speaking { get; }
        void SetRate(int r);
        void SetVolume(int v);
        void SetVoice(string lang, string name);
        string CurrentVoice(string lang);
    }

    static class Langs
    {
        public static string Norm(string l)
        {
            if (string.IsNullOrEmpty(l)) return "en";
            l = l.ToLowerInvariant();
            if (l.StartsWith("de") || l == "ger" || l == "deu") return "de";
            if (l.StartsWith("es") || l == "spa") return "es";
            if (l.StartsWith("fr")) return "fr";
            if (l.StartsWith("ja") || l == "jpn") return "ja";
            if (l.StartsWith("pt") || l == "por") return "pt";
            return "en";
        }
        public static string FromLcid(string hex)
        {
            // SAPI "Language" attribute: hex LCIDs, maybe several separated by ';'
            foreach (var part in (hex ?? "").Split(';'))
            {
                int lcid;
                if (!int.TryParse(part.Trim(), System.Globalization.NumberStyles.HexNumber, null, out lcid)) continue;
                switch (lcid & 0x3FF)
                {
                    case 0x07: return "de";
                    case 0x09: return "en";
                    case 0x0A: return "es";
                    case 0x0C: return "fr";
                    case 0x11: return "ja";
                    case 0x16: return "pt";
                }
                return "xx";
            }
            return "xx";
        }
    }

    class SapiOutput : IOutput
    {
        object voice; Type vt;
        public readonly List<KeyValuePair<string, object>> Tokens = new List<KeyValuePair<string, object>>(); // lang -> token
        public readonly List<string> Names = new List<string>();
        readonly Dictionary<string, string> chosen = new Dictionary<string, string>();
        string curLang = "";
        public string Name { get { return "sapi"; } }
        static object Inv(object o, string name, BindingFlags f, params object[] a)
        {
            return o.GetType().InvokeMember(name, f, null, o, a.Length == 0 ? null : a);
        }
        static string Inner(Exception e) { while (e.InnerException != null) e = e.InnerException; return e.GetType().Name + ": " + e.Message; }
        void AddTokens(object toks, string source)
        {
            int n = 0;
            try { n = (int)Inv(toks, "Count", BindingFlags.GetProperty); } catch (Exception e) { Log.Write("SAPI " + source + ": Count fehlgeschlagen: " + Inner(e)); return; }
            Log.Write("SAPI " + source + ": " + n + " Stimmen");
            for (int i = 0; i < n; i++)
            {
                try
                {
                    object t = null;
                    try { t = Inv(toks, "Item", BindingFlags.InvokeMethod, i); } catch { t = Inv(toks, "Item", BindingFlags.GetProperty, i); }
                    string desc = "";
                    try { desc = (string)Inv(t, "GetDescription", BindingFlags.InvokeMethod, 0); } catch { }
                    if (string.IsNullOrEmpty(desc)) { try { desc = (string)Inv(t, "GetAttribute", BindingFlags.InvokeMethod, "Name"); } catch { } }
                    string la = "";
                    try { la = (string)Inv(t, "GetAttribute", BindingFlags.InvokeMethod, "Language"); } catch { }
                    if (string.IsNullOrEmpty(desc)) desc = "Stimme " + (Names.Count + 1);
                    if (Names.Exists(x => x.EndsWith("|" + desc))) continue;
                    string l = Langs.FromLcid(la);
                    Tokens.Add(new KeyValuePair<string, object>(l, t));
                    Names.Add(l + "|" + desc);
                    Log.Write("SAPI-Stimme: " + desc + " (" + la + " -> " + l + ")");
                }
                catch (Exception e) { Log.Write("SAPI-Stimme " + i + " uebersprungen: " + Inner(e)); }
            }
        }
        public SapiOutput()
        {
            vt = Type.GetTypeFromProgID("SAPI.SpVoice");
            voice = Activator.CreateInstance(vt);
            try { AddTokens(vt.InvokeMember("GetVoices", BindingFlags.InvokeMethod, null, voice, new object[] { "", "" }), "GetVoices"); }
            catch (Exception e) { Log.Write("SAPI GetVoices fehlgeschlagen: " + Inner(e)); }
            if (Tokens.Count == 0)
            {
                // second way: token category of the registry
                try
                {
                    Type ct = Type.GetTypeFromProgID("SAPI.SpObjectTokenCategory");
                    object cat = Activator.CreateInstance(ct);
                    ct.InvokeMember("SetId", BindingFlags.InvokeMethod, null, cat, new object[] { @"HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Speech\Voices", false });
                    AddTokens(ct.InvokeMember("EnumerateTokens", BindingFlags.InvokeMethod, null, cat, new object[] { "", "" }), "Kategorie");
                }
                catch (Exception e) { Log.Write("SAPI Kategorie fehlgeschlagen: " + Inner(e)); }
            }
            if (Tokens.Count == 0) throw new Exception("keine SAPI-Stimmen");
        }
        object Find(string lang)
        {
            string want; chosen.TryGetValue(lang, out want);
            object first = null;
            for (int i = 0; i < Tokens.Count; i++)
            {
                if (Tokens[i].Key != lang) continue;
                string nm = Names[i].Substring(3);
                if (want != null && nm == want) return Tokens[i].Value;
                if (first == null) first = Tokens[i].Value;
            }
            return first;
        }
        public string CurrentVoice(string lang)
        {
            string want; if (chosen.TryGetValue(lang, out want)) return want;
            for (int i = 0; i < Tokens.Count; i++) if (Tokens[i].Key == lang) return Names[i].Substring(3);
            return "";
        }
        void Use(string lang)
        {
            if (lang == curLang) return;
            object t = Find(lang);
            if (t == null) { Log.Write("Keine SAPI-Stimme fuer " + lang); return; }
            vt.InvokeMember("Voice", BindingFlags.SetProperty, null, voice, new object[] { t });
            curLang = lang;
        }
        public void Speak(string text, string lang, bool interrupt)
        {
            if (interrupt) Stop();
            Use(lang);
            vt.InvokeMember("Speak", BindingFlags.InvokeMethod, null, voice, new object[] { text, 1 | 16 }); // async | not xml
        }
        public void Stop()
        {
            try { vt.InvokeMember("Speak", BindingFlags.InvokeMethod, null, voice, new object[] { "", 1 | 2 }); } catch { }
        }
        public bool Speaking
        {
            get
            {
                try
                {
                    object st = vt.InvokeMember("Status", BindingFlags.GetProperty, null, voice, null);
                    int rs = (int)st.GetType().InvokeMember("RunningState", BindingFlags.GetProperty, null, st, null);
                    return rs == 2;
                }
                catch { return false; }
            }
        }
        public void SetRate(int r) { vt.InvokeMember("Rate", BindingFlags.SetProperty, null, voice, new object[] { Math.Max(-10, Math.Min(10, r)) }); }
        public void SetVolume(int v) { vt.InvokeMember("Volume", BindingFlags.SetProperty, null, voice, new object[] { Math.Max(0, Math.Min(100, v)) }); }
        public void SetVoice(string lang, string name) { chosen[lang] = name; if (lang == curLang) curLang = ""; }
    }

    class OneCoreOutput : IOutput
    {
        Type synthType, viType;
        object synth;
        MethodInfo asTask, asStream;
        Type streamType;
        public readonly List<KeyValuePair<string, object>> Voices = new List<KeyValuePair<string, object>>();
        public readonly List<string> Names = new List<string>();
        readonly Dictionary<string, string> chosen = new Dictionary<string, string>();
        readonly Mixer mixer;
        long gen;
        double rate = 1.0; double vol = 1.0;
        readonly Queue<KeyValuePair<string, string>> q = new Queue<KeyValuePair<string, string>>();
        readonly object lk = new object();
        readonly AutoResetEvent ev = new AutoResetEvent(false);
        volatile bool busy;
        public string Name { get { return "onecore"; } }
        public OneCoreOutput(Mixer m)
        {
            mixer = m;
            synthType = Type.GetType("Windows.Media.SpeechSynthesis.SpeechSynthesizer, Windows.Media, ContentType=WindowsRuntime", true);
            viType = Type.GetType("Windows.Media.SpeechSynthesis.VoiceInformation, Windows.Media, ContentType=WindowsRuntime", true);
            streamType = Type.GetType("Windows.Media.SpeechSynthesis.SpeechSynthesisStream, Windows.Media, ContentType=WindowsRuntime", true);
            var rt = Assembly.Load("System.Runtime.WindowsRuntime, Version=4.0.0.0, Culture=neutral, PublicKeyToken=b77a5c561934e089");
            var ext = rt.GetType("System.WindowsRuntimeSystemExtensions", true);
            foreach (var mi in ext.GetMethods(BindingFlags.Public | BindingFlags.Static))
            {
                if (mi.Name != "AsTask" || !mi.IsGenericMethodDefinition) continue;
                var ps = mi.GetParameters();
                if (ps.Length == 1 && ps[0].ParameterType.Name.StartsWith("IAsyncOperation`")) { asTask = mi.MakeGenericMethod(streamType); break; }
            }
            var sx = rt.GetType("System.IO.WindowsRuntimeStreamExtensions", true);
            foreach (var mi in sx.GetMethods(BindingFlags.Public | BindingFlags.Static))
                if (mi.Name == "AsStreamForRead" && mi.GetParameters().Length == 1) { asStream = mi; break; }
            if (asTask == null || asStream == null) throw new Exception("WinRT-Hilfsfunktionen fehlen");
            synth = Activator.CreateInstance(synthType);
            var all = (IEnumerable)synthType.GetProperty("AllVoices", BindingFlags.Public | BindingFlags.Static).GetValue(null, null);
            foreach (object vi in all)
            {
                string dn = (string)viType.GetProperty("DisplayName").GetValue(vi, null);
                string lang = (string)viType.GetProperty("Language").GetValue(vi, null);
                string l = Langs.Norm(lang);
                Voices.Add(new KeyValuePair<string, object>(l, vi));
                Names.Add(l + "|" + dn);
                Log.Write("OneCore-Stimme: " + dn + " (" + lang + ")");
            }
            if (Voices.Count == 0) throw new Exception("keine OneCore-Stimmen");
            var t = new Thread(Worker) { IsBackground = true };
            t.Start();
        }
        object Find(string lang)
        {
            string want; chosen.TryGetValue(lang, out want);
            object first = null;
            for (int i = 0; i < Voices.Count; i++)
            {
                if (Voices[i].Key != lang) continue;
                if (want != null && Names[i].Substring(3) == want) return Voices[i].Value;
                if (first == null) first = Voices[i].Value;
            }
            return first;
        }
        public string CurrentVoice(string lang)
        {
            string want; if (chosen.TryGetValue(lang, out want)) return want;
            for (int i = 0; i < Voices.Count; i++) if (Voices[i].Key == lang) return Names[i].Substring(3);
            return "";
        }
        void Worker()
        {
            string curLang = null;
            while (true)
            {
                ev.WaitOne(200);
                while (true)
                {
                    KeyValuePair<string, string> item; long g;
                    lock (lk) { if (q.Count == 0) { busy = false; break; } item = q.Dequeue(); g = gen; busy = true; }
                    try
                    {
                        if (item.Value != curLang)
                        {
                            object vi = Find(item.Value);
                            if (vi != null) synthType.GetProperty("Voice").SetValue(synth, vi, null);
                            curLang = item.Value;
                        }
                        try
                        {
                            object opts = synthType.GetProperty("Options").GetValue(synth, null);
                            var pr = opts.GetType().GetProperty("SpeakingRate"); if (pr != null) pr.SetValue(opts, rate, null);
                            var pv = opts.GetType().GetProperty("AudioVolume"); if (pv != null) pv.SetValue(opts, vol, null);
                        }
                        catch { }
                        object op = synthType.GetMethod("SynthesizeTextToStreamAsync").Invoke(synth, new object[] { item.Key });
                        object task = asTask.Invoke(null, new object[] { op });
                        object stream = task.GetType().GetProperty("Result").GetValue(task, null);
                        var s = (Stream)asStream.Invoke(null, new object[] { stream });
                        var ms = new MemoryStream(); s.CopyTo(ms); s.Dispose();
                        byte[] wav = ms.ToArray();
                        int srate; short[] pcm = ParseWav(wav, out srate);
                        lock (lk) { if (g != gen) continue; }
                        if (pcm != null) mixer.AddSpeech(pcm, srate, g);
                    }
                    catch (Exception e) { Log.Write("OneCore-Fehler: " + (e.InnerException ?? e).Message); }
                }
            }
        }
        static short[] ParseWav(byte[] b, out int rate)
        {
            rate = 22050;
            if (b.Length < 44 || b[0] != 'R') return null;
            int pos = 12; int ch = 1, bits = 16; short[] res = null;
            while (pos + 8 <= b.Length)
            {
                string id = Encoding.ASCII.GetString(b, pos, 4); int len = BitConverter.ToInt32(b, pos + 4);
                if (id == "fmt ") { ch = BitConverter.ToInt16(b, pos + 10); rate = BitConverter.ToInt32(b, pos + 12); bits = BitConverter.ToInt16(b, pos + 22); }
                else if (id == "data")
                {
                    len = Math.Min(len, b.Length - pos - 8);
                    if (bits != 16) return null;
                    int n = len / 2 / ch; res = new short[n];
                    for (int i = 0; i < n; i++) res[i] = BitConverter.ToInt16(b, pos + 8 + i * 2 * ch);
                    break;
                }
                pos += 8 + len + (len & 1);
            }
            return res;
        }
        public void Speak(string text, string lang, bool interrupt)
        {
            if (interrupt) Stop();
            lock (lk) q.Enqueue(new KeyValuePair<string, string>(text, lang));
            ev.Set();
        }
        public void Stop() { lock (lk) { gen++; q.Clear(); } mixer.StopSpeech(); }
        public bool Speaking { get { lock (lk) { if (q.Count > 0 || busy) return true; } return mixer.SpeechActive; } }
        public void SetRate(int r) { rate = Math.Pow(2.0, r / 7.5); if (rate < 0.5) rate = 0.5; if (rate > 6) rate = 6; }
        public void SetVolume(int v) { vol = Math.Max(0, Math.Min(100, v)) / 100.0; }
        public void SetVoice(string lang, string name) { chosen[lang] = name; }
    }

    class ScreenReaderOutput : IOutput
    {
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr FindWindow(string cls, string title);
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern IntPtr LoadLibrary(string p);
        [DllImport("kernel32.dll", CharSet = CharSet.Ansi)] static extern IntPtr GetProcAddress(IntPtr h, string n);
        [UnmanagedFunctionPointer(CallingConvention.StdCall)] delegate int NvdaTest();
        [UnmanagedFunctionPointer(CallingConvention.StdCall, CharSet = CharSet.Unicode)] delegate int NvdaSpeak(string s);
        [UnmanagedFunctionPointer(CallingConvention.StdCall)] delegate int NvdaCancel();
        object jaws; Type jt;
        NvdaTest nvTest; NvdaSpeak nvSpeak; NvdaCancel nvCancel;
        DateTime estEnd = DateTime.MinValue;
        public string Reader = "";
        public string Name { get { return "sr"; } }
        public static bool Available(string dir)
        {
            if (FindWindow("JFWUI2", null) != IntPtr.Zero) return true;
            return File.Exists(Path.Combine(dir, Environment.Is64BitProcess ? "nvdaControllerClient64.dll" : "nvdaControllerClient32.dll"));
        }
        public ScreenReaderOutput(string dir)
        {
            if (FindWindow("JFWUI2", null) != IntPtr.Zero)
            {
                try { jt = Type.GetTypeFromProgID("FreedomSci.JawsApi"); jaws = Activator.CreateInstance(jt); Reader = "JAWS"; } catch (Exception e) { Log.Write("JAWS-API: " + e.Message); }
            }
            if (jaws == null)
            {
                string p = Path.Combine(dir, Environment.Is64BitProcess ? "nvdaControllerClient64.dll" : "nvdaControllerClient32.dll");
                if (File.Exists(p))
                {
                    IntPtr h = LoadLibrary(p);
                    if (h != IntPtr.Zero)
                    {
                        nvTest = (NvdaTest)Marshal.GetDelegateForFunctionPointer(GetProcAddress(h, "nvdaController_testIfRunning"), typeof(NvdaTest));
                        nvSpeak = (NvdaSpeak)Marshal.GetDelegateForFunctionPointer(GetProcAddress(h, "nvdaController_speakText"), typeof(NvdaSpeak));
                        nvCancel = (NvdaCancel)Marshal.GetDelegateForFunctionPointer(GetProcAddress(h, "nvdaController_cancelSpeech"), typeof(NvdaCancel));
                        if (nvTest() == 0) Reader = "NVDA"; else nvSpeak = null;
                    }
                }
            }
            if (Reader == "") throw new Exception("kein Screenreader gefunden");
        }
        public void Speak(string text, string lang, bool interrupt)
        {
            if (jaws != null) jt.InvokeMember("SayString", BindingFlags.InvokeMethod, null, jaws, new object[] { text, interrupt });
            else if (nvSpeak != null) { if (interrupt) nvCancel(); nvSpeak(text); }
            var est = TimeSpan.FromMilliseconds(Math.Min(10000, 250 + 45 * text.Length));
            if (interrupt || estEnd < DateTime.Now) estEnd = DateTime.Now + est; else estEnd += est;
        }
        public void Stop()
        {
            try { if (jaws != null) jt.InvokeMember("StopSpeech", BindingFlags.InvokeMethod, null, jaws, null); else if (nvCancel != null) nvCancel(); } catch { }
            estEnd = DateTime.MinValue;
        }
        public bool Speaking { get { return DateTime.Now < estEnd; } }
        public void SetRate(int r) { }
        public void SetVolume(int v) { }
        public void SetVoice(string lang, string name) { }
        public string CurrentVoice(string lang) { return Reader; }
    }

    // ---------------------------------------------------------------- main
    static class Program
    {
        static IOutput output;
        static SapiOutput sapi;
        static OneCoreOutput onecore;
        static Mixer mixer;
        static string dir;
        static readonly Queue<string> cmds = new Queue<string>();
        static readonly object qlk = new object();
        static TextWriter stdout;
        static int rate = 0, volume = 100;
        static readonly Dictionary<string, string> voiceSapi = new Dictionary<string, string>();
        static readonly Dictionary<string, string> voiceOne = new Dictionary<string, string>();

        static void Reply(string s) { try { stdout.WriteLine(s); stdout.Flush(); } catch { } }

        [STAThread]
        static int Main(string[] args)
        {
            dir = AppDomain.CurrentDomain.BaseDirectory;
            Log.Open(Path.Combine(dir, "VHRAccessSpeech.log"));
            Log.Write("VHRAccessSpeech gestartet, " + (Environment.Is64BitProcess ? "64" : "32") + " Bit, .NET " + Environment.Version);
            stdout = new StreamWriter(Console.OpenStandardOutput(), new UTF8Encoding(false)) { AutoFlush = true };
            var stdin = new StreamReader(Console.OpenStandardInput(), new UTF8Encoding(false));
            var reader = new Thread(() =>
            {
                try { string l; while ((l = stdin.ReadLine()) != null) lock (qlk) cmds.Enqueue(l); } catch { }
                lock (qlk) cmds.Enqueue("Q");
            }) { IsBackground = true };
            reader.Start();

            mixer = new Mixer();
            if (!mixer.Start()) Log.Write("Ton-Mixer nicht verfuegbar");
            try { sapi = new SapiOutput(); } catch (Exception e) { var x = e; while (x.InnerException != null) x = x.InnerException; Log.Write("SAPI nicht verfuegbar: " + x.GetType().Name + ": " + x.Message); }
            try { onecore = new OneCoreOutput(mixer); } catch (Exception e) { Log.Write("OneCore nicht verfuegbar: " + (e.InnerException ?? e).Message); }
            WriteVoices();
            string want = args.Length > 0 ? args[0] : "onecore";
            SelectOutput(want, false);
            int nv = (sapi != null ? sapi.Names.Count : 0) + (onecore != null ? onecore.Names.Count : 0);
            if (nv == 0) Log.Write("ACHTUNG: 0 Stimmen gefunden");
            Reply("R|" + nv);

            bool wasSpeaking = false;
            while (true)
            {
                string c = null;
                lock (qlk) if (cmds.Count > 0) c = cmds.Dequeue();
                if (c == null)
                {
                    bool sp = false;
                    try { sp = output != null && output.Speaking; } catch { }
                    if (sp != wasSpeaking) { wasSpeaking = sp; Reply(sp ? "D1" : "D0"); }
                    Thread.Sleep(10);
                    continue;
                }
                if (c == "Q") break;
                try { Handle(c); } catch (Exception e) { Log.Write("Fehler bei '" + (c.Length > 60 ? c.Substring(0, 60) : c) + "': " + e.Message); }
                if (c.StartsWith("S|") && !wasSpeaking) { wasSpeaking = true; Reply("D1"); }
            }
            try { if (output != null) output.Stop(); } catch { }
            mixer.Stop();
            Log.Write("Beendet");
            return 0;
        }

        static void WriteVoices()
        {
            var sb = new StringBuilder();
            if (sapi != null) foreach (var n in sapi.Names) sb.Append("sapi|" + n + "\n");
            if (onecore != null) foreach (var n in onecore.Names) sb.Append("onecore|" + n + "\n");
            try { File.WriteAllText(Path.Combine(dir, "VHRAccessVoices.txt"), sb.ToString(), new UTF8Encoding(false)); } catch { }
        }

        static void SelectOutput(string want, bool announce)
        {
            IOutput o = null;
            if (output != null) try { output.Stop(); } catch { }
            if (want == "sr")
            {
                try { o = new ScreenReaderOutput(dir); } catch (Exception e) { Log.Write("Screenreader: " + e.Message); }
                if (o == null) want = "onecore";
            }
            if (o == null && want == "onecore" && onecore != null) o = onecore;
            if (o == null && sapi != null) o = sapi;
            if (o == null && onecore != null) o = onecore;
            output = o;
            if (o != null)
            {
                try { o.SetRate(rate); o.SetVolume(volume); } catch { }
                var vs = o == sapi ? voiceSapi : voiceOne;
                foreach (var kv in vs) o.SetVoice(kv.Key, kv.Value);
                string nm = o is ScreenReaderOutput ? ((ScreenReaderOutput)o).Reader : "";
                Log.Write("Ausgabe: " + o.Name + " " + nm);
                Reply("E|" + o.Name + "|" + nm);
            }
            else Reply("E|none|");
        }

        static void Handle(string c)
        {
            string[] p = c.Split('|');
            switch (p[0])
            {
                case "S":
                    {
                        if (output == null || p.Length < 4) return;
                        string text = Encoding.UTF8.GetString(Convert.FromBase64String(p[3]));
                        string lang = Langs.Norm(p[2]);
                        output.Speak(text, lang, p[1].Contains("i"));
                        break;
                    }
                case "X": if (output != null) output.Stop(); break;
                case "B":
                    {
                        var ci = System.Globalization.CultureInfo.InvariantCulture;
                        double f = double.Parse(p[1], ci), d = double.Parse(p[2], ci), pan = double.Parse(p[3], ci), v = double.Parse(p[4], ci);
                        int w = p.Length > 5 ? int.Parse(p[5], ci) : 0;
                        double f1 = p.Length > 6 ? double.Parse(p[6], ci) : 0, del = p.Length > 7 ? double.Parse(p[7], ci) : 0;
                        mixer.Tone(f, d, pan, v, w, f1, del);
                        break;
                    }
                case "C":
                    {
                        var ci = System.Globalization.CultureInfo.InvariantCulture;
                        switch (p[1])
                        {
                            case "rate": rate = int.Parse(p[2], ci); if (output != null) output.SetRate(rate); break;
                            case "volume": volume = int.Parse(p[2], ci); if (output != null) output.SetVolume(volume); mixer.SpeechVolume = 1.0; break;
                            case "tonevol": mixer.ToneVolume = double.Parse(p[2], ci); break;
                            case "output": SelectOutput(p[2], true); break;
                            case "voice":
                                {
                                    // C|voice|sapi|de|Name
                                    var d = p[2] == "sapi" ? voiceSapi : voiceOne;
                                    d[p[3]] = p[4];
                                    if (p[2] == "sapi" && sapi != null) sapi.SetVoice(p[3], p[4]);
                                    if (p[2] == "onecore" && onecore != null) onecore.SetVoice(p[3], p[4]);
                                    break;
                                }
                        }
                        break;
                    }
                case "L": Log.Write("Mod: " + c.Substring(2)); break;
            }
        }
    }
}
