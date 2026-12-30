// VHRAccess - accessibility mod for Victory Heat Rally (GML part, injected into data.win)
// Speech, tones, settings and the mod menu live in VHRAccess\VHRAccess.dll.

function vh_init()
{
    global.vh_ok = false;
    global.vh_capnow = [];
    global.vh_caplast = [];
    global.vh_capon = true;
    global.vh_de = true;
    global.vh_gl = 7;
    global.vh_ret = { on: false, t0: 0, ok: 0, manual: false };
    global.vh_ctrl = { assist: 0, autoreturn: 1, cmd: 0, err: 0, guard: 0, raw: 0, out: 0, gas: false };
    try
    {
        var _d = program_directory + "VHRAccess\\VHRAccess.dll";
        global.vhf_init = external_define(_d, "vhra_init", dll_cdecl, ty_real, 1, ty_string);
        global.vhf_ready = external_define(_d, "vhra_ready", dll_cdecl, ty_real, 1, ty_real);
        global.vhf_first = external_define(_d, "vhra_firststart", dll_cdecl, ty_real, 0);
        global.vhf_say = external_define(_d, "vhra_say", dll_cdecl, ty_real, 2, ty_string, ty_real);
        global.vhf_stop = external_define(_d, "vhra_stop", dll_cdecl, ty_real, 0);
        global.vhf_speaking = external_define(_d, "vhra_speaking", dll_cdecl, ty_real, 0);
        global.vhf_sample = external_define(_d, "vhra_sample", dll_cdecl, ty_real, 4, ty_real, ty_real, ty_real, ty_real);
        global.vhf_get = external_define(_d, "vhra_get", dll_cdecl, ty_real, 1, ty_string);
        global.vhf_log = external_define(_d, "vhra_log", dll_cdecl, ty_real, 2, ty_string, ty_string);
        global.vhf_setlang = external_define(_d, "vhra_setlang", dll_cdecl, ty_real, 1, ty_real);
        global.vhf_event = external_define(_d, "vhra_event", dll_cdecl, ty_real, 0);
        global.vhf_menu = external_define(_d, "vhra_menu", dll_cdecl, ty_real, 1, ty_real);
        global.vhf_frame = external_define(_d, "vhra_frame", dll_cdecl, ty_real, 1, ty_real);
        global.vhf_shutdown = external_define(_d, "vhra_shutdown", dll_cdecl, ty_real, 0);
        global.vhf_controls = external_define(_d, "vhra_controls", dll_cdecl, ty_real, 2, ty_string, ty_real);
        global.vhf_version = external_define(_d, "vhra_version", dll_cdecl, ty_string, 0);
        external_call(global.vhf_init, program_directory);
        global.vh_ok = true;
    }
    catch (_e)
    {
        show_debug_message("VHRAccess: DLL konnte nicht geladen werden: " + string(_e));
    }
}

function vh_say(_t, _interrupt = true)
{
    if (!global.vh_ok || _t == "")
        return;
    external_call(global.vhf_say, string(_t), _interrupt ? 1 : 0);
}

// text in the language of the game (spoken with a voice of the game language)
function vh_sayg(_t, _interrupt = true)
{
    if (!global.vh_ok || _t == "")
        return;
    external_call(global.vhf_say, string(_t), (_interrupt ? 1 : 0) + 2);
}

// game text plus a mod suffix (position etc.); one utterance if both languages match
function vh_say_item(_game, _suffix, _interrupt = true)
{
    if (!global.vh_ok)
        return;
    if (vh_same_lang())
    {
        var _s = _game;
        if (_suffix != "")
            _s += (_s != "" ? ", " : "") + _suffix;
        vh_sayg(_s, _interrupt);
    }
    else
    {
        if (_game != "")
            vh_sayg(_game, _interrupt);
        if (_suffix != "")
            vh_say(_suffix, _game == "" && _interrupt);
    }
}

function vh_same_lang()
{
    return (global.vh_de && global.vh_gl == 7) || (!global.vh_de && global.vh_gl != 7);
}

function vh_stop()
{
    if (global.vh_ok)
        external_call(global.vhf_stop);
}

function vh_smp(_id, _pan = 0, _vol = 1, _pitch = 1)
{
    if (global.vh_ok)
        external_call(global.vhf_sample, _id, clamp(_pan, -1, 1), _vol, _pitch);
}

function vh_get(_k)
{
    if (!global.vh_ok)
        return 0;
    return external_call(global.vhf_get, _k);
}

function vh_log(_cat, _t)
{
    if (global.vh_ok)
        external_call(global.vhf_log, _cat, string(_t));
}

function vh_tx(_de, _en)
{
    return global.vh_de ? _de : _en;
}

function vh_num(_v, _dec = 0)
{
    var _s = string_format(_v, 1, _dec);
    _s = string_trim(_s);
    if (global.vh_de)
        _s = string_replace(_s, ".", ",");
    return _s;
}

// localized game text, falls back to the key itself
function vh_loc(_key, _col = 0)
{
    if (!is_string(_key))
        return string(_key);
    var _r = undefined;
    try
    {
        _r = get_localized_text(_key, _col);
    }
    catch (_e)
    {
        _r = undefined;
    }
    if (is_undefined(_r) || !is_string(_r) || _r == "")
        return _key;
    return _r;
}

function vh_clean(_t)
{
    var _s = string(_t);
    _s = string_replace_all(_s, "\n", " ");
    _s = string_replace_all(_s, "\r", " ");
    _s = string_replace_all(_s, "  ", " ");
    _s = string_replace_all(_s, "!!", "!");
    return string_trim(_s);
}

// capture of texts drawn by the game's text functions (prepended to them)
function vh_cap(_t, _x, _y)
{
    if (!variable_global_exists("vh_capon") || !global.vh_capon)
        return;
    if (!is_string(_t))
        _t = string(_t);
    if (_t == "" || array_length(global.vh_capnow) > 160)
        return;
    var _o = -1;
    try
    {
        _o = object_index;
    }
    catch (_e)
    {
        _o = -1;
    }
    array_push(global.vh_capnow, { t: _t, x: _x, y: _y, o: _o });
}

