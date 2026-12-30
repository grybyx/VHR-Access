/* spoken mod menu - runs modally on the game thread, so the whole game stands still while it is open */
enum { IT_SET, IT_SUB, IT_ACT, IT_BACK, IT_VOICE };
enum { ACT_SAVE = 1, ACT_DISCARD, ACT_DONATE, ACT_GRYBYX, ACT_TONETEST, ACT_CONTROLS };
enum { M_MAIN, M_SPEECH, M_READ, M_RACE, M_LANE, M_OPP, M_TONES, M_ASSIST, M_PAD, M_ADV, M_COUNT };
typedef struct { int kind, arg; } Item;

static const Item mi_main[] = { { IT_SUB, M_SPEECH }, { IT_SUB, M_READ }, { IT_SUB, M_RACE }, { IT_SUB, M_LANE }, { IT_SUB, M_OPP }, { IT_SUB, M_TONES }, { IT_SUB, M_ASSIST }, { IT_SUB, M_PAD }, { IT_SUB, M_ADV },
                                { IT_ACT, ACT_CONTROLS }, { IT_ACT, ACT_DONATE }, { IT_ACT, ACT_GRYBYX }, { IT_ACT, ACT_SAVE }, { IT_ACT, ACT_DISCARD } };
static const Item mi_speech[] = { { IT_SET, S_MODLANG }, { IT_SET, S_OUTPUT }, { IT_VOICE, 0 }, { IT_VOICE, 1 }, { IT_SET, S_RATE }, { IT_SET, S_VOLUME }, { IT_SET, S_DUCKSPEECH }, { IT_SET, S_DUCKTONES }, { IT_SET, S_DUCKLEVEL }, { IT_BACK, 0 } };
static const Item mi_read[] = { { IT_SET, S_READMENUS }, { IT_SET, S_READDIALOGS }, { IT_SET, S_READHINTS }, { IT_SET, S_READOTHER }, { IT_BACK, 0 } };
static const Item mi_race[] = { { IT_SET, S_CURVES }, { IT_SET, S_CURVEBEEPS }, { IT_SET, S_BRAKEHINT }, { IT_SET, S_CURVELEAD }, { IT_SET, S_PLACECALLS }, { IT_SET, S_LAPCALLS }, { IT_SET, S_TIMEWARN }, { IT_SET, S_BOOSTTONES }, { IT_BACK, 0 } };
static const Item mi_lane[] = { { IT_SET, S_STEERTONE }, { IT_SET, S_CORRIDOR }, { IT_SET, S_EDGEWARN }, { IT_SET, S_WALLCALLS }, { IT_SET, S_OFFTRACK }, { IT_SET, S_WRONGWAY }, { IT_BACK, 0 } };
static const Item mi_opp[] = { { IT_SET, S_OPPKNOCK }, { IT_SET, S_OPPVOL }, { IT_SET, S_OBSTACLES }, { IT_BACK, 0 } };
static const Item mi_tones[] = { { IT_SET, S_TONEVOL }, { IT_SET, S_MENUTONES }, { IT_ACT, ACT_TONETEST }, { IT_BACK, 0 } };
static const Item mi_assist[] = { { IT_SET, S_STEERASSIST }, { IT_SET, S_STEERGUARD }, { IT_SET, S_AUTORETURN }, { IT_BACK, 0 } };
static const Item mi_pad[] = { { IT_SET, S_PADMENU }, { IT_SET, S_PADSTATUS }, { IT_SET, S_PADRETURN }, { IT_SET, S_PADSTOP }, { IT_BACK, 0 } };
static const Item mi_adv[] = { { IT_SET, S_VERBOSE }, { IT_SET, S_MENUEVERYSTART }, { IT_BACK, 0 } };
static const struct { const Item *items; int n; int title; int help; } g_menus[M_COUNT] = {
    { mi_main, (int)(sizeof mi_main / sizeof mi_main[0]), TX_MENU_TITLE, TX_MENU_INTRO },
    { mi_speech, (int)(sizeof mi_speech / sizeof mi_speech[0]), TX_M_SPEECH, TX_H_M_SPEECH },
    { mi_read, (int)(sizeof mi_read / sizeof mi_read[0]), TX_M_READ, TX_H_M_READ },
    { mi_race, (int)(sizeof mi_race / sizeof mi_race[0]), TX_M_RACE, TX_H_M_RACE },
    { mi_lane, (int)(sizeof mi_lane / sizeof mi_lane[0]), TX_M_LANE, TX_H_M_LANE },
    { mi_opp, (int)(sizeof mi_opp / sizeof mi_opp[0]), TX_M_OPP, TX_H_M_OPP },
    { mi_tones, (int)(sizeof mi_tones / sizeof mi_tones[0]), TX_M_TONES, TX_H_M_TONES },
    { mi_assist, (int)(sizeof mi_assist / sizeof mi_assist[0]), TX_M_ASSIST, TX_H_M_ASSIST },
    { mi_pad, (int)(sizeof mi_pad / sizeof mi_pad[0]), TX_M_PAD, TX_H_M_PAD },
    { mi_adv, (int)(sizeof mi_adv / sizeof mi_adv[0]), TX_M_ADV, TX_H_M_ADV },
};

