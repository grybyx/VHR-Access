persistent = true;
vh_init();
global.vh_screen = [];
global.vh_race = undefined;
global.vh_ctrl.cmd = 0;
st = { boxes: {}, cut: "", gen_prev: {}, gen_pending: [], gen_spoken: {}, gen_time: 0, last_key: "", last_item: "", last_pos: -1, cur: undefined, started: current_time };
if (global.vh_ok)
{
    try
    {
    external_call(global.vhf_ready, 6000);
    var _gl = 7;
    try
    {
        _gl = obj_main.text_lang;
    }
    catch (_e)
    {
        _gl = 7;
    }
    external_call(global.vhf_setlang, _gl);
    global.vh_gl = _gl;
    global.vh_de = vh_get("ModLangGerman");
    vh_log("log", "GML-Teil gestartet, Raum " + room_get_name(room) + ", Spielsprache " + string(_gl));
    vh_controls(false);
    if (external_call(global.vhf_first))
        external_call(global.vhf_menu, 1);
    global.vh_de = vh_get("ModLangGerman");
    vh_say("VHRAccess " + external_call(global.vhf_version) + vh_tx(" geladen. F11 oder Ansicht-Taste öffnet das Mod-Menü.", " loaded. F11 or the View button opens the mod menu."), false);
    }
    catch (_e)
    {
        vh_err(_e);
    }
}