// ----------------------------------------------------------------- menu readers
// a reader returns { key, title, item, pos, count, extra } or undefined

function vh_opt_value(_o)
{
    var _v = "";
    try
    {
        switch (_o.type)
        {
            case "num":
                _v = (_o.num == _o.minnum) ? vh_loc(_o.def) : (string(_o.num) + string(_o.unit));
                break;
            case "selection":
            case "toggle":
                _v = vh_loc(_o.labels[_o.num]);
                break;
        }
    }
    catch (_e)
    {
    }
    return _v;
}

function vh_reader_options(_inst)
{
    var _r = undefined;
    with (_inst)
    {
        if (!variable_instance_exists(id, "options") || !variable_instance_exists(id, "sel") || !is_array(options) || array_length(options) == 0)
            break;
        var _s = clamp(sel, 0, array_length(options) - 1);
        var _o = options[_s];
        if (!is_struct(_o) || !variable_struct_exists(_o, "tag"))
            break;
        var _item = vh_loc(_o.tag);
        var _v = vh_opt_value(_o);
        if (_v != "")
            _item += ": " + _v;
        var _ok = true;
        try
        {
            if (_o.cond != -4)
                _ok = _o.cond();
        }
        catch (_e)
        {
        }
        var _extra = _ok ? "" : vh_tx("nicht verfügbar", "not available");
        var _title = "";
        if (object_index == parent_pausemenu || object_is_ancestor(object_index, parent_pausemenu))
            _title = (global.finished || (is_struct(global.vh_race) && global.vh_race.finish)) ? vh_tx("Rennen vorbei", "Race over") : vh_tx("Pause", "Pause");
        else if (variable_instance_exists(id, "logo") && is_string(logo))
            _title = vh_loc(logo);
        else
            _title = vh_tx("Menü", "Menu");
        _r = { key: "opt" + string(id), title: _title, item: _item, pos: _s + 1, count: array_length(options), extra: _extra };
    }
    return _r;
}

function vh_reader_optionsmenu()
{
    if (!instance_exists(obj_options_menu))
        return undefined;
    var _r = undefined;
    with (obj_options_menu)
    {
        if (input_remap)
            break;
        var _m = menu_current;
        var _s = clamp(_m.sel, 0, array_length(_m.options) - 1);
        var _o = _m.options[_s];
        var _item = vh_loc(_o.label);
        var _v = "";
        switch (_o.type)
        {
            case "submenu":
                _v = vh_tx("Untermenü", "submenu");
                break;
            case "toggle":
            case "option":
                try
                {
                    _v = vh_loc(_o.options[_o.val]);
                }
                catch (_e)
                {
                    _v = string(_o.val);
                }
                break;
            case "slider":
                _v = string(round(((_o.val - _o.minmax[0]) / max(0.0001, _o.minmax[1] - _o.minmax[0])) * 100)) + " " + vh_tx("Prozent", "percent");
                break;
            case "numslider":
                _v = vh_num(_o.val, 0);
                break;
        }
        if (_v != "")
            _item += ": " + _v;
        var _title = vh_loc("Options");
        if (_m != menu)
        {
            for (var _i = 0; _i < array_length(menu.options); _i++)
            {
                var _p = menu.options[_i];
                if (variable_struct_exists(_p, "submenu") && _p.submenu == _m)
                    _title = vh_loc(_p.label);
            }
        }
        _r = { key: "options" + _title, title: _title, item: _item, pos: _s + 1, count: array_length(_m.options), extra: "" };
    }
    return _r;
}

function vh_reader_prompt()
{
    var _r = undefined;
    with (obj_dialog_box)
    {
        if (!variable_instance_exists(id, "box") || !is_struct(box) || box.type != 1)
            continue;
        var _s = clamp(box.sel, 0, array_length(box.options) - 1);
        _r = { key: "prompt" + string(id), title: vh_clean(box.prompt), item: vh_clean(box.options[_s]), pos: _s + 1, count: array_length(box.options), extra: "" };
    }
    return _r;
}

function vh_env_name(_e)
{
    var _names = ["Baytona Beach", "Lavendel Forest", "Cayenne Canyon", "Waku Land", "Baytona Speedway", "Bikini Cove", "Mount Agedashi", "Java Jungle", "Frostbite Harbor", "Danger County", "Downtown Baytona", "Fort Loggins"];
    if (_e >= 0 && _e < array_length(_names))
        return _names[_e];
    return string(_e);
}

function vh_reader_trackmenu()
{
    if (!instance_exists(obj_track_menu) || instance_exists(parent_config) || instance_exists(obj_carsel) || instance_exists(obj_ghostmenu))
        return undefined;
    var _r = undefined;
    with (obj_track_menu)
    {
        if (menu == 0)
        {
            var _env = current_node.environment;
            var _item = vh_env_name(_env);
            if (!environment_unlocked[_env])
                _item += ", " + vh_tx("gesperrt", "locked");
            _r = { key: "stage", title: vh_loc("Stage Select"), item: _item, pos: node_index + 1, count: array_length(globe_node), extra: "" };
        }
        else if (menu == 1)
        {
            var _item = track_unlocked ? obj_track.track_data.display_name : vh_tx("gesperrt", "locked");
            var _extra = "";
            if (track_unlocked && obj_main.gamemode == 2)
            {
                try
                {
                    _extra = vh_loc("Best Time") + ": " + frametime_to_string(obj_track.track_data.best_time);
                }
                catch (_e)
                {
                }
            }
            var _n = 0;
            var _p = 0;
            var _list = obj_main.track[current_node.environment];
            for (var _i = 0; _i < array_length(_list); _i++)
            {
                if (_list[_i].event)
                    continue;
                _n++;
                if (_i == track_index)
                    _p = _n;
            }
            _r = { key: "track" + string(current_node.environment), title: vh_env_name(current_node.environment), item: _item, pos: _p, count: _n, extra: _extra };
        }
        else if (menu == 2)
        {
            var _t = ["RIVAL GHOST: " + ghost_text[ghost_sel], "START TIME TRIAL", "WATCH GHOST REPLAY"];
            _r = { key: "ghostrep", title: vh_tx("Zeitfahren", "Time trial"), item: _t[clamp(replay_sel, 0, 2)], pos: replay_sel + 1, count: 3, extra: "" };
        }
    }
    return _r;
}