static int g_menu_intro_done;
static int g_menu_tone_pending; static DWORD g_menu_tone_time; static double g_menu_tone_vol;

static int voice_lang_for(int which) /* 0 = mod language, 1 = game language; -1 if not shown */
{
    int ml = modlang() == 0 ? 0 : 1;
    if (which == 0) return ml;
    if (!g_gamelang_known || g_gamelang == ml) return -1;
    return g_gamelang;
}
static const char *lang_name(int li) { static const int ids[] = { TX_L_DE, TX_L_EN, TX_L_ES, TX_L_FR, TX_L_JA, TX_L_PT }; return li >= 0 && li < 6 ? T(ids[li]) : "?"; }

static const char *voice_current(int li)
{
    int o = sv(S_OUTPUT); if (o > 1) return g_srv_reader[0] ? g_srv_reader : T(TX_OUT_SR);
    if (g_voices[o][li][0]) return g_voices[o][li];
    for (int i = 0; i < g_vn; i++) if (g_vlist[i].out == o && g_vlist[i].lang == li) return g_vlist[i].name;
    return T(TX_NO_VOICE);
}
static void voice_cycle(int li, int dir)
{
    int o = sv(S_OUTPUT); if (o > 1) return;
    int idx[96], n = 0, cur = -1; const char *c = voice_current(li);
    for (int i = 0; i < g_vn; i++) if (g_vlist[i].out == o && g_vlist[i].lang == li) { if (!strcmp(g_vlist[i].name, c)) cur = n; idx[n++] = i; }
    if (n == 0) return;
    cur = (cur + dir + n) % n;
    snprintf(g_voices[o][li], sizeof g_voices[o][li], "%s", g_vlist[idx[cur]].name);
    char b[300]; snprintf(b, sizeof b, "C|voice|%s|%s|%s", o ? "onecore" : "sapi", g_langcodes[li], g_voices[o][li]); srv_send(b);
}

static void setting_value_text(int si, char *out, size_t n)
{
    Setting *s = &g_set[si];
    switch (s->type) {
    case T_BOOL: snprintf(out, n, "%s", T(s->value ? TX_ON : TX_OFF)); break;
    case T_CHOICE: snprintf(out, n, "%s", (s->value >= 0 && s->value < s->nchoices) ? T(s->choices[s->value]) : "?"); break;
    default:
        if (s->unit == 1) snprintf(out, n, "%d %s", s->value, T(TX_PERCENT));
        else if (s->unit == 2) snprintf(out, n, "%d%s%d %s", s->value / 10, modlang() == 0 ? "," : ".", s->value % 10, T(TX_SECONDS));
        else snprintf(out, n, "%d", s->value);
    }
}

static void item_text(const Item *it, char *out, size_t n)
{
    char v[256];
    switch (it->kind) {
    case IT_SET: setting_value_text(it->arg, v, sizeof v); snprintf(out, n, "%s: %s", T(g_set[it->arg].label), v); break;
    case IT_SUB: snprintf(out, n, "%s, %s", T(g_menus[it->arg].title), T(TX_SUBMENU)); break;
    case IT_BACK: snprintf(out, n, "%s", T(TX_BACK)); break;
    case IT_VOICE: { int li = voice_lang_for(it->arg); snprintf(out, n, "%s %s: %s", T(TX_VOICE_FOR), lang_name(li), voice_current(li)); break; }
    case IT_ACT:
        switch (it->arg) {
        case ACT_SAVE: snprintf(out, n, "%s", T(TX_SAVE)); break;
        case ACT_DISCARD: snprintf(out, n, "%s", T(TX_DISCARD)); break;
        case ACT_DONATE: snprintf(out, n, "%s", T(TX_DONATION)); break;
        case ACT_GRYBYX: snprintf(out, n, "%s", T(TX_GRYBYX)); break;
        case ACT_TONETEST: snprintf(out, n, "%s", T(TX_TONETEST)); break;
        case ACT_CONTROLS: snprintf(out, n, "%s", T(TX_CONTROLS)); break;
        }
        break;
    }
}
static int item_help(const Item *it)
{
    switch (it->kind) {
    case IT_SET: return g_set[it->arg].help;
    case IT_SUB: return g_menus[it->arg].help;
    case IT_BACK: return TX_H_BACK;
    case IT_VOICE: return TX_H_VOICE;
    default:
        switch (it->arg) { case ACT_SAVE: return TX_H_SAVE; case ACT_DISCARD: return TX_H_DISCARD; case ACT_DONATE: return TX_H_DONATION; case ACT_GRYBYX: return TX_H_GRYBYX; case ACT_CONTROLS: return TX_H_CONTROLS; default: return TX_H_TONETEST; }
    }
}

