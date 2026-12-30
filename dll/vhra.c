/* VHRAccess.dll - native part of the Victory Heat Rally accessibility mod.
 * Called from the game's GML through external_define/external_call.
 * Speech and tones run in VHRAccessSpeech.exe (child process, commands on stdin).
 * This DLL also does: settings (INI), logs, keyboard/XInput, Core Audio ducking,
 * the spoken mod menu (modal, the game is frozen while it is open), fallback SAPI.
 */
#define WIN32_LEAN_AND_MEAN
#define COBJMACROS
#define CINTERFACE
#include <windows.h>
#include <shellapi.h>
#include <shlobj.h>
#include <xinput.h>
#include <initguid.h>
#include <mmdeviceapi.h>
#include <audiopolicy.h>
#include <sapi.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include "texts.h"

#define EXPORT __declspec(dllexport)
#define VHRA_VERSION "0.1.6"
#define VHRA_VERSION_NUM 0.16
#define MENU_VERSION 3

/* ------------------------------------------------------------------ paths, logging */
static char g_dir[MAX_PATH];      /* folder of this DLL (VHRAccess) */
static char g_datadir[MAX_PATH];  /* writable folder for ini/logs */
static char g_gamedir[MAX_PATH];
static CRITICAL_SECTION g_logcs;
static FILE *g_log;
static int g_inited;

static void ensure_dir(const char *p) { CreateDirectoryA(p, NULL); }

static void logf_(const char *fmt, ...)
{
    if (!g_log) return;
    SYSTEMTIME st; GetLocalTime(&st);
    EnterCriticalSection(&g_logcs);
    fprintf(g_log, "%02d:%02d:%02d.%03d ", st.wHour, st.wMinute, st.wSecond, st.wMilliseconds);
    va_list ap; va_start(ap, fmt); vfprintf(g_log, fmt, ap); va_end(ap);
    fputc('\n', g_log); fflush(g_log);
    LeaveCriticalSection(&g_logcs);
}
#define LOG logf_

static void protokoll(const char *cat, const char *text)
{
    char p[MAX_PATH * 2]; SYSTEMTIME st; GetLocalTime(&st);
    snprintf(p, sizeof p, "%s\\Protokolle", g_datadir); ensure_dir(p);
    snprintf(p, sizeof p, "%s\\Protokolle\\%s_%04d-%02d-%02d.txt", g_datadir, cat, st.wYear, st.wMonth, st.wDay);
    FILE *f = fopen(p, "ab");
    if (!f) return;
    fprintf(f, "%02d:%02d:%02d.%03d %s\r\n", st.wHour, st.wMinute, st.wSecond, st.wMilliseconds, text);
    fclose(f);
}

/* ------------------------------------------------------------------ settings */
enum { T_BOOL, T_INT, T_CHOICE };
typedef struct {
    const char *key; int type; int def, min, max, step;
    int label; int help; const int *choices; int nchoices; int tone; int unit; /* unit: 0 none,1 percent,2 tenth seconds */
    int value; int saved;
} Setting;

static const int ch_modlang[] = { TX_AUTO, TX_GERMAN, TX_ENGLISH };
static const int ch_output[] = { TX_OUT_SAPI, TX_OUT_ONECORE, TX_OUT_SR };
static const int ch_padbtn[] = { TX_BTN_NONE, TX_BTN_VIEW, TX_BTN_LB, TX_BTN_RB, TX_BTN_L3, TX_BTN_R3 };
static const WORD padbtn_mask[] = { 0, XINPUT_GAMEPAD_BACK, XINPUT_GAMEPAD_LEFT_SHOULDER, XINPUT_GAMEPAD_RIGHT_SHOULDER, XINPUT_GAMEPAD_LEFT_THUMB, XINPUT_GAMEPAD_RIGHT_THUMB };

#include "settings.h"   /* defines g_set[] and S_* indices */
#define NSET (int)(sizeof(g_set) / sizeof(g_set[0]))

static int g_first_start;
static int g_controls_shown;           /* controls announcement already heard */
static char g_controls[2048];          /* current text, supplied by the game script */
static int g_ini_menuversion;
static int g_menu_seen;                /* mod menu was saved in this session (other saves keep the old number) */
static char g_voices[2][8][128]; /* [output 0 sapi,1 onecore][lang index] chosen voice name */
static const char *g_langcodes[] = { "de", "en", "es", "fr", "ja", "pt", "xx", "xx" };

static int lang_index(const char *c) { for (int i = 0; i < 6; i++) if (!strncmp(c, g_langcodes[i], 2)) return i; return 1; }

static void ini_path(char *out, size_t n) { snprintf(out, n, "%s\\VHRAccess.ini", g_datadir); }

static void settings_defaults(void) { for (int i = 0; i < NSET; i++) g_set[i].value = g_set[i].def; }