function vh_reader_carsel()
{
    if (!instance_exists(obj_carsel))
        return undefined;
    var _r = undefined;
    with (obj_carsel)
    {
        if (mode == 0)
        {
            var _name = "";
            var _unl = true;
            try
            {
                _unl = unlockable_check(current_car.unlockable);
                _name = current_car.drivername;
            }
            catch (_e)
            {
            }
            var _item = _unl ? _name : vh_tx("gesperrt", "locked");
            var _extra = "";
            if (_unl)
            {
                try
                {
                    var _c = current_car;
                    var _st = [clamp((_c.boostpower - 0.5) / 0.8, 0, 1), clamp((_c.weight - 7) / 5, 0, 1), clamp((_c.maxspd_gear_2 - 19) / 2.7, 0, 1), clamp((_c.accel - 0.025) / 0.12, 0, 1), clamp((_c.handling - 0.7) / 1.2, 0, 1)];
                    var _lab = ["POWER", "WEIGHT", "SPEED", "ACCEL", "HANDLING"];
                    for (var _i = 0; _i < 5; _i++)
                        _extra += (_i > 0 ? ", " : "") + vh_loc(_lab[_i]) + " " + string(round(_st[_i] * 10));
                }
                catch (_e)
                {
                }
            }
            _r = { key: "driver", title: vh_loc("Driver Select"), item: _item, pos: sel + 1, count: 12, extra: _extra };
        }
        else if (mode == 2)
        {
            var _labs = ["Springs", "Tires", "Paint"];
            var _tm = clamp(tuning_mode, 0, 2);
            var _v = "";
            var _sp = ["Soft", "Standard", "Stiff"];
            var _ti = ["Drift", "Sport", "Grip"];
            if (_tm == 0)
                _v = vh_loc(_sp[springsel]);
            else if (_tm == 1)
                _v = vh_loc(_ti[tiresel]);
            else
            {
                _v = vh_tx("Farbe ", "Color ") + string(colorindex + 1);
                try
                {
                    if (colorindex > 0 && !unlockable_check(current_car.paint_unlock + (colorindex - 1)))
                        _v += ", " + vh_tx("gesperrt", "locked");
                }
                catch (_e)
                {
                }
            }
            _r = { key: "tune" + string(_tm), title: vh_loc("Tuning"), item: vh_loc(_labs[_tm]) + ": " + _v, pos: _tm + 1, count: 3, extra: "" };
        }
    }
    return _r;
}

function vh_reader_mainmenu()
{
    if (!instance_exists(obj_mainmenu))
        return undefined;
    var _r = undefined;
    with (obj_mainmenu)
    {
        if (prompt)
            break;
        var _m = modulo(sel, orbs);
        _r = { key: "mainmenu", title: vh_loc("Main Menu"), item: vh_loc(mode_text[_m]), pos: _m + 1, count: orbs, extra: "" };
    }
    return _r;
}

function vh_reader_title()
{
    if (!instance_exists(obj_titleScreen))
        return undefined;
    var _r = undefined;
    with (obj_titleScreen)
    {
        if (shakedownX != 0)
        {
            _r = { key: "titleintro", title: "Victory Heat Rally", item: vh_tx("A oder Eingabe drücken", "Press A or Enter"), pos: 0, count: 0, extra: "" };
            break;
        }
        _r = { key: "title", title: vh_tx("Titelmenü", "Title menu"), item: vh_loc(selecttxt[sel]), pos: sel + 1, count: array_length(selecttxt), extra: "" };
    }
    return _r;
}

function vh_reader_profile()
{
    if (!instance_exists(obj_driver_profile_menu))
        return undefined;
    var _r = undefined;
    with (obj_driver_profile_menu)
    {
        var _m = modulo(sel, orbs);
        var _item = profile_exists[_m] ? global.options.profile_names[_m] : vh_loc("NO DATA");
        _r = { key: "profile", title: vh_loc("Data Select"), item: vh_tx("Spielstand ", "Save slot ") + string(_m + 1) + ": " + _item, pos: _m + 1, count: orbs, extra: "" };
    }
    return _r;
}

function vh_reader_arcade()
{
    if (!instance_exists(obj_arcade_gp_menu) || instance_exists(obj_carsel))
        return undefined;
    var _r = undefined;
    with (obj_arcade_gp_menu)
    {
        if (menu == "Class Select")
        {
            var _cls = ["Class 1", "Class 2", "Class 3"];
            var _item = vh_tx("Gruppe ", "Group ") + string(sel[0] + 1);
            if ((sel[0] == 1 && !unlockable_check(32)) || (sel[0] == 2 && !unlockable_check(33)))
                _item += ", " + vh_tx("gesperrt", "locked");
            _r = { key: "arcclass", title: vh_loc("Group Select"), item: _item, pos: sel[0] + 1, count: 3, extra: "" };
        }
        else if (menu == "GP Select")
        {
            var _item = vh_tx("Grand Prix ", "Grand Prix ") + string(sel[1] + 1);
            try
            {
                var _gp = obj_race_manager.arcade_gp[(class * 3) + sel[1]];
                if (is_struct(_gp) && variable_struct_exists(_gp, "name"))
                    _item = _gp.name;
            }
            catch (_e)
            {
            }
            _r = { key: "arcgp" + string(class), title: vh_loc("Course Select"), item: _item, pos: sel[1] + 1, count: 3, extra: "" };
        }
    }
    return _r;
}


function vh_yesno(_b)
{
    return _b ? vh_loc("Yes") : vh_loc("No");
}