/* visible items (voice entry for game language only if it differs) */
static int menu_visible(const Item *it) { return !(it->kind == IT_VOICE && voice_lang_for(it->arg) < 0); }
static int menu_count(int m) { int c = 0; for (int i = 0; i < g_menus[m].n; i++) c += menu_visible(&g_menus[m].items[i]); return c; }
static const Item *menu_item(int m, int vis) { for (int i = 0; i < g_menus[m].n; i++) if (menu_visible(&g_menus[m].items[i])) { if (vis-- == 0) return &g_menus[m].items[i]; } return &g_menus[m].items[0]; }

static void menu_announce(int m, int sel, const char *prefix)
{
    char t[600], b[900];
    const Item *it = menu_item(m, sel);
    item_text(it, t, sizeof t);
    snprintf(b, sizeof b, "%s%s%s, %d %s %d", prefix ? prefix : "", !prefix || !*prefix ? "" : strchr(".!?", prefix[strlen(prefix) - 1]) ? " " : ". ", t, sel + 1, T(TX_OF), menu_count(m));
    speak(b, 1);
    g_menu_tone_pending = 0;
    if (it->kind == IT_SET && g_set[it->arg].tone && sv(S_MENUTONES)) {
        g_menu_tone_pending = g_set[it->arg].tone; g_menu_tone_time = GetTickCount();
        g_menu_tone_vol = it->arg == S_OPPVOL ? sv(S_OPPVOL) / 100.0 : 1.0;
    }
}

static void pump_messages(int *quit)
{
    MSG m;
    while (PeekMessageW(&m, NULL, 0, 0, PM_REMOVE)) {
        if (m.message == WM_QUIT) { PostQuitMessage((int)m.wParam); *quit = 1; return; }
        /* Alt+F4 must always end the game, also while the menu or an announcement holds it */
        if ((m.message == WM_SYSKEYDOWN && m.wParam == VK_F4) || m.message == WM_CLOSE || (m.message == WM_SYSCOMMAND && (m.wParam & 0xFFF0) == SC_CLOSE)) {
            LOG("Alt+F4 bzw. Schließen erkannt, Spiel wird beendet");
            PostMessageW(m.hwnd, WM_CLOSE, 0, 0); *quit = 1; return;
        }
        if ((m.message >= WM_KEYFIRST && m.message <= WM_KEYLAST) || (m.message >= WM_MOUSEFIRST && m.message <= WM_MOUSELAST) || m.message == WM_INPUT) continue;
        TranslateMessage(&m); DispatchMessageW(&m);
    }
}

/* navigation with key/stick repeat */
typedef struct { int held; DWORD next; } Rep;
static int rep_check(Rep *r, int down)
{
    DWORD now = GetTickCount();
    if (!down) { r->held = 0; return 0; }
    if (!r->held) { r->held = 1; r->next = now + 450; return 1; }
    if ((LONG)(now - r->next) >= 0) { r->next = now + 110; return 1; }
    return 0;
}

static void wait_speech(DWORD maxms, int *quit, int *abort)
{
    DWORD t0 = GetTickCount(); Sleep(120);
    while (g_srv_speaking && GetTickCount() - t0 < maxms) {
        Sleep(15); pump_messages(quit); keys_poll(); pad_poll();
        if (ctrl_alone_released() || pad_pressed(XINPUT_GAMEPAD_B) || key_pressed(VK_ESCAPE)) { *abort = 1; speak_stop(); return; }
        if (*quit) return;
    }
}