static void settings_load(void)
{
    char p[MAX_PATH * 2]; ini_path(p, sizeof p);
    settings_defaults();
    FILE *f = fopen(p, "rb");
    if (!f) { g_first_start = 1; return; }
    char line[512];
    while (fgets(line, sizeof line, f)) {
        char *e = strchr(line, '='); if (!e) continue; *e = 0; char *v = e + 1;
        v[strcspn(v, "\r\n")] = 0;
        if (!strcmp(line, "MenuVersion")) { g_ini_menuversion = atoi(v); continue; }
        if (!strcmp(line, "ControlsShown")) { g_controls_shown = atoi(v); continue; }
        if (!strncmp(line, "Voice_", 6)) {
            /* Voice_sapi_de=Name */
            int o = !strncmp(line + 6, "onecore", 7) ? 1 : 0;
            char *u = strrchr(line, '_'); if (!u) continue;
            int li = lang_index(u + 1);
            snprintf(g_voices[o][li], sizeof g_voices[o][li], "%s", v);
            continue;
        }
        for (int i = 0; i < NSET; i++) if (!strcmp(line, g_set[i].key)) {
            int x = atoi(v);
            if (x < g_set[i].min) x = g_set[i].min;
            if (x > g_set[i].max) x = g_set[i].max;
            g_set[i].value = x;
        }
    }
    fclose(f);
    if (g_ini_menuversion < MENU_VERSION) g_first_start = 1;
}

static void settings_save(void)
{
    char p[MAX_PATH * 2]; ini_path(p, sizeof p);
    FILE *f = fopen(p, "wb");
    if (!f) { LOG("Einstellungen konnten nicht gespeichert werden: %s", p); return; }
    fprintf(f, "MenuVersion=%d\r\n", g_menu_seen ? MENU_VERSION : g_ini_menuversion);
    fprintf(f, "ControlsShown=%d\r\n", g_controls_shown);
    for (int i = 0; i < NSET; i++) fprintf(f, "%s=%d\r\n", g_set[i].key, g_set[i].value);
    for (int o = 0; o < 2; o++) for (int l = 0; l < 6; l++) if (g_voices[o][l][0])
        fprintf(f, "Voice_%s_%s=%s\r\n", o ? "onecore" : "sapi", g_langcodes[l], g_voices[o][l]);
    fclose(f);
    if (g_menu_seen) g_ini_menuversion = MENU_VERSION;
    LOG("Einstellungen gespeichert");
}

static int sv(int idx) { return g_set[idx].value; }

/* ------------------------------------------------------------------ languages */
static int g_gamelang = 1;  /* lang index of the game text (0 de,1 en,2 es,3 fr,4 ja,5 pt) */
static int g_gamelang_known;

static int modlang(void) /* 0 = German, 1 = English */
{
    if (sv(S_MODLANG) == 1) return 0;
    if (sv(S_MODLANG) == 2) return 1;
    if (g_gamelang_known) return g_gamelang == 0 ? 0 : 1;
    LANGID l = GetUserDefaultUILanguage();
    return PRIMARYLANGID(l) == LANG_GERMAN ? 0 : 1;
}
static const char *T(int id) { return g_texts[id][modlang()]; }
static const char *modlang_code(void) { return modlang() == 0 ? "de" : "en"; }

/* ------------------------------------------------------------------ speech server */
static HANDLE g_srv_in = NULL, g_srv_proc = NULL;
static CRITICAL_SECTION g_srvcs;
static volatile LONG g_srv_ready = 0, g_srv_speaking = 0, g_srv_dead = 0;
static volatile DWORD g_tone_duck_until = 0;
static char g_srv_output[32] = "", g_srv_reader[32] = "";
static char g_last_spoken[2048];

static void srv_send(const char *line)
{
    if (!g_srv_in || g_srv_dead) return;
    EnterCriticalSection(&g_srvcs);
    DWORD w; size_t n = strlen(line);
    if (!WriteFile(g_srv_in, line, (DWORD)n, &w, NULL) || !WriteFile(g_srv_in, "\n", 1, &w, NULL)) {
        if (!g_srv_dead) LOG("Sprachserver nicht erreichbar (Fehler %lu)", GetLastError());
        g_srv_dead = 1;
    }
    LeaveCriticalSection(&g_srvcs);
}

static DWORD WINAPI srv_reader(LPVOID p)
{
    HANDLE h = (HANDLE)p; char buf[4096]; int len = 0;
    for (;;) {
        DWORD r; char c;
        if (!ReadFile(h, &c, 1, &r, NULL) || r == 0) break;
        if (c == '\r') continue;
        if (c != '\n') { if (len < (int)sizeof buf - 1) buf[len++] = c; continue; }
        buf[len] = 0; len = 0;
        if (buf[0] == 'R') { g_srv_ready = 1; LOG("Sprachserver bereit, %s Stimmen", buf + 2); }
        else if (!strcmp(buf, "D1")) g_srv_speaking = 1;
        else if (!strcmp(buf, "D0")) g_srv_speaking = 0;
        else if (buf[0] == 'E') {
            char *a = buf + 2, *b = strchr(a, '|'); if (b) *b++ = 0;
            snprintf(g_srv_output, sizeof g_srv_output, "%s", a);
            snprintf(g_srv_reader, sizeof g_srv_reader, "%s", b ? b : "");
            LOG("Sprachausgabe aktiv: %s %s", g_srv_output, g_srv_reader);
        }
    }
    g_srv_dead = 1; g_srv_speaking = 0;
    LOG("Sprachserver beendet");
    return 0;
}