// save slot registration / deletion (obj_save_terminal)
function vh_reader_terminal()
{
    if (!instance_exists(obj_save_terminal))
        return undefined;
    var _r = undefined;
    with (obj_save_terminal)
    {
        switch (state)
        {
            case "deleteprompt":
                _r = { key: "term_del", title: vh_loc("Delete data?"), item: vh_yesno(sel), pos: 0, count: 0, extra: "" };
                break;
            case "reallydelete":
                _r = { key: "term_del2", title: vh_loc("Are you sure?"), item: vh_yesno(sel), pos: 0, count: 0, extra: "" };
                break;
            case "registerprompt":
                _r = { key: "term_reg", title: vh_loc("No data in this slot.") + " " + vh_loc("Register new?"), item: vh_yesno(sel), pos: 0, count: 0, extra: "" };
                break;
            case "registername":
                var _c = vk_string[vk_index];
                if (_c == " ")
                    _c = vh_tx("Leerzeichen", "space");
                var _name = vk_string[0] + vk_string[1] + vk_string[2] + vk_string[3] + vk_string[4];
                _r = { key: "term_name", title: vh_loc("Enter Name") + ". " + vh_tx("Hoch und runter ändern den Buchstaben, links und rechts wechseln die Stelle, A übernimmt.", "Up and down change the letter, left and right change the position, A confirms."), item: _c, pos: vk_index + 1, count: 5, extra: "" };
                if (variable_global_exists("vh_term_name") && global.vh_term_name != _name && global.vh_term_idx == vk_index)
                    _r.item = _c;
                global.vh_term_name = _name;
                global.vh_term_idx = vk_index;
                break;
            case "registercheck":
                _r = { key: "term_check", title: vh_loc("Is this ok?") + " " + string(obj_driver_profile_menu.profile_name), item: vh_yesno(sel), pos: 0, count: 0, extra: "" };
                break;
            case "registerOK":
                _r = { key: "term_ok", title: "", item: vh_loc("Save data registered!"), pos: 0, count: 0, extra: "" };
                break;
            case "deleteOK":
                _r = { key: "term_delok", title: "", item: vh_loc("Save deleted."), pos: 0, count: 0, extra: "" };
                break;
        }
    }
    return _r;
}

// championship: group and tour selection on the globe (obj_tour_menu)
function vh_reader_tourmenu()
{
    if (!instance_exists(obj_tour_menu) || instance_exists(obj_cutscene))
        return undefined;
    var _r = undefined;
    with (obj_tour_menu)
    {
        var _gnames = ["Group Alpha", "Group EX", "Group Z", "Rally Mania"];
        if (sel_mode == 1)
        {
            var _g = clamp(group_sel, 0, array_length(groups) - 1);
            var _item = vh_loc(_gnames[min(_g, 3)]);
            if (!groups[_g].unlocked)
                _item += ", " + vh_tx("gesperrt", "locked");
            if (ready_funk)
                _item += ". " + vh_tx("A startet Rally Mania, B zurück.", "A starts Rally Mania, B back.");
            _r = { key: "tourgroup", title: vh_tx("Meisterschaft, Gruppe wählen", "Championship, choose group"), item: _item, pos: _g + 1, count: array_length(groups), extra: "" };
        }
        else if (sel_mode == 3)
        {
            var _t = tours[group_sel][clamp(tour_sel, 0, 2)];
            _r = { key: "tour" + string(group_sel), title: vh_loc(_gnames[min(group_sel, 3)]) + vh_tx(", Tour wählen", ", choose tour"), item: vh_loc(_t.name), pos: tour_sel + 1, count: 3, extra: "" };
        }
        else
            _r = { key: "tourwait", title: "", item: "", pos: 0, count: 0, extra: "" };
    }
    return _r;
}

function vh_event_type_name(_t)
{
    switch (_t)
    {
        case 4: return vh_tx("Rundkurs-Rennen", "Circuit race");
        case 15: return vh_tx("Rallye", "Rally");
        case 17: return vh_tx("Rivalen-Duell", "Rival battle");
        case 11: return "Grand Prix";
        case 0: return vh_tx("Prüfung: Crash-Kurs", "Challenge: Crash Course");
        case 1: return vh_tx("Prüfung: Hindernis-Rausch", "Challenge: Obstacle Rush");
        case 2: return vh_tx("Prüfung: Boost-Tore", "Challenge: Boost Gates");
        case 5: return vh_tx("Prüfung: Zeitrennen", "Challenge: Time Attack");
        case 6: return vh_tx("Prüfung: Slalom", "Challenge: Slalom");
        case 7: return vh_tx("Prüfung: Drift-Angriff", "Challenge: Drift Attack");
        case 8: return vh_tx("Prüfung: Überhol-Wettbewerb", "Challenge: Passing Contest");
    }
    return vh_tx("Event", "Event");
}

function vh_event_text(_ev)
{
    var _s = "";
    try
    {
        if (_ev.type == 11)
            _s = vh_loc(_ev.name);
        else
            _s = obj_main.track[_ev.track_environment][_ev.track_index].display_name;
        _s += ", " + vh_event_type_name(_ev.type) + ", " + vh_env_name(_ev.track_environment);
        if (_ev.type != 17)
        {
            var _m = 0;
            for (var _i = 0; _i < 3; _i++)
            {
                if (_ev.medal & (1 << _i))
                    _m++;
            }
            _s += ", " + string(_m) + vh_tx(" von 3 Medaillen", " of 3 medals");
        }
    }
    catch (_e)
    {
        _s = string(_ev.name);
    }
    return _s;
}