static void tone_test(int *quit)
{
    int abort = 0;
    for (int i = 1; i < SMP_COUNT && !abort && !*quit; i++) {
        char b[400]; snprintf(b, sizeof b, "%s. %s", T(g_samples[i].name), T(g_samples[i].help));
        speak(b, 1);
        wait_speech(8000, quit, &abort); if (abort) break;
        double pan = (i == SMP_CURVE_BEEP || i == SMP_STEER || i == SMP_EDGE || i == SMP_OPP_AHEAD || i == SMP_OBSTACLE || i == SMP_WALL) ? -0.8 : 0;
        sample_play(i, pan, 1, 1);
        if (pan != 0) { Sleep(400); sample_play(i, 0.8, 1, 1); }
        DWORD t0 = GetTickCount();
        while (GetTickCount() - t0 < 900) { Sleep(15); pump_messages(quit); keys_poll(); pad_poll(); if (ctrl_alone_released() || pad_pressed(XINPUT_GAMEPAD_B) || key_pressed(VK_ESCAPE)) { abort = 1; break; } }
    }
    if (abort) speak_stop();
    speak(T(TX_TONETEST_END), 0);
}

/* wait until all buttons and keys are up, so nothing leaks into the game */
static void wait_release(void)
{
    int quit = 0;
    /* wait until all buttons and keys are released, so nothing leaks into the game */
    DWORD t0 = GetTickCount();
    for (;;) {
        Sleep(15); pump_messages(&quit); keys_poll(); pad_poll();
        int any = g_pad != 0 || abs(g_lx) > 16000 || abs(g_ly) > 16000;
        for (int k = 8; k < 256 && !any; k++) if (g_keys[k]) any = 1;
        if (quit || !any || GetTickCount() - t0 > 1500) break;
    }
    /* drop any input messages queued meanwhile */
    MSG msg; while (PeekMessageW(&msg, NULL, WM_KEYFIRST, WM_KEYLAST, PM_REMOVE)) {}
    keys_poll(); pad_poll(); g_pad_prev = g_pad; memcpy(g_keys_prev, g_keys, 256);
}