static const char *output_name(int o) { return o == 0 ? "sapi" : o == 1 ? "onecore" : "sr"; }

static void srv_apply_settings(void)
{
    char b[256];
    snprintf(b, sizeof b, "C|rate|%d", sv(S_RATE)); srv_send(b);
    snprintf(b, sizeof b, "C|volume|%d", sv(S_VOLUME)); srv_send(b);
    snprintf(b, sizeof b, "C|tonevol|%.2f", sv(S_TONEVOL) / 100.0); srv_send(b);
    for (int o = 0; o < 2; o++) for (int l = 0; l < 6; l++) if (g_voices[o][l][0]) {
        snprintf(b, sizeof b, "C|voice|%s|%s|%s", o ? "onecore" : "sapi", g_langcodes[l], g_voices[o][l]); srv_send(b);
    }
}

static void srv_start(void)
{
    char exe[MAX_PATH * 2], cmd[MAX_PATH * 3];
    /* SAPI: 32-bit server (classic desktop voices, proven in earlier mods); OneCore/screen reader: 64-bit */
    snprintf(exe, sizeof exe, "%s\\%s", g_dir, sv(S_OUTPUT) == 0 ? "VHRAccessSpeech32.exe" : "VHRAccessSpeech.exe");
    if (GetFileAttributesA(exe) == INVALID_FILE_ATTRIBUTES) snprintf(exe, sizeof exe, "%s\\VHRAccessSpeech.exe", g_dir);
    snprintf(cmd, sizeof cmd, "\"%s\" %s", exe, output_name(sv(S_OUTPUT)));
    SECURITY_ATTRIBUTES sa = { sizeof sa, NULL, TRUE };
    HANDLE in_r, in_w, out_r, out_w;
    if (!CreatePipe(&in_r, &in_w, &sa, 0) || !CreatePipe(&out_r, &out_w, &sa, 0)) { LOG("CreatePipe fehlgeschlagen"); g_srv_dead = 1; return; }
    SetHandleInformation(in_w, HANDLE_FLAG_INHERIT, 0);
    SetHandleInformation(out_r, HANDLE_FLAG_INHERIT, 0);
    STARTUPINFOA si = { sizeof si }; PROCESS_INFORMATION pi;
    si.dwFlags = STARTF_USESTDHANDLES | STARTF_USESHOWWINDOW; si.wShowWindow = SW_HIDE;
    si.hStdInput = in_r; si.hStdOutput = out_w; si.hStdError = GetStdHandle(STD_ERROR_HANDLE);
    if (!CreateProcessA(exe, cmd, NULL, NULL, TRUE, CREATE_NO_WINDOW, NULL, g_dir, &si, &pi)) {
        LOG("Sprachserver konnte nicht gestartet werden (%lu): %s", GetLastError(), exe);
        g_srv_dead = 1; CloseHandle(in_r); CloseHandle(in_w); CloseHandle(out_r); CloseHandle(out_w); return;
    }
    CloseHandle(in_r); CloseHandle(out_w); CloseHandle(pi.hThread);
    g_srv_in = in_w; g_srv_proc = pi.hProcess;
    CreateThread(NULL, 0, srv_reader, out_r, 0, NULL);
    LOG("Sprachserver gestartet (PID %lu), Ausgabe %s, %s", pi.dwProcessId, output_name(sv(S_OUTPUT)), exe);
    srv_apply_settings();
}

static void srv_restart(void)
{
    if (g_srv_in) { srv_send("Q"); CloseHandle(g_srv_in); g_srv_in = NULL; }
    if (g_srv_proc) { WaitForSingleObject(g_srv_proc, 1500); CloseHandle(g_srv_proc); g_srv_proc = NULL; }
    g_srv_ready = 0; g_srv_dead = 0; g_srv_speaking = 0;
    srv_start();
}

static int srv_wait_ready(DWORD ms)
{
    DWORD t0 = GetTickCount();
    while (!g_srv_ready && !g_srv_dead && GetTickCount() - t0 < ms) Sleep(20);
    return g_srv_ready;
}

/* ------------------------------------------------------------------ fallback SAPI in-process */
static HANDLE g_fb_thread, g_fb_event;
static CRITICAL_SECTION g_fbcs;
static WCHAR g_fb_text[4096]; static int g_fb_pending, g_fb_stop;