// championship map: the truck drives from event to event (obj_overworld_truck)
function vh_reader_overworld()
{
    if (!instance_exists(obj_overworld_truck) || instance_exists(obj_cutscene))
        return undefined;
    var _r = undefined;
    with (obj_overworld_truck)
    {
        if (state == 3 && current_event != -4)
        {
            var _tm = layer_tilemap_get_id(layer_get_id("Tile_Road_Layer"));
            var _dirs = "";
            var _nd = [vh_tx("links", "left"), vh_tx("rechts", "right"), vh_tx("hoch", "up"), vh_tx("runter", "down")];
            for (var _k = 0; _k < 4; _k++)
            {
                var _d = (_k == 0 || _k == 2) ? -1 : 1;
                var _hor = _k < 2;
                var _tx = (x div 32) + (_hor ? (2 * _d) : 0);
                var _ty = (y div 32) + (_hor ? 0 : (2 * _d));
                var _tile = tile_get_index(tilemap_get(_tm, _tx, _ty));
                var _ok = false;
                if (_tile > 5)
                {
                    if (_hor)
                        _ok = (_tile % 6) == 0 || (_tile > 1 && corner[_tile % 6].hori != _d);
                    else
                        _ok = (_tile % 6) == 1 || (_tile > 1 && corner[_tile % 6].veri != _d);
                }
                if (_ok)
                {
                    var _ex = instance_position(_tx * 32, _ty * 32, obj_event_exit);
                    _dirs += (_dirs != "" ? ", " : "") + _nd[_k];
                    if (_ex)
                        _dirs += (_ex.advance > 0) ? vh_tx(" zur nächsten Tour", " to next tour") : vh_tx(" zur vorigen Tour", " to previous tour");
                }
            }
            var _extra = vh_tx("Wege: ", "Roads: ") + ((_dirs != "") ? _dirs : vh_tx("keine", "none")) + vh_tx(". A wählt das Event.", ". A selects the event.");
            _r = { key: "owmap" + string(tour_name), title: vh_loc(tour_name) + vh_tx(", Karte", ", map"), item: vh_event_text(current_event), pos: 0, count: 0, extra: _extra };
        }
        else if (state == 6 && current_event != -4)
        {
            var _x = "";
            if (current_event.type == 4 || current_event.type == 15)
            {
                try
                {
                    _x = vh_tx("Bestzeit ", "Best time ") + frametime_to_string(current_event.besttime) + ". ";
                }
                catch (_e)
                {
                }
            }
            _r = { key: "owevent", title: vh_tx("Event", "Event"), item: vh_event_text(current_event), pos: 0, count: 0, extra: _x + vh_tx("A startet, B zurück.", "A starts, B back.") };
        }
        else
            _r = { key: "owmove", title: "", item: "", pos: 0, count: 0, extra: "" };
    }
    return _r;
}

function vh_current_reader()
{
    var _r = vh_reader_prompt();
    if (!is_undefined(_r))
        return _r;
    _r = vh_reader_optionsmenu();
    if (!is_undefined(_r))
        return _r;
    _r = vh_reader_terminal();
    if (!is_undefined(_r))
        return _r;
    _r = vh_reader_tourmenu();
    if (!is_undefined(_r))
        return _r;
    _r = vh_reader_overworld();
    if (!is_undefined(_r))
        return _r;
    var _parents = [parent_pausemenu, parent_config, obj_ghostmenu];
    for (var _i = 0; _i < array_length(_parents); _i++)
    {
        if (instance_exists(_parents[_i]))
        {
            var _inst = instance_find(_parents[_i], 0);
            if (instance_exists(_inst) && (!variable_instance_exists(_inst, "inactive") || !_inst.inactive))
            {
                _r = vh_reader_options(_inst);
                if (!is_undefined(_r))
                    return _r;
            }
        }
    }
    _r = vh_reader_carsel();
    if (!is_undefined(_r))
        return _r;
    _r = vh_reader_trackmenu();
    if (!is_undefined(_r))
        return _r;
    _r = vh_reader_arcade();
    if (!is_undefined(_r))
        return _r;
    _r = vh_reader_mainmenu();
    if (!is_undefined(_r))
        return _r;
    _r = vh_reader_profile();
    if (!is_undefined(_r))
        return _r;
    _r = vh_reader_title();
    return _r;
}

function vh_pos_text(_r)
{
    if (_r.count <= 1)
        return "";
    return string(_r.pos) + vh_tx(" von ", " of ") + string(_r.count);
}

function vh_announce_reader(_r, _with_title)
{
    if (_r.item == "" && (!_with_title || _r.title == ""))
        return;
    var _suffix = vh_pos_text(_r);
    var _game = _r.item;
    if (_with_title && _r.title != "")
    {
        var _lc = string_char_at(_r.title, string_length(_r.title));
        _game = _r.title + ((_lc == "?" || _lc == "!" || _lc == "." || _lc == ":") ? " " : ". ") + _game;
    }
    vh_say_item(_game, _suffix, true);
    if (_r.extra != "")
        vh_sayg(_r.extra, false);
    vh_log("menue", "Ansage: " + _game + " | " + _suffix + " | " + _r.extra + " [" + _r.key + "]");
}

// ----------------------------------------------------------------- texts: dialogs, cutscenes, hints
function vh_dialog_texts(_st)
{
    // info boxes
    with (obj_dialog_box)
    {
        if (!variable_instance_exists(id, "box") || !is_struct(box) || box.type != 0)
            continue;
        var _t = vh_clean(box.text);
        var _k = string(id);
        if (_t != "" && (!variable_struct_exists(_st.boxes, _k) || variable_struct_get(_st.boxes, _k) != _t))
        {
            variable_struct_set(_st.boxes, _k, _t);
            if (vh_get("ReadDialogs"))
                vh_sayg(_t, false);
            vh_log("texte", "Infofenster: " + _t);
        }
    }
    // cutscenes (Sally, Chief ...)
    if (instance_exists(obj_cutscene))
    {
        with (obj_cutscene)
        {
            if (!textbox_pause && cutscene_text != "" && cutscene_text != _st.cut)
            {
                _st.cut = cutscene_text;
                var _t = vh_clean(cutscene_text);
                var _sp = string_trim(textbox_speaker);
                if (vh_get("ReadDialogs"))
                    vh_sayg((_sp != "" ? (_sp + ": ") : "") + _t, true);
                vh_log("texte", "Dialog " + _sp + ": " + _t);
            }
        }
    }
    else
        _st.cut = "";
}