static int menu_run(int first)
{
    Setting saved[NSET]; memcpy(saved, g_set, sizeof saved);
    char savedvoices[2][8][128]; memcpy(savedvoices, g_voices, sizeof savedvoices);
    int saved_output = sv(S_OUTPUT);
    if (!g_srv_ready && !g_srv_dead) srv_wait_ready(8000);
    voices_load();
    LOG("Mod-Menü geöffnet%s", first ? " (Erststart)" : "");
    if (first) focus_game_window();
    int m = M_MAIN, sel = 0, stack_m[4], stack_sel[4], depth = 0, quit = 0, result = -1;
    /* let keys/buttons that opened the menu go up first */
    keys_poll(); pad_poll();
    if (first) menu_announce(m, sel, T(TX_FIRST_INTRO));
    else if (!g_menu_intro_done) { char b[700]; snprintf(b, sizeof b, "%s. %s", T(TX_MENU_TITLE), T(TX_MENU_INTRO)); menu_announce(m, sel, b); }
    else menu_announce(m, sel, T(TX_MENU_TITLE));
    g_menu_intro_done = 1;
    Rep ru = { 0 }, rd = { 0 }, rl = { 0 }, rr = { 0 };
    DWORD t_open = GetTickCount();
    while (result < 0 && !quit) {
        Sleep(15);
        pump_messages(&quit);
        keys_poll(); pad_poll();
        if (ctrl_alone_released()) speak_stop();
        if (g_menu_tone_pending && !g_srv_speaking && GetTickCount() - g_menu_tone_time > 250) {
            sample_play(g_menu_tone_pending, 0, g_menu_tone_vol, 1); g_menu_tone_pending = 0;
        }
        int up = key_down(VK_UP) || (g_pad & XINPUT_GAMEPAD_DPAD_UP) || g_ly > 20000;
        int dn = key_down(VK_DOWN) || (g_pad & XINPUT_GAMEPAD_DPAD_DOWN) || g_ly < -20000;
        int lf = key_down(VK_LEFT) || (g_pad & XINPUT_GAMEPAD_DPAD_LEFT) || g_lx < -20000;
        int rt = key_down(VK_RIGHT) || (g_pad & XINPUT_GAMEPAD_DPAD_RIGHT) || g_lx > 20000;
        int n = menu_count(m);
        const Item *it = menu_item(m, sel);
        if (rep_check(&ru, up)) { sel = (sel + n - 1) % n; sample_play(SMP_MENU, 0, 0.6, 1); menu_announce(m, sel, NULL); continue; }
        if (rep_check(&rd, dn)) { sel = (sel + 1) % n; sample_play(SMP_MENU, 0, 0.6, 1); menu_announce(m, sel, NULL); continue; }
        int dir = rep_check(&rl, lf) ? -1 : rep_check(&rr, rt) ? 1 : 0;
        if (dir && it->kind == IT_SET) {
            Setting *s = &g_set[it->arg]; int old = s->value;
            if (s->type == T_BOOL) s->value = !s->value;
            else if (s->type == T_CHOICE) s->value = (s->value + dir + s->nchoices) % s->nchoices;
            else { s->value += dir * s->step; if (s->value < s->min) s->value = s->min; if (s->value > s->max) s->value = s->max; }
            if (s->value != old) {
                if (it->arg == S_RATE || it->arg == S_VOLUME || it->arg == S_TONEVOL) srv_apply_settings();
                if (it->arg == S_OUTPUT) { srv_restart(); srv_wait_ready(8000); voices_load(); }
                char t[400], v[256]; setting_value_text(it->arg, v, sizeof v);
                if (it->arg == S_OUTPUT && g_srv_output[0] && strcmp(g_srv_output, output_name(s->value))) {
                    /* server fell back */
                    snprintf(t, sizeof t, "%s: %s", v, g_srv_output); speak(t, 1);
                } else if (it->arg == S_OUTPUT && s->value == 2 && g_srv_reader[0]) {
                    snprintf(t, sizeof t, "%s %s %s", v, T(TX_SR_ACTIVE), g_srv_reader); speak(t, 1);
                } else speak(v, 1);
                if (s->tone && sv(S_MENUTONES)) { g_menu_tone_pending = s->tone; g_menu_tone_time = GetTickCount(); g_menu_tone_vol = it->arg == S_OPPVOL ? s->value / 100.0 : 1.0; }
            }
            continue;
        }
        if (dir && it->kind == IT_VOICE) {
            int li = voice_lang_for(it->arg); voice_cycle(li, dir);
            speak_lang(voice_current(li), g_langcodes[li], 1);
            continue;
        }
        int accept = key_pressed(VK_RETURN) || key_pressed(VK_SPACE) || pad_pressed(XINPUT_GAMEPAD_A);
        int back = key_pressed(VK_BACK) || key_pressed(VK_ESCAPE) || pad_pressed(XINPUT_GAMEPAD_B);
        int help = key_pressed(VK_F1) || pad_pressed(XINPUT_GAMEPAD_Y);
        int close = GetTickCount() - t_open > 300 && (key_pressed(VK_F11) || pad_pressed(padbtn_mask[sv(S_PADMENU)]));
        if (help) { speak(T(item_help(it)), 1); continue; }
        if (close) { result = 1; break; }
        if (accept) {
            if (it->kind == IT_SUB) { stack_m[depth] = m; stack_sel[depth] = sel; depth++; m = it->arg; sel = 0; menu_announce(m, sel, T(g_menus[m].title)); }
            else if (it->kind == IT_BACK) { if (depth > 0) { depth--; m = stack_m[depth]; sel = stack_sel[depth]; menu_announce(m, sel, NULL); } }
            else if (it->kind == IT_SET && g_set[it->arg].type == T_BOOL) { g_set[it->arg].value = !g_set[it->arg].value; char v[64]; setting_value_text(it->arg, v, sizeof v); speak(v, 1); }
            else if (it->kind == IT_ACT) {
                switch (it->arg) {
                case ACT_SAVE: result = 1; break;
                case ACT_DISCARD: result = 0; break;
                case ACT_DONATE: speak(T(TX_BROWSER), 1); ShellExecuteA(NULL, "open", "https://buymeacoffee.com/blindretrogamer/", NULL, NULL, SW_SHOWNORMAL); break;
                case ACT_GRYBYX: speak(T(TX_BROWSER), 1); ShellExecuteA(NULL, "open", "https://github.com/grybyx/", NULL, NULL, SW_SHOWNORMAL); break;
                case ACT_TONETEST: tone_test(&quit); break;
                case ACT_CONTROLS: speak(g_controls[0] ? g_controls : T(TX_H_CONTROLS), 1); break;
                }
            }
            continue;
        }
        if (back) {
            if (depth > 0) { depth--; m = stack_m[depth]; sel = stack_sel[depth]; menu_announce(m, sel, NULL); }
            else result = 0;
        }
    }
    if (quit) result = 0;   /* closing the game is no confirmation */
    if (result == 1) { g_menu_seen = 1; settings_save(); g_first_start = 0; speak(T(TX_SAVED), 1); }
    else {
        memcpy(g_set, saved, sizeof saved); memcpy(g_voices, savedvoices, sizeof savedvoices);
        if (sv(S_OUTPUT) != saved_output || g_srv_dead) { srv_restart(); srv_wait_ready(8000); }
        srv_apply_settings();
        speak(T(TX_DISCARDED), 1);
    }
    LOG("Mod-Menü geschlossen: %s", result == 1 ? "gespeichert" : "verworfen");
    if (!quit) wait_release();
    return result == 1;
}