static DWORD WINAPI fb_thread(LPVOID p)
{
    CoInitializeEx(NULL, COINIT_MULTITHREADED);
    ISpVoice *v = NULL;
    if (FAILED(CoCreateInstance(&CLSID_SpVoice, NULL, CLSCTX_ALL, &IID_ISpVoice, (void **)&v)) || !v) { LOG("Ersatz-SAPI nicht verfuegbar"); return 0; }
    LOG("Ersatz-SAPI im Spielprozess aktiv");
    for (;;) {
        WaitForSingleObject(g_fb_event, 100);
        WCHAR buf[4200]; int has = 0, stop = 0;
        EnterCriticalSection(&g_fbcs);
        if (g_fb_pending) { wcscpy(buf, g_fb_text); has = 1; g_fb_pending = 0; }
        stop = g_fb_stop; g_fb_stop = 0;
        LeaveCriticalSection(&g_fbcs);
        if (stop) ISpVoice_Speak(v, NULL, SPF_PURGEBEFORESPEAK | SPF_ASYNC, NULL);
        if (has) ISpVoice_Speak(v, buf, SPF_ASYNC | SPF_IS_XML | SPF_PURGEBEFORESPEAK, NULL);
        SPVOICESTATUS st; if (SUCCEEDED(ISpVoice_GetStatus(v, &st, NULL))) g_srv_speaking = st.dwRunningState == SPRS_IS_SPEAKING;
    }
}

static void fb_speak(const char *utf8, int lang_de, int interrupt)
{
    (void)interrupt;
    if (!g_fb_thread) {
        InitializeCriticalSection(&g_fbcs);
        g_fb_event = CreateEventA(NULL, FALSE, FALSE, NULL);
        g_fb_thread = CreateThread(NULL, 0, fb_thread, NULL, 0, NULL);
    }
    WCHAR w[2000]; int n = MultiByteToWideChar(CP_UTF8, 0, utf8, -1, w, 2000); if (n <= 0) return;
    WCHAR esc[4096]; int k = 0;
    k += swprintf(esc + k, 4096 - k, L"<voice required=\"Language=%s\">", lang_de ? L"407" : L"409");
    for (int i = 0; w[i] && k < 4000; i++) {
        if (w[i] == L'<') k += swprintf(esc + k, 4096 - k, L"&lt;");
        else if (w[i] == L'>') k += swprintf(esc + k, 4096 - k, L"&gt;");
        else if (w[i] == L'&') k += swprintf(esc + k, 4096 - k, L"&amp;");
        else esc[k++] = w[i];
    }
    k += swprintf(esc + k, 4096 - k, L"</voice>"); esc[k] = 0;
    EnterCriticalSection(&g_fbcs); wcscpy(g_fb_text, esc); g_fb_pending = 1; LeaveCriticalSection(&g_fbcs);
    SetEvent(g_fb_event);
}