// ----------------------------------------------------------------- generic fallback for unknown screens
function vh_cap_key(_c)
{
    return _c.t + "@" + string(round(_c.y / 4));
}

function vh_generic(_st, _claimed, _race)
{
    var _list = global.vh_caplast;
    var _n = array_length(_list);
    var _set = {};
    var _texts = [];
    var _allowed = [obj_heat_message, obj_objective_text, obj_unlock_message, obj_chief, obj_chief_tutorial, obj_tutorialHUD, obj_goforbonus, obj_rankout, obj_continue_countdown, obj_results, obj_cup_ranking, obj_cup_fail_standings, obj_newchallenger, obj_congrats, obj_vhncongrats, obj_gameovertext, obj_start_judgement, obj_end_judgement, obj_score_text];
    for (var _i = 0; _i < _n; _i++)
    {
        var _c = _list[_i];
        if (_race && !array_contains(_allowed, _c.o))
            continue;
        var _t = vh_clean(_c.t);
        if (_t == "" || string_length(_t) < 2)
            continue;
        var _digits = string_length(string_digits(_t));
        if (_digits > (string_length(_t) * 0.5))
            continue;
        if (variable_struct_exists(_set, _t))
            continue;
        variable_struct_set(_set, _t, true);
        array_push(_texts, { t: _t, x: _c.x, y: _c.y });
    }
    array_sort(_texts, function(_a, _b)
    {
        if (abs(_a.y - _b.y) > 6)
            return _a.y - _b.y;
        return _a.x - _b.x;
    });
    global.vh_screen = _texts;
    var _enabled = _race ? vh_get("ReadHints") : (vh_get("ReadOtherTexts") && vh_get("ReadMenus"));
    if (_claimed || !_enabled)
    {
        _st.gen_prev = _set;
        _st.gen_pending = [];
        return;
    }
    // texts that are new compared with the last frame
    var _new = [];
    for (var _i = 0; _i < array_length(_texts); _i++)
    {
        if (!variable_struct_exists(_st.gen_prev, _texts[_i].t) && !variable_struct_exists(_st.gen_spoken, _texts[_i].t))
            array_push(_new, _texts[_i].t);
    }
    _st.gen_prev = _set;
    if (array_length(_new) > 0)
    {
        for (var _i = 0; _i < array_length(_new); _i++)
            array_push(_st.gen_pending, _new[_i]);
        _st.gen_time = current_time;
    }
    // speak after the screen has been calm for 250 ms
    if (array_length(_st.gen_pending) > 0 && (current_time - _st.gen_time) > 250)
    {
        var _out = "";
        var _cnt = 0;
        for (var _i = 0; _i < array_length(_st.gen_pending) && _cnt < 10; _i++)
        {
            var _t = _st.gen_pending[_i];
            if (!variable_struct_exists(_set, _t))
                continue;
            _out += (_out != "" ? ". " : "") + _t;
            variable_struct_set(_st.gen_spoken, _t, current_time);
            _cnt++;
        }
        _st.gen_pending = [];
        if (_out != "")
        {
            vh_sayg(_out, false);
            vh_log("texte", "Bildschirm: " + _out);
        }
    }
    // forget spoken texts after 6 seconds (blinking texts are not repeated)
    var _keys = variable_struct_get_names(_st.gen_spoken);
    for (var _i = 0; _i < array_length(_keys); _i++)
    {
        if (current_time - variable_struct_get(_st.gen_spoken, _keys[_i]) > 6000 && !variable_struct_exists(_set, _keys[_i]))
            variable_struct_remove(_st.gen_spoken, _keys[_i]);
    }
}

function vh_read_screen()
{
    var _s = "";
    if (variable_global_exists("vh_screen"))
    {
        for (var _i = 0; _i < array_length(global.vh_screen) && _i < 25; _i++)
            _s += (_s != "" ? ". " : "") + global.vh_screen[_i].t;
    }
    if (_s == "")
        vh_say(vh_tx("Kein Text auf dem Bildschirm.", "No text on screen."), true);
    else
        vh_sayg(_s, true);
}

// ----------------------------------------------------------------- controller hook (called in obj_controller Begin Step)
function vh_ctrl_hook()
{
    if (!variable_global_exists("vh_ok") || !global.vh_ok)
        return;
    if (vh_area_paused("hook"))
        return;
    try
    {
        vh_ctrl_hook_inner();
    }
    catch (_e)
    {
        vh_err(_e, "hook");
    }
}

function vh_ctrl_hook_inner()
{
    if (!variable_instance_exists(id, "target") || !variable_instance_exists(id, "obj") || !is_struct(obj))
        return;
    if ((variable_instance_exists(id, "playback") && playback) || !instance_exists(target))
        return;
    if (!variable_instance_exists(target, "playernum") || target.playernum != 0 || target.ghost)
        return;
    var _raw = obj.lstick.x;
    global.vh_ctrl.raw = _raw;
    global.vh_ctrl.out = _raw;
    global.vh_ctrl.gas = (obj.input & input_get_bitmask("gas")) != 0;
    var _r = global.vh_ret;
    var _cmd = global.vh_ctrl.cmd;
    if (_r.on)
    {
        if (abs(_raw) > 0.55 && !_r.wait_release)
        {
            _r.on = false;
            vh_say(vh_tx("Rückführung abgebrochen.", "Return cancelled."), true);
            vh_log("rennen", "Rückführung durch eigene Lenkung abgebrochen");
            return;
        }
        if (abs(_raw) < 0.3)
            _r.wait_release = false;
        obj.lstick.x = clamp(_cmd, -1, 1);
        global.vh_ctrl.out = obj.lstick.x;
        obj.input = obj.input | input_get_bitmask("gas");
        obj.input = obj.input & ~input_get_bitmask("brake");
        return;
    }
    // oversteer guard: takes away steering that turns the car further away from the right direction
    var _e = global.vh_ctrl.err;
    if (global.vh_ctrl.guard && (_raw * _e) > 0 && abs(_e) < 150)
    {
        _raw *= clamp(1 - ((abs(_e) - 2) / 6), 0, 1);
        obj.lstick.x = _raw;
        global.vh_ctrl.out = _raw;
    }
    var _a = global.vh_ctrl.assist / 100;
    if (_a > 0)
    {
        obj.lstick.x = clamp((_raw * (1 - _a)) + (clamp(_cmd, -1, 1) * _a), -1, 1);
        global.vh_ctrl.out = obj.lstick.x;
    }
}

// name of the key or button the game currently uses for an action
function vh_binding(_verb, _pad)
{
    var _out = "";
    try
    {
        var _s = ds_map_find_value(obj_main.input_map, _verb);
        var _list = ds_map_find_value(_pad ? _s.gamepad_map : _s.keyboard_map, "Default");
        for (var _i = 0; _i < array_length(_list) && _out == ""; _i++)
        {
            var _b = _list[_i];
            if (_pad)
            {
                if (_b.device != 1)
                    continue;
                var _names = ["A", "B", "X", "Y", "LB", "RB", "LT", "RT", vh_tx("Ansicht", "View"), "Start", vh_tx("linker Stick gedrückt", "left stick click"), vh_tx("rechter Stick gedrückt", "right stick click")];
                var _k = _b.input - 32769;
                if (_k >= 0 && _k < array_length(_names))
                    _out = _names[_k];
            }
            else
            {
                var _c = _b.input;
                if ((_c >= 65 && _c <= 90) || (_c >= 48 && _c <= 57))
                    _out = chr(_c);
                else if (_c == 32)
                    _out = vh_tx("Leertaste", "Space");
                else if (_c == 27)
                    _out = "Escape";
                else if (_c == 13)
                    _out = vh_tx("Eingabe", "Enter");
                else if (_c == 16)
                    _out = vh_tx("Umschalt", "Shift");
                else if (_c == 17)
                    _out = vh_tx("Strg", "Ctrl");
            }
        }
    }
    catch (_e)
    {
        _out = "";
    }
    return (_out == "") ? vh_tx("nicht erkannt", "not detected") : _out;
}

function vh_controls_text()
{
    var _pad = false;
    for (var _i = 0; _i < 12; _i++)
    {
        if (gamepad_is_connected(_i))
            _pad = true;
    }
    var _s = _pad ? vh_tx("Steuerung mit dem Controller. Linker Stick: lenken, nur links und rechts. ", "Controls with the controller. Left stick: steer, left and right only. ") : vh_tx("Steuerung mit der Tastatur. Pfeil links und rechts: lenken. ", "Controls with the keyboard. Left and right arrow: steer. ");
    _s += vh_tx("Gas: ", "Accelerate: ") + vh_binding("gas", _pad) + vh_tx(", gedrückt halten. Bremse: ", ", hold it. Brake: ") + vh_binding("brake", _pad) + ". Drift: " + vh_binding("drift", _pad) + vh_tx(", in Kurven beim Lenken halten. Blick nach hinten: ", ", hold while steering through curves. Look back: ") + vh_binding("lookback", _pad) + ". Pause: " + vh_binding("pause", _pad) + ". ";
    _s += vh_tx("Das Auto behält seine Richtung, wenn du den Stick loslässt. Deshalb kurz lenken und loslassen. ", "The car keeps its direction when you release the stick. So steer briefly and let go. ");
    _s += vh_tx("Der Lenkton kommt von der Seite, zu der du lenken sollst. Wird er still, sofort loslassen. ", "The steering tone comes from the side you should steer to. When it stops, let go at once. ");
    _s += _pad ? vh_tx("Linken Stick drücken: zurück zur Strecke. Rechten Stick drücken: Status. Ansicht-Taste: Mod-Menü.", "Click the left stick: back to the track. Click the right stick: status. View button: mod menu.") : vh_tx("F8: zurück zur Strecke. F5: Status. F11: Mod-Menü.", "F8: back to the track. F5: status. F11: mod menu.");
    return _s;
}

// hands the current text to the DLL (for the mod menu); _first = before a race: spoken once, the game waits for a key
function vh_controls(_first)
{
    if (global.vh_ok)
        external_call(global.vhf_controls, vh_controls_text(), _first ? 1 : 0);
}