/* ------------------------------------------------------------------ speak */
static const char b64[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
static void base64(const unsigned char *in, size_t n, char *out)
{
    size_t i = 0; char *o = out;
    for (; i + 2 < n; i += 3) { *o++ = b64[in[i] >> 2]; *o++ = b64[((in[i] & 3) << 4) | (in[i + 1] >> 4)]; *o++ = b64[((in[i + 1] & 15) << 2) | (in[i + 2] >> 6)]; *o++ = b64[in[i + 2] & 63]; }
    if (i < n) { *o++ = b64[in[i] >> 2]; if (i + 1 < n) { *o++ = b64[((in[i] & 3) << 4) | (in[i + 1] >> 4)]; *o++ = b64[(in[i + 1] & 15) << 2]; } else { *o++ = b64[(in[i] & 3) << 4]; *o++ = '='; } *o++ = '='; }
    *o = 0;
}

/* lang: language code of the text */
static void speak_lang(const char *text, const char *lang, int interrupt)
{
    if (!text || !*text) return;
    size_t n = strlen(text); if (n > 3000) n = 3000;
    snprintf(g_last_spoken, sizeof g_last_spoken, "%.*s", (int)n, text);
    protokoll("ansagen", text);
    if (sv(S_VERBOSE)) LOG("Ansage%s: %s", interrupt ? "" : " (angehaengt)", text);
    if (!g_srv_ready || g_srv_dead) { fb_speak(text, !strncmp(lang, "de", 2), interrupt); return; }
    char *buf = (char *)malloc(n * 4 / 3 + 64); if (!buf) return;
    int k = sprintf(buf, "S|%s|%s|", interrupt ? "i" : "q", lang);
    base64((const unsigned char *)text, n, buf + k);
    srv_send(buf); free(buf);
    g_srv_speaking = 1;
}
static void speak(const char *text, int interrupt) { speak_lang(text, modlang_code(), interrupt); }
static void speak_stop(void)
{
    if (g_srv_ready && !g_srv_dead) srv_send("X");
    else if (g_fb_thread) { EnterCriticalSection(&g_fbcs); g_fb_stop = 1; g_fb_pending = 0; LeaveCriticalSection(&g_fbcs); SetEvent(g_fb_event); }
}

/* ------------------------------------------------------------------ tones (all sounds of the mod in one table) */
typedef struct { double f, dur; int wave; double f1, delay; } TonePart;
typedef struct { int name; int help; TonePart p[3]; } Sample;
#include "samples.h"   /* defines g_samples[] */
#define NSAMPLES (int)(sizeof(g_samples) / sizeof(g_samples[0]))

static void tone_raw(double f, double dur, double pan, double vol, int wave, double f1, double delay)
{
    if (!g_srv_ready || g_srv_dead) return;
    char b[160];
    snprintf(b, sizeof b, "B|%.1f|%.0f|%.3f|%.3f|%d|%.1f|%.0f", f, dur, pan, vol, wave, f1, delay);
    for (char *c = b; *c; c++) if (*c == ',') *c = '.';
    srv_send(b);
    if (sv(S_DUCKTONES)) g_tone_duck_until = GetTickCount() + (DWORD)(dur + delay + 150);
}

static void sample_play(int id, double pan, double vol, double pitch)
{
    if (id <= 0 || id >= NSAMPLES) return;
    const Sample *s = &g_samples[id];
    if (pitch <= 0) pitch = 1;
    for (int i = 0; i < 3; i++) {
        const TonePart *t = &s->p[i]; if (t->f <= 0) break;
        tone_raw(t->f * pitch, t->dur, pan, vol, t->wave, t->f1 > 0 ? t->f1 * pitch : 0, t->delay);
    }
}

/* ------------------------------------------------------------------ ducking (Core Audio, sessions of this process) */
static volatile LONG g_duck_enabled = 1;
static DWORD WINAPI duck_thread(LPVOID p)
{
    (void)p;
    CoInitializeEx(NULL, COINIT_MULTITHREADED);
    ISimpleAudioVolume *vols[8]; int nv = 0; DWORD lastenum = 0; float cur = 1.0f, applied = -1;
    for (;;) {
        Sleep(20);
        DWORD now = GetTickCount();
        if (now - lastenum > 5000 || lastenum == 0) {
            for (int i = 0; i < nv; i++) { ISimpleAudioVolume_SetMasterVolume(vols[i], 1.0f, NULL); ISimpleAudioVolume_Release(vols[i]); }
            nv = 0; applied = -1;
            IMMDeviceEnumerator *en = NULL;
            if (SUCCEEDED(CoCreateInstance(&CLSID_MMDeviceEnumerator, NULL, CLSCTX_ALL, &IID_IMMDeviceEnumerator, (void **)&en)) && en) {
                IMMDeviceCollection *col = NULL;
                if (SUCCEEDED(IMMDeviceEnumerator_EnumAudioEndpoints(en, eRender, DEVICE_STATE_ACTIVE, &col)) && col) {
                    UINT cnt = 0; IMMDeviceCollection_GetCount(col, &cnt);
                    for (UINT i = 0; i < cnt && nv < 8; i++) {
                        IMMDevice *d = NULL; if (FAILED(IMMDeviceCollection_Item(col, i, &d)) || !d) continue;
                        IAudioSessionManager *m = NULL;
                        if (SUCCEEDED(IMMDevice_Activate(d, &IID_IAudioSessionManager, CLSCTX_ALL, NULL, (void **)&m)) && m) {
                            ISimpleAudioVolume *v = NULL;
                            if (SUCCEEDED(IAudioSessionManager_GetSimpleAudioVolume(m, NULL, FALSE, &v)) && v) vols[nv++] = v;
                            IAudioSessionManager_Release(m);
                        }
                        IMMDevice_Release(d);
                    }
                    IMMDeviceCollection_Release(col);
                }
                IMMDeviceEnumerator_Release(en);
            }
            if (lastenum == 0) LOG("Ducking im Spielprozess: %d Audiositzungen", nv);
            lastenum = now ? now : 1;
        }
        float target = 1.0f;
        if (g_duck_enabled) {
            float lvl = sv(S_DUCKLEVEL) / 100.0f;
            if ((sv(S_DUCKSPEECH) && g_srv_speaking) || (sv(S_DUCKTONES) && (LONG)(g_tone_duck_until - now) > 0)) target = lvl;
        }
        if (cur > target) { cur -= 0.2f; if (cur < target) cur = target; }        /* down in ~0.1 s */
        else if (cur < target) { cur += 0.033f; if (cur > target) cur = target; } /* up in ~0.6 s */
        if (fabsf(cur - applied) > 0.005f) {
            for (int i = 0; i < nv; i++) ISimpleAudioVolume_SetMasterVolume(vols[i], cur, NULL);
            applied = cur;
        }
    }
    return 0;
}

/* ------------------------------------------------------------------ input */
typedef DWORD(WINAPI *XInputGetState_t)(DWORD, XINPUT_STATE *);
static XInputGetState_t pXInputGetState;
static WORD g_pad, g_pad_prev;
static SHORT g_lx, g_ly;

static void xinput_load(void)
{
    const char *names[] = { "xinput1_4.dll", "xinput1_3.dll", "xinput9_1_0.dll" };
    for (int i = 0; i < 3 && !pXInputGetState; i++) {
        HMODULE h = LoadLibraryA(names[i]);
        if (h) { pXInputGetState = (XInputGetState_t)GetProcAddress(h, "XInputGetState"); if (pXInputGetState) LOG("XInput: %s", names[i]); }
    }
}

static void pad_poll(void)
{
    g_pad_prev = g_pad; g_pad = 0; g_lx = g_ly = 0;
    if (!pXInputGetState) return;
    for (DWORD i = 0; i < 4; i++) {
        XINPUT_STATE s; if (pXInputGetState(i, &s) != ERROR_SUCCESS) continue;
        g_pad |= s.Gamepad.wButtons;
        if (abs(s.Gamepad.sThumbLX) > abs(g_lx)) g_lx = s.Gamepad.sThumbLX;
        if (abs(s.Gamepad.sThumbLY) > abs(g_ly)) g_ly = s.Gamepad.sThumbLY;
    }
}
static int pad_pressed(WORD m) { return m && (g_pad & m) && !(g_pad_prev & m); }

static int game_has_focus(void)
{
    HWND f = GetForegroundWindow(); DWORD pid = 0;
    if (f) GetWindowThreadProcessId(f, &pid);
    return pid == GetCurrentProcessId();
}

static unsigned char g_keys[256], g_keys_prev[256];
static void keys_poll(void)
{
    memcpy(g_keys_prev, g_keys, 256);
    int focus = game_has_focus();
    /* bit 0 = pressed since the last call: screen readers pass keys on as very short pulses */
    for (int k = 1; k < 256; k++) {
        SHORT st = GetAsyncKeyState(k);
        g_keys[k] = focus && ((st & 0x8000) || ((st & 1) && !g_keys_prev[k])) ? 1 : 0;
    }
}
static int key_pressed(int vk) { return g_keys[vk] && !g_keys_prev[vk]; }
static int key_down(int vk) { return g_keys[vk]; }

/* Ctrl alone stops speech: pressed and released without another key in between */
static int g_ctrl_armed;
static int ctrl_alone_released(void)
{
    int down = g_keys[VK_CONTROL];
    if (down && !g_keys_prev[VK_CONTROL]) g_ctrl_armed = 1;
    if (down) for (int k = 8; k < 256; k++) {
        if (k == VK_CONTROL || k == VK_LCONTROL || k == VK_RCONTROL) continue;
        if (g_keys[k]) { g_ctrl_armed = 0; break; }
    }
    if (!down && g_keys_prev[VK_CONTROL] && g_ctrl_armed) { g_ctrl_armed = 0; return 1; }
    return 0;
}

/* ------------------------------------------------------------------ events for GML */
static int g_events[32]; static int g_ev_n;
static void push_event(int e) { if (g_ev_n < 32) g_events[g_ev_n++] = e; }

/* ------------------------------------------------------------------ voices list */
typedef struct { int out; int lang; char name[128]; } VoiceInfo;
static VoiceInfo g_vlist[96]; static int g_vn;
static void voices_load(void)
{
    char p[MAX_PATH * 2]; snprintf(p, sizeof p, "%s\\VHRAccessVoices.txt", g_dir);
    FILE *f = fopen(p, "rb"); g_vn = 0; if (!f) return;
    char line[300];
    while (fgets(line, sizeof line, f) && g_vn < 96) {
        line[strcspn(line, "\r\n")] = 0;
        char *a = line, *b = strchr(a, '|'); if (!b) continue; *b++ = 0;
        char *c = strchr(b, '|'); if (!c) continue; *c++ = 0;
        g_vlist[g_vn].out = !strcmp(a, "onecore") ? 1 : 0;
        g_vlist[g_vn].lang = lang_index(b);
        snprintf(g_vlist[g_vn].name, sizeof g_vlist[g_vn].name, "%s", c);
        g_vn++;
    }
    fclose(f);
}

/* ------------------------------------------------------------------ bring the game window to the front (Steam Input needs it) */
static HWND g_found_wnd;
static BOOL CALLBACK find_wnd(HWND h, LPARAM l) { (void)l; if (IsWindowVisible(h) && !GetParent(h)) { g_found_wnd = h; return FALSE; } return TRUE; }
static void focus_game_window(void)
{
    g_found_wnd = NULL;
    EnumThreadWindows(GetCurrentThreadId(), find_wnd, 0);
    HWND w = g_found_wnd; if (!w) return;
    HWND fg = GetForegroundWindow(); if (fg == w) return;
    DWORD fgt = fg ? GetWindowThreadProcessId(fg, NULL) : 0, me = GetCurrentThreadId();
    if (fgt && fgt != me) AttachThreadInput(fgt, me, TRUE);
    SetForegroundWindow(w); BringWindowToTop(w); SetFocus(w);
    if (fgt && fgt != me) AttachThreadInput(fgt, me, FALSE);
    if (GetForegroundWindow() != w) {
        /* simulated Alt press allows SetForegroundWindow */
        keybd_event(VK_MENU, 0, 0, 0); keybd_event(VK_MENU, 0, KEYEVENTF_KEYUP, 0);
        SetForegroundWindow(w);
    }
    LOG("Spielfenster nach vorn geholt: %s", GetForegroundWindow() == w ? "ja" : "nein");
}

/* ------------------------------------------------------------------ modal menu */
#include "menu.h"

/* ------------------------------------------------------------------ exports */
EXPORT double vhra_init(const char *gamedir)
{
    if (g_inited) return VHRA_VERSION_NUM;
    g_inited = 1;
    snprintf(g_gamedir, sizeof g_gamedir, "%s", gamedir ? gamedir : "");
    HMODULE me = NULL;
    GetModuleHandleExA(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT, (LPCSTR)vhra_init, &me);
    GetModuleFileNameA(me, g_dir, MAX_PATH);
    char *s = strrchr(g_dir, '\\'); if (s) *s = 0;
    /* writable data folder */
    snprintf(g_datadir, sizeof g_datadir, "%s", g_dir);
    char test[MAX_PATH * 2]; snprintf(test, sizeof test, "%s\\schreibtest.tmp", g_datadir);
    FILE *tf = fopen(test, "wb");
    if (tf) { fclose(tf); DeleteFileA(test); }
    else {
        char la[MAX_PATH]; if (GetEnvironmentVariableA("LOCALAPPDATA", la, MAX_PATH)) { snprintf(g_datadir, sizeof g_datadir, "%s\\VHRAccess", la); ensure_dir(g_datadir); }
    }
    InitializeCriticalSection(&g_logcs);
    InitializeCriticalSection(&g_srvcs);
    char lp[MAX_PATH * 2], lpo[MAX_PATH * 2];
    snprintf(lp, sizeof lp, "%s\\VHRAccess.log", g_datadir);
    snprintf(lpo, sizeof lpo, "%s\\VHRAccess_vorher.log", g_datadir);
    MoveFileExA(lp, lpo, MOVEFILE_REPLACE_EXISTING);
    g_log = fopen(lp, "wb");
    SYSTEMTIME st; GetLocalTime(&st);
    LOG("VHRAccess %s, %04d-%02d-%02d, Spielordner %s, Datenordner %s", VHRA_VERSION, st.wYear, st.wMonth, st.wDay, g_gamedir, g_datadir);
    settings_load();
    LOG("Einstellungen geladen (%s), Erststart=%d", g_first_start ? "neu" : "vorhanden", g_first_start);
    xinput_load();
    srv_start();
    CreateThread(NULL, 0, duck_thread, NULL, 0, NULL);
    return VHRA_VERSION_NUM;
}

EXPORT double vhra_ready(double waitms)
{
    if (srv_wait_ready((DWORD)waitms)) { voices_load(); return 1; }
    if (!g_srv_dead) LOG("Sprachserver meldet sich nicht, Ersatz-SAPI wird benutzt");
    return 0;
}

EXPORT double vhra_firststart(void) { return g_first_start || sv(S_MENUEVERYSTART); }

/* flags: 1 = interrupt, 2 = text is in the game language (use game voice) */
EXPORT double vhra_say(const char *text, double flags)
{
    int f = (int)flags;
    if (f & 2) speak_lang(text, g_langcodes[g_gamelang], f & 1);
    else speak(text, f & 1);
    return 0;
}
EXPORT double vhra_stop(void) { speak_stop(); return 0; }
EXPORT double vhra_speaking(void) { return g_srv_speaking; }
EXPORT double vhra_sample(double id, double pan, double vol, double pitch) { sample_play((int)id, pan, vol, pitch); return 0; }
EXPORT double vhra_tone(double f, double dur, double pan, double vol, double wave, double f1, double delay)
{
    tone_raw(f, dur, pan, vol, (int)wave, f1, delay);
    return 0;
}
EXPORT double vhra_get(const char *key)
{
    for (int i = 0; i < NSET; i++) if (!strcmp(key, g_set[i].key)) return g_set[i].value;
    if (!strcmp(key, "ModLangGerman")) return modlang() == 0;
    if (!strcmp(key, "ServerReady")) return g_srv_ready && !g_srv_dead;
    return -1;
}
EXPORT double vhra_log(const char *cat, const char *text)
{
    if (!cat || !*cat || !strcmp(cat, "log")) LOG("%s", text);
    else protokoll(cat, text);
    return 0;
}
EXPORT double vhra_setlang(double gamelang)
{
    /* game value: 0 en, 6 es, 7 de, 8 ja, 9 fr, 10 pt */
    int g = (int)gamelang, li;
    switch (g) { case 6: li = 2; break; case 7: li = 0; break; case 8: li = 4; break; case 9: li = 3; break; case 10: li = 5; break; default: li = 1; }
    if (!g_gamelang_known || li != g_gamelang) LOG("Spielsprache: %s", g_langcodes[li]);
    g_gamelang = li; g_gamelang_known = 1;
    return li;
}
EXPORT double vhra_event(void)
{
    if (g_ev_n == 0) return 0;
    int e = g_events[0];
    memmove(g_events, g_events + 1, (size_t)(g_ev_n - 1) * sizeof(int)); g_ev_n--;
    return e;
}
EXPORT double vhra_menu(double first) { return menu_run((int)first); }

/* called every step by the mod object */
EXPORT double vhra_frame(double ingame)
{
    keys_poll(); pad_poll();
    int shift = key_down(VK_SHIFT), ctrl = key_down(VK_CONTROL), alt = key_down(VK_MENU);
    if (ctrl_alone_released()) speak_stop();
    if (alt) return 0;
    if (key_pressed(VK_F10)) speak_stop();
    if (key_pressed(VK_F9)) { if (g_last_spoken[0]) { char tmp[2048]; strcpy(tmp, g_last_spoken); speak(tmp, 1); } }
    if (key_pressed(VK_F7)) {
        int r = sv(S_RATE) + (shift ? -1 : 1); if (r > 10) r = 10; if (r < -10) r = -10; g_set[S_RATE].value = r;
        char b[64]; snprintf(b, sizeof b, "C|rate|%d", r); srv_send(b);
        snprintf(b, sizeof b, "%s %d", T(TX_RATE), r); speak(b, 1); settings_save();
    }
    WORD stopmask = padbtn_mask[sv(S_PADSTOP)];
    if (pad_pressed(stopmask)) speak_stop();
    if (key_pressed(VK_F11) || pad_pressed(padbtn_mask[sv(S_PADMENU)])) {
        if (menu_run(0)) push_event(EV_SETTINGS);
        return 1;
    }
    if (key_pressed(VK_F5)) push_event(shift ? EV_SURROUND : EV_STATUS);
    if (pad_pressed(padbtn_mask[sv(S_PADSTATUS)])) push_event(EV_STATUS);
    if (key_pressed(VK_F8) && !shift) push_event(EV_RETURN);
    if (pad_pressed(padbtn_mask[sv(S_PADRETURN)])) push_event(EV_RETURN);
    if (key_pressed(VK_F2)) push_event(EV_READSCREEN);
    if (key_pressed(VK_F3)) push_event(EV_REPEATSEL);
    if (key_pressed(VK_F4)) push_event(shift ? EV_CONTROLS : EV_KEYS);
    if (key_pressed(VK_F6)) push_event(shift ? EV_TONETEST : EV_TRACKINFO);
    if (key_pressed(VK_F12)) push_event(ctrl ? EV_DUMP : EV_MARK);
    (void)ingame;
    return 0;
}

/* controls announcement: mode 0 only stores the text, mode 1 speaks it once and holds the game until a key is pressed */
EXPORT double vhra_controls(const char *text, double mode)
{
    snprintf(g_controls, sizeof g_controls, "%s", text ? text : "");
    if (mode < 1 || g_controls_shown) return 0;
    char b[2300]; snprintf(b, sizeof b, "%s %s", g_controls, T(TX_PRESSKEY));
    int quit = 0; DWORD t0 = GetTickCount();
    LOG("Steuerungsansage, Spiel wartet auf eine Taste");
    keys_poll(); pad_poll();
    speak(b, 1);
    for (;;) {
        Sleep(15); pump_messages(&quit); keys_poll(); pad_poll();
        if (quit) break;
        if (GetTickCount() - t0 < 500) continue;
        int hit = 0;
        if (ctrl_alone_released()) { speak_stop(); continue; }
        for (int k = 8; k < 256 && !hit; k++) {
            if (k == VK_SHIFT || k == VK_CONTROL || k == VK_MENU || (k >= VK_LSHIFT && k <= VK_RMENU) || k == VK_LWIN || k == VK_RWIN) continue;
            hit = key_pressed(k);
        }
        if ((g_pad & ~g_pad_prev) != 0) hit = 1;
        if (hit) break;
    }
    speak_stop();
    if (quit) return 0;
    g_controls_shown = 1; settings_save();
    LOG("Steuerungsansage bestätigt nach %lu ms", GetTickCount() - t0);
    wait_release();
    return 1;
}

EXPORT double vhra_shutdown(void)
{
    LOG("Spiel wird beendet");
    g_duck_enabled = 0;
    if (g_srv_in) { srv_send("Q"); }
    return 0;
}

EXPORT const char *vhra_version(void) { return VHRA_VERSION; }
EXPORT const char *vhra_text(double id) { int i = (int)id; if (i < 0 || i >= TX_COUNT) return ""; return T(i); }

BOOL WINAPI DllMain(HINSTANCE h, DWORD r, LPVOID p)
{
    (void)h; (void)p;
    if (r == DLL_PROCESS_DETACH && g_log) { fflush(g_log); }
    return TRUE;
}