// ----------------------------------------------------------------- main step of the mod object
function vh_step(st)
{
    // game language
    var _gl = global.vh_gl;
    if (instance_exists(obj_main))
        _gl = obj_main.text_lang;
    if (_gl != global.vh_gl)
    {
        external_call(global.vhf_setlang, _gl);
        global.vh_gl = _gl;
        global.vh_de = vh_get("ModLangGerman");
        if ((current_time - st.started) > 5000)
        {
            var _names = vh_tx("Sprache des Spiels: ", "Game language: ");
            switch (_gl)
            {
                case 7: _names += vh_tx("Deutsch", "German"); break;
                case 6: _names += vh_tx("Spanisch", "Spanish"); break;
                case 8: _names += vh_tx("Japanisch", "Japanese"); break;
                case 9: _names += vh_tx("Französisch", "French"); break;
                case 10: _names += vh_tx("Portugiesisch", "Portuguese"); break;
                default: _names += vh_tx("Englisch", "English"); break;
            }
            vh_say(_names, false);
        }
    }
    // keep the text of the menu entry "announce controls" up to date
    if (!variable_struct_exists(st, "rm") || st.rm != room)
    {
        st.rm = room;
        vh_controls(false);
    }
    external_call(global.vhf_frame, 0);
    var _in_race = instance_exists(obj_main) && room == rm_main && instance_exists(vh_player_car()) && !obj_main.pause && !instance_exists(parent_pausemenu);
    // events from the DLL (keys, controller buttons)
    var _e = external_call(global.vhf_event);
    var _guard = 0;
    while (_e != 0 && _guard < 16)
    {
        _guard++;
        switch (_e)
        {
            case 1:
                if (_in_race)
                    vh_race_status();
                else if (!is_undefined(st.cur))
                    vh_announce_reader(st.cur, true);
                else
                    vh_read_screen();
                break;
            case 2:
                vh_race_surround();
                break;
            case 3:
                if (_in_race)
                    vh_return_start(true);
                else
                    vh_say(vh_tx("Nur im Rennen.", "Only during a race."), true);
                break;
            case 4:
                vh_read_screen();
                break;
            case 5:
                if (!is_undefined(st.cur))
                    vh_announce_reader(st.cur, true);
                else
                    vh_read_screen();
                break;
            case 6:
                vh_say(vh_tx("Tasten: Umschalt F4 Steuerung des Spiels. F2 Bildschirm vorlesen. F3 Auswahl wiederholen. F5 Status, Umschalt F5 Gegner in der Nähe. F6 nächste Kurven. F7 Sprechtempo. F8 zurück zur Strecke. F9 letzte Ansage wiederholen. F10 oder Strg Sprache stoppen. F11 Mod-Menü. F12 Markierung im Protokoll. Controller: Ansicht-Taste Mod-Menü, rechter Stick Status, linker Stick zurück zur Strecke.", "Keys: Shift F4 game controls. F2 read screen. F3 repeat selection. F5 status, Shift F5 nearby opponents. F6 next curves. F7 speech rate. F8 back to track. F9 repeat last. F10 or Ctrl stop speech. F11 mod menu. F12 mark in log. Controller: View button mod menu, right stick status, left stick back to track."), true);
                break;
            case 12:
                vh_say(vh_controls_text(), true);
                break;
            case 7:
                vh_log("log", "MARKIERUNG durch Spieler, Raum " + room_get_name(room));
                vh_say(vh_tx("Markiert.", "Marked."), true);
                break;
            case 8:
                var _s = "Raum " + room_get_name(room) + ", Instanzen:";
                with (all)
                    _s += " " + object_get_name(object_index);
                vh_log("diagnose", _s);
                for (var _i = 0; _i < array_length(global.vh_screen); _i++)
                    vh_log("diagnose", "Text " + string(round(global.vh_screen[_i].x)) + "," + string(round(global.vh_screen[_i].y)) + ": " + global.vh_screen[_i].t);
                vh_say(vh_tx("Szene protokolliert.", "Scene logged."), true);
                break;
            case 9:
                global.vh_de = vh_get("ModLangGerman");
                break;
            case 10:
                vh_track_info();
                break;
            case 11:
                vh_say(vh_tx("Den Tontest findest du im Mod-Menü unter Töne und Lautstärke.", "The tone test is in the mod menu under Tones and volume."), true);
                break;
        }
        _e = external_call(global.vhf_event);
    }
    // menus
    var _claimed = false;
    try
    {
    if (vh_get("ReadMenus"))
    {
        var _r = vh_current_reader();
        if (!is_undefined(_r))
        {
            _claimed = true;
            if (_r.key != st.last_key)
                vh_announce_reader(_r, true);
            else if (_r.item != st.last_item || _r.pos != st.last_pos)
                vh_announce_reader(_r, false);
            st.last_key = _r.key;
            st.last_item = _r.item;
            st.last_pos = _r.pos;
            st.cur = _r;
        }
        else
        {
            st.last_key = "";
            st.cur = undefined;
        }
    }
    }
    catch (_e)
    {
        vh_err(_e, "menue");
        _claimed = true;
    }
    if (!vh_area_paused("dialog"))
    {
        try
        {
            vh_dialog_texts(st);
        }
        catch (_e)
        {
            vh_err(_e, "dialog");
        }
    }
    if (instance_exists(obj_cutscene))
        _claimed = true;
    if (!vh_area_paused("generic"))
    {
        try
        {
            vh_generic(st, _claimed, _in_race || (room == rm_main && !obj_main.pause && !instance_exists(parent_pausemenu)));
        }
        catch (_e)
        {
            vh_err(_e, "generic");
        }
    }
    if (!vh_area_paused("race"))
    {
        try
        {
            vh_race_step();
        }
        catch (_e)
        {
            vh_err(_e, "race");
        }
    }

}

function vh_errstate()
{
    if (!variable_global_exists("vh_errs"))
        global.vh_errs = { areas: {}, msgs: {} };
    return global.vh_errs;
}

function vh_area_paused(_area)
{
    var _s = vh_errstate();
    if (!variable_struct_exists(_s.areas, _area))
        return false;
    return current_time < variable_struct_get(_s.areas, _area).pause_until;
}

// errors are counted per area; an area with more than 40 errors per minute pauses for 10 seconds,
// the rest of the mod keeps running
function vh_err(_e, _area = "step")
{
    var _now = current_time;
    var _s = vh_errstate();
    if (!variable_struct_exists(_s.areas, _area))
        variable_struct_set(_s.areas, _area, { n: 0, t0: _now, pause_until: 0 });
    var _a = variable_struct_get(_s.areas, _area);
    if ((_now - _a.t0) > 60000)
    {
        _a.n = 0;
        _a.t0 = _now;
    }
    _a.n++;
    if (_a.n > 40)
    {
        _a.pause_until = _now + 10000;
        _a.n = 0;
        _a.t0 = _now;
        vh_log("log", "Bereich " + _area + " pausiert 10 s wegen vieler Fehler");
    }
    var _m = string(_e);
    try
    {
        _m = _e.message + " | " + string(_e.stacktrace);
    }
    catch (_x)
    {
    }
    var _k = _area + _m;
    var _c = variable_struct_exists(_s.msgs, _k) ? variable_struct_get(_s.msgs, _k) : 0;
    variable_struct_set(_s.msgs, _k, _c + 1);
    if (_c < 3 || (_c % 500) == 0)
        vh_log("log", "GML-Fehler [" + _area + "] (" + string(_c + 1) + "x): " + _m);
}
