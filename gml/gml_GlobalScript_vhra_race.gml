// VHRAccess - race helpers: curves, lane guidance, opponents, obstacles, place, laps, return to track

function vh_race_reset(_car)
{
    global.vh_race = {
        car: _car,
        started: false,
        curves: [],
        size: 0,
        next_curve: 0,
        ann: {},
        beeps: {},
        inside: -1,
        place: -1,
        place_t: 0,
        place_pending: -1,
        lap: -1,
        boost: 0,
        steer_t: 0,
        spur_t: 0,
        prestart: false,
        pre_n: 0,
        go_t: 0,
        err_prev: undefined,
        err_rate: 0,
        steer_side: 0,
        pspd: 0,
        hits: 0,
        cars: 0,
        car_t: 0,
        ann_id: -1,
        ann_t: 0,
        pcar: 0,
        pin_t0: 0,
        pin_said: 0,
        prog: 0,
        prog_pos: -1,
        prog_t: 0,
        prog_at: 0,
        gas_n: 0,
        edge_t: 0,
        wall_t: 0,
        off_t0: 0,
        off_said: 0,
        wrong_t0: 0,
        wrong_said: 0,
        stuck_t0: 0,
        stuck_said: 0,
        knock_t: 0,
        obst: ds_map_create(),
        obst_said: 0,
        timer_last: -1,
        timer_said: {},
        finish: false,
        start_t: current_time
    };
    vh_race_build_curves();
}

function vh_node(_i)
{
    var _n = global.vh_race.size;
    if (_n <= 0)
        return undefined;
    if (obj_track.rally)
        _i = clamp(_i, 0, _n - 1);
    else
        _i = modulo(_i, _n);
    return ds_list_find_value(obj_track.nodes, _i);
}

function vh_race_build_curves()
{
    var _r = global.vh_race;
    var _nodes = obj_track.nodes;
    var _n = ds_list_size(_nodes);
    _r.size = _n;
    _r.curves = [];
    if (_n < 10)
        return;
    var _loop = !obj_track.rally;
    var _d = array_create(_n, 0);
    for (var _i = 0; _i < _n; _i++)
    {
        var _a = ds_list_find_value(_nodes, _i);
        var _bi = _i + 1;
        if (_bi >= _n)
            _bi = _loop ? 0 : (_n - 1);
        var _b = ds_list_find_value(_nodes, _bi);
        _d[_i] = angle_difference(_b[3], _a[3]);
    }
    // smooth over 5 nodes
    var _s = array_create(_n, 0);
    for (var _i = 0; _i < _n; _i++)
    {
        var _sum = 0;
        for (var _k = -2; _k <= 2; _k++)
        {
            var _j = _i + _k;
            if (_loop)
                _j = modulo(_j, _n);
            else
                _j = clamp(_j, 0, _n - 1);
            _sum += _d[_j];
        }
        _s[_i] = _sum / 5;
    }
    // group nodes with the same turning direction
    var _thr = 0.35;
    var _i = 0;
    var _cur = undefined;
    while (_i < _n)
    {
        var _v = _s[_i];
        var _sg = (abs(_v) >= _thr) ? sign(_v) : 0;
        if (_sg != 0)
        {
            if (is_undefined(_cur) || _cur.dir != _sg || (_i - _cur.e) > 4)
            {
                if (!is_undefined(_cur))
                    array_push(_r.curves, _cur);
                _cur = { s: _i, e: _i, dir: _sg, total: 0, peak: 0 };
            }
            _cur.e = _i;
        }
        if (!is_undefined(_cur) && _i >= _cur.s && _i <= (_cur.e + 4))
        {
            _cur.total += _d[_i];
            _cur.peak = max(_cur.peak, abs(_v));
        }
        _i++;
    }
    if (!is_undefined(_cur))
        array_push(_r.curves, _cur);
    // classify and drop tiny bends
    var _out = [];
    for (var _c = 0; _c < array_length(_r.curves); _c++)
    {
        var _cv = _r.curves[_c];
        var _tot = abs(_cv.total);
        if (_tot < 14)
            continue;
        var _len = max(1, (_cv.e - _cv.s) + 1);
        // strength by curvature (degrees per node, 32 units), not by total angle:
        // a wide 180-degree bend is a long curve, not a hairpin
        var _avg = _tot / _len;
        var _k = max(_cv.peak, _avg);
        var _cls = 1;
        if (_k < 1.0)
            _cls = 0;
        else if (_k < 2.3)
            _cls = 1;
        else if (_k < 3.6)
            _cls = 2;
        else
            _cls = 3;
        if (_cls == 0 && _tot >= 60)
            _cls = 1;
        _cv.islong = _tot >= 120 && _cls < 3;
        _cv.cls = _cls;
        _cv.len = _len;
        _cv.id = array_length(_out);
        array_push(_out, _cv);
    }
    _r.curves = _out;
    var _log = "Strecke " + string(obj_track.track_name) + ": " + string(_n) + " Knoten, Abstand " + string(obj_track.sep) + ", Breite " + string(obj_track.width) + ", Rally " + string(obj_track.rally) + ", " + string(array_length(_out)) + " Kurven";
    vh_log("strecke", _log);
    for (var _c = 0; _c < array_length(_out); _c++)
    {
        var _cv = _out[_c];
        vh_log("strecke", "Kurve " + string(_c + 1) + ": Knoten " + string(_cv.s) + "-" + string(_cv.e) + ", " + ((_cv.dir > 0) ? "links" : "rechts") + ", " + string(round(_cv.total)) + " Grad, Spitze " + vh_num(_cv.peak, 2) + ", Klasse " + string(_cv.cls));
    }
}

function vh_curve_text(_cv)
{
    var _side = (_cv.dir > 0) ? vh_tx("links", "left") : vh_tx("rechts", "right");
    var _Side = (_cv.dir > 0) ? vh_tx("Links", "Left") : vh_tx("Rechts", "Right");
    var _lg = (variable_struct_exists(_cv, "islong") && _cv.islong) ? vh_tx(", lang", ", long") : "";
    switch (_cv.cls)
    {
        case 0:
            return _Side + vh_tx(" leicht", " slight") + _lg;
        case 1:
            return _Side + _lg;
        case 2:
            return _Side + vh_tx(" scharf", " sharp") + _lg;
        default:
            return vh_tx("Haarnadel ", "Hairpin ") + _side;
    }
}

// distance in nodes from the car to node _target (ahead), -1 if behind
function vh_nodes_ahead(_pos, _target)
{
    var _n = global.vh_race.size;
    var _d = _target - _pos;
    if (!obj_track.rally)
    {
        _d = modulo(_d, _n);
        if (_d > (_n * 0.8))
            _d -= _n;
    }
    return _d;
}

function vh_player_car()
{
    if (!instance_exists(obj_main))
        return noone;
    var _c = obj_main.player_car[0];
    if (!is_undefined(_c) && instance_exists(_c))
        return _c;
    return noone;
}

function vh_place_text(_p)
{
    return vh_tx("Platz ", "Place ") + string(_p);
}

function vh_speed(_spd)
{
    var _mph = round(_spd * 7.2);
    if (obj_main.kph)
        return string(round(_mph * 1.60934)) + vh_tx(" Kilometer pro Stunde", " kilometers per hour");
    return string(_mph) + vh_tx(" Meilen pro Stunde", " miles per hour");
}

function vh_racers()
{
    var _n = 0;
    with (obj_car)
    {
        if (!ghost)
            _n++;
    }
    return _n;
}

function vh_race_status()
{
    var _car = vh_player_car();
    if (!instance_exists(_car))
    {
        vh_say(vh_tx("Kein Rennen.", "No race."), true);
        return;
    }
    var _o = _car.obj;
    var _s = vh_place_text(_o.place) + vh_tx(" von ", " of ") + string(vh_racers());
    if (!obj_track.rally)
        _s += ", " + vh_tx("Runde ", "lap ") + string(clamp(_o.lap + 1, 1, global.maxLaps)) + vh_tx(" von ", " of ") + string(global.maxLaps);
    _s += ", " + vh_speed(_o.spd);
    if (floor(_o.boost) > 0)
        _s += ", Boost " + string(floor(_o.boost));
    if (instance_exists(obj_timer))
        _s += ", " + vh_tx("Restzeit ", "time left ") + string(ceil(obj_timer.secs)) + vh_tx(" Sekunden", " seconds");
    vh_say(_s, true);
}

function vh_race_surround()
{
    var _car = vh_player_car();
    if (!instance_exists(_car))
        return;
    var _me = _car.obj;
    var _list = [];
    with (obj_car)
    {
        if (id == _car || ghost)
            continue;
        var _d = obj.track_pos - _me.track_pos;
        array_push(_list, { d: _d, x: obj.xoff - _me.xoff, p: obj.place });
    }
    array_sort(_list, function(_a, _b) { return abs(_a.d) - abs(_b.d); });
    var _s = "";
    for (var _i = 0; _i < min(3, array_length(_list)); _i++)
    {
        var _e = _list[_i];
        var _m = round(abs(_e.d) * obj_track.sep / 64);
        var _side = (abs(_e.x) < 60) ? vh_tx("mittig", "centre") : ((_e.x > 0) ? vh_tx("links", "left") : vh_tx("rechts", "right"));
        _s += (_s != "" ? ". " : "") + vh_place_text(_e.p) + ", " + string(_m) + vh_tx(" Wagenlängen ", " car lengths ") + ((_e.d >= 0) ? vh_tx("vor dir", "ahead") : vh_tx("hinter dir", "behind")) + ", " + _side;
    }
    if (_s == "")
        _s = vh_tx("Keine Gegner.", "No opponents.");
    vh_say(_s, true);
}

function vh_track_info()
{
    var _car = vh_player_car();
    if (!instance_exists(_car))
    {
        vh_say(vh_tx("Kein Rennen.", "No race."), true);
        return;
    }
    var _r = global.vh_race;
    var _pos = _car.obj.position;
    var _s = string(obj_track.track_name) + ". ";
    var _cnt = 0;
    for (var _k = 0; _k < array_length(_r.curves) && _cnt < 3; _k++)
    {
        var _ci = (_r.next_curve + _k) % max(1, array_length(_r.curves));
        var _cv = _r.curves[_ci];
        var _d = vh_nodes_ahead(_pos, _cv.s);
        if (_d < 0)
            continue;
        var _m = round(_d * obj_track.sep / 64);
        _s += vh_curve_text(_cv) + vh_tx(" in ", " in ") + string(_m) + vh_tx(" Wagenlängen. ", " car lengths. ");
        _cnt++;
    }
    if (_cnt == 0)
        _s += vh_tx("Keine Kurven voraus.", "No curves ahead.");
    vh_say(_s, true);
}

function vh_return_start(_manual)
{
    var _car = vh_player_car();
    if (!instance_exists(_car) || global.stop || global.finished)
    {
        if (_manual)
            vh_say(vh_tx("Jetzt nicht möglich.", "Not possible now."), true);
        return;
    }
    global.vh_ret.on = true;
    global.vh_ret.t0 = current_time;
    global.vh_ret.ok = 0;
    global.vh_ret.manual = _manual;
    global.vh_ret.wait_release = true;
    vh_say(vh_tx("Zurück zur Strecke.", "Back to the track."), true);
    vh_log("rennen", "Rückführung gestartet" + (_manual ? " (Taste)" : " (automatisch)") + " bei Knoten " + string(_car.obj.position) + ", seitlich " + string(round(_car.obj.xoff)));
}

// main race step, called by obj_vhra every step
function vh_race_step()
{
    var _car = vh_player_car();
    if (!instance_exists(_car) || !instance_exists(obj_track) || room != rm_main || obj_main.players > 1)
    {
        if (variable_global_exists("vh_race") && is_struct(global.vh_race))
        {
            ds_map_destroy(global.vh_race.obst);
            global.vh_race = undefined;
        }
        global.vh_ret.on = false;
        global.vh_ctrl.cmd = 0;
        return;
    }
    if (!variable_global_exists("vh_race") || !is_struct(global.vh_race) || global.vh_race.car != _car || global.vh_race.size != ds_list_size(obj_track.nodes))
    {
        if (variable_global_exists("vh_race") && is_struct(global.vh_race))
            ds_map_destroy(global.vh_race.obst);
        vh_race_reset(_car);
    }
    var _r = global.vh_race;
    var _o = _car.obj;
    var _paused = obj_main.pause || instance_exists(parent_pausemenu) || (instance_exists(obj_chief) && obj_chief.pause) || instance_exists(obj_cutscene);
    var _replay = obj_race_manager.replay || _car.replay || _car.ghost;
    global.vh_ctrl.assist = vh_get("SteerAssist");
    global.vh_ctrl.guard = vh_get("SteerGuard");
    global.vh_ctrl.err = 0;
    if (_paused)
    {
        _r.pre_n = 0;
        if (global.stop && instance_exists(obj_cutscene))
            _r.prestart = false;
    }
    if (_paused || _replay || obj_race_manager.attract)
        return;
    var _now = current_time;
    var _running = !global.stop && !global.finished && !_o.finish && _o.autopilot == 0;
    // the first race on a track begins with a cutscene that is created some frames later: wait until it is over
    if (global.stop && !_r.prestart && !_o.finish && !global.finished && (++_r.pre_n > 75 || instance_exists(obj_count)))
    {
        _r.prestart = true;
        vh_controls(true);
        vh_prestart(_r, _o);
    }
    if (!_r.started && _running)
    {
        _r.started = true;
        _r.go_t = _now;
        _r.prog_t = _now;
        _r.place = _o.place;
        _r.lap = _o.lap;
        vh_log("rennen", "Start: " + string(obj_track.track_name) + ", Platz " + string(_o.place) + ", Runden " + string(global.maxLaps) + ", Fahrer " + string(vh_racers()));
    }
    // ---- finish
    if (_o.finish && !_r.finish)
    {
        _r.finish = true;
        global.vh_ret.on = false;
        if (vh_get("LapCalls"))
        {
            var _fin = vh_tx("Ziel! ", "Finish! ") + vh_place_text(_o.place) + ". ";
            if (vh_get("WallCalls"))
                _fin += (_r.hits == 1) ? vh_tx("Einmal die Bande getroffen.", "Hit the barrier once.") : (string(_r.hits) + vh_tx(" mal die Bande getroffen.", " barrier hits."));
            vh_say(_fin, true);
        }
        vh_log("rennen", "Ziel, Platz " + string(_o.place) + ", Bandentreffer " + string(_r.hits) + ", Zusammenstöße mit Autos " + string(_r.cars));
    }
    if (!_running)
    {
        global.vh_ctrl.cmd = 0;
        global.vh_ret.on = false;
        return;
    }
    var _size = _r.size;
    var _pos = _o.position;
    var _tpos = vh_node(_pos);
    var _halfw = (_tpos[10] / 2) + 32;
    var _spd = _o.spd;
    var _ups = max(1, _spd * 60);
    var _nps = _ups / obj_track.sep;
    var _pan_off = clamp(-_o.xoff / _halfw, -1, 1);

    // ---- steering target: a point on the own lane 1.4 s ahead; the error is measured from where the car points.
    // (simulated with the game's car physics: a driver with 0.2-0.4 s reaction hits the barrier far less than with the old tones)
    var _x = _o.xoff;
    var _wallw = max(40, _halfw - 64);
    var _look = max(4, round((max(6, _spd) * 60 * 1.4) / obj_track.sep));
    while (_look > 8 && abs(angle_difference(vh_node_dir(_pos + _look), _tpos[3])) > 120)
        _look -= 2;
    var _lane = (vh_get("Corridor") / 100) * 0.4 * _wallw;
    if (global.vh_ret.on)
    {
        _lane = 0;
        _look = clamp(round(_nps * 0.8), 6, 30);
    }
    var _keep = clamp(_x, -_lane, _lane);
    var _tn = vh_node(_pos + _look);
    var _tx = _tn[0] + lengthdir_x(_keep, _tn[3] + 90);
    var _ty = _tn[1] + lengthdir_y(_keep, _tn[3] + 90);
    var _target = point_direction(_o.x, _o.y, _tx, _ty);
    var _err = angle_difference(_target, _o.facedir);
    global.vh_ctrl.cmd = clamp(-_err / 25, -1, 1);
    global.vh_ctrl.err = (_o.drifttime > 0 || _o.inair) ? 0 : _err;
    // how the error will be in 0.3 s (reaction time), so the tone stops before the car points past the target
    if (is_undefined(_r.err_prev))
        _r.err_prev = _err;
    _r.err_rate = (_r.err_rate * 0.8) + (angle_difference(_err, _r.err_prev) * 0.2);
    _r.err_prev = _err;
    var _perr = _err + clamp(_r.err_rate * 18, -25, 25);
    // progress along the track (nodes), independent of laps
    if (_r.prog_pos >= 0)
    {
        var _dp = _pos - _r.prog_pos;
        if (abs(_dp) > (_size / 2))
            _dp -= sign(_dp) * _size;
        _r.prog += _dp;
    }
    _r.prog_pos = _pos;
    if (global.vh_ctrl.gas)
        _r.gas_n++;
    if ((_now - _r.spur_t) > 250)
    {
        _r.spur_t = _now;
        vh_log("spur", "Knoten " + string(_pos) + ", seitlich " + string(round(_x)) + "/" + string(round(_wallw)) + ", Tempo " + vh_num(_spd, 1) + ", Strecke " + string(round(_tpos[3])) + ", Fahrt " + string(round(_o.dir)) + ", Auto " + string(round(_o.facedir)) + ", Lenkfehler " + string(round(_err)) + ", gleich " + string(round(_perr)) + ", Stick " + vh_num(global.vh_ctrl.raw, 2) + ", gelenkt " + vh_num(global.vh_ctrl.out, 2) + (global.vh_ctrl.gas ? "" : ", kein Gas") + (_o.drifttime > 0 ? ", Drift" : "") + (_o.offroad ? ", neben" : ""));
    }

    // ---- return to track
    var _ret = global.vh_ret;
    if (_ret.on)
    {
        var _aligned = abs(angle_difference(_tpos[3], _o.dir)) < 25;
        if (!_o.offroad && abs(_x) < (_halfw * 0.6) && _aligned && _spd > 3)
            _ret.ok++;
        else
            _ret.ok = 0;
        if (_ret.ok > 24)
        {
            _ret.on = false;
            vh_smp(16);
            vh_say(vh_tx("Auf der Strecke.", "On the track."), true);
            vh_log("rennen", "Rückführung fertig nach " + vh_num((_now - _ret.t0) / 1000, 1) + " s");
        }
        else if ((_now - _ret.t0) > 15000)
        {
            _ret.on = false;
            vh_say(vh_tx("Rückführung aufgegeben.", "Return given up."), true);
            vh_log("rennen", "Rückführung nach 15 s abgebrochen");
        }
    }

    // ---- curves
    var _nc = array_length(_r.curves);
    if (_nc > 0)
    {
        // the next curve whose START is ahead (so a curve right after the current one is announced in time)
        var _best = -1;
        var _bestd = 99999;
        var _in = -1;
        for (var _k = 0; _k < _nc; _k++)
        {
            var _cv = _r.curves[_k];
            var _dsk = vh_nodes_ahead(_pos, _cv.s);
            if (_dsk <= 0 && vh_nodes_ahead(_pos, _cv.e) >= 0)
                _in = _k;
            if (_dsk > 0 && _dsk < _bestd)
            {
                _bestd = _dsk;
                _best = _k;
            }
        }
        if (_best >= 0)
        {
            _r.next_curve = _best;
            var _cv = _r.curves[_best];
            var _ds = vh_nodes_ahead(_pos, _cv.s);
            var _t = _ds / max(0.5, _nps);
            var _lead = vh_get("CurveLead") / 10;
            if (_cv.cls == 3)
                _lead *= 1.35;
            else if (_cv.cls == 2)
                _lead *= 1.15;
            var _key = string(_cv.id) + "_" + string(_o.lap);
            var _cpan = (_cv.dir > 0) ? -0.8 : 0.8;
            if (_ds > 0 && _t <= _lead && _spd > 2 && !variable_struct_exists(_r.ann, _key) && !(_r.ann_id == _cv.id && (_now - _r.ann_t) < 5000))
            {
                _r.ann_id = _cv.id;
                _r.ann_t = _now;
                variable_struct_set(_r.ann, _key, true);
                if (vh_get("CurveCalls"))
                {
                    // "ahead": the call comes about two seconds before the curve. Players who steered at once hit the inner barrier.
                    var _txt = vh_tx("Gleich ", "Ahead: ") + string_lower(vh_curve_text(_cv));
                    if (vh_get("BrakeHint") && _cv.cls >= 2 && (_spd + 1.5) > vh_curve_speed(_cv, _car))
                        _txt += vh_tx(", bremsen", ", brake");
                    var _nx = _r.curves[(_best + 1) % _nc];
                    var _gap = vh_nodes_ahead(_cv.e, _nx.s);
                    if (_nx != _cv && _gap >= 0 && _gap < max(6, _nps * 1.2))
                        _txt += vh_tx(", dann ", ", then ") + string_lower(vh_curve_text(_nx));
                    vh_say(_txt, true);
                }
                vh_log("strecke", "Ansage Kurve " + string(_cv.id + 1) + " (" + vh_curve_text(_cv) + ") bei Knoten " + string(_pos) + ", noch " + vh_num(_t, 2) + " s, Tempo " + vh_num(_spd, 1) + ", Ton von " + ((_cpan < 0) ? "links" : "rechts"));
            }
            if (vh_get("CurveBeeps") && _ds > 0 && _spd > 4)
            {
                var _bk = _key + "b";
                // with the steering tone on, the countdown comes from the middle: only one sound may tell a side
                var _bpan = vh_get("SteerTone") ? 0 : _cpan;
                var _stage = variable_struct_exists(_r.beeps, _bk) ? variable_struct_get(_r.beeps, _bk) : 0;
                if (_stage == 0 && _t <= 0.9)
                {
                    vh_smp(2, _bpan);
                    variable_struct_set(_r.beeps, _bk, 1);
                }
                else if (_stage == 1 && _t <= 0.5)
                {
                    vh_smp(2, _bpan);
                    variable_struct_set(_r.beeps, _bk, 2);
                }
                else if (_stage == 2 && _t <= 0.12)
                {
                    vh_smp(3, (!vh_get("SteerTone") || (_perr * _cv.dir) > 0) ? _cpan : 0);
                    variable_struct_set(_r.beeps, _bk, 3);
                }
            }
        }
        // end of the curve we were in
        if (_r.inside >= 0 && _in != _r.inside)
        {
            if (vh_get("CurveBeeps"))
                vh_smp(4);
            _r.inside = -1;
        }
        if (_in >= 0)
            _r.inside = _in;
    }

    // ---- steering tone: from the side to steer to; stops as soon as the car points the right way
    var _tone_on = false;
    if (vh_get("SteerTone") && !_o.inair && _spd > 0.5 && !_ret.on)
    {
        var _ae = abs(_perr);
        if (_ae > 12 || (_ae > 8 && (_perr * _err) > 0))
        {
            _tone_on = true;
            var _u = clamp((_ae - 8) / 35, 0, 1);
            var _sd = (_perr > 0) ? -1 : 1;
            if (_sd != _r.steer_side || (_now - _r.steer_t) > lerp(400, 90, _u))
            {
                _r.steer_t = _now;
                _r.steer_side = _sd;
                vh_smp(5, _sd * 0.9, 0.8, 1 + (_u * 0.8));
            }
        }
    }
    // ---- edge and barrier
    var _wside = (_x > 0) ? vh_tx("links", "left") : vh_tx("rechts", "right");
    var _wother = (_x > 0) ? vh_tx("rechts", "right") : vh_tx("links", "left");
    var _into = angle_difference(_o.facedir, _tpos[3]) * sign(_x);
    if (!_o.inair)
    {
        // the edge noise comes from the side to steer away from: never together with the steering tone
        if (vh_get("EdgeWarn") && abs(_x) > (_wallw - 50) && _into > 3 && !_o.offroad && !_tone_on && (_now - _r.steer_t) > 600 && (_now - _r.edge_t) > 260)
        {
            _r.edge_t = _now;
            vh_smp(6, _pan_off, 0.7);
        }
        if (abs(_x) > (_wallw - 8) && (_r.pspd - _spd) > 4)
        {
            _r.hits++;
            _r.wall_t = _now;
            vh_smp(7, _pan_off, 1);
            vh_log("rennen", "Bande " + _wside + " getroffen (Nr. " + string(_r.hits) + ") bei Knoten " + string(_pos) + ", Tempo " + vh_num(_r.pspd, 1) + " -> " + vh_num(_spd, 1) + ", Stick " + vh_num(global.vh_ctrl.raw, 2));
        }
        else if (_o.wallhit != 0 && (_now - _r.wall_t) > 350)
        {
            _r.wall_t = _now;
            vh_smp(7, -_o.wallhit * 0.9, 0.6);
        }
    }
    _r.pspd = _spd;
    if (_o.car_crashsound > _r.pcar && (_now - _r.car_t) > 1000)
    {
        _r.car_t = _now;
        _r.cars++;
        vh_log("rennen", "Zusammenstoß mit einem Auto (Nr. " + string(_r.cars) + ") bei Knoten " + string(_pos) + ", seitlich " + string(round(_x)));
    }
    _r.pcar = _o.car_crashsound;
    // nose against the barrier: say which way is out
    if (abs(_x) > (_wallw - 8) && _spd < 6 && _into > 20 && !_ret.on && !_o.crash)
    {
        if (_r.pin_t0 == 0)
            _r.pin_t0 = _now;
        if ((_now - _r.pin_t0) > 600 && (_now - _r.pin_said) > 4000 && vh_get("WallCalls"))
        {
            _r.pin_said = _now;
            vh_say(vh_tx("Bande ", "Barrier ") + _wside + vh_tx(", kurz ", ", steer ") + _wother + vh_tx(" lenken.", " briefly."), true);
        }
    }
    else
        _r.pin_t0 = 0;
    if (_o.offroad)
    {
        if (_r.off_t0 == 0)
            _r.off_t0 = _now;
        if ((_now - _r.off_t0) > 700 && (_now - _r.off_said) > 6000 && vh_get("OffTrackHint") && !_ret.on)
        {
            _r.off_said = _now;
            vh_smp(8, _pan_off);
            vh_say(vh_tx("Neben der Strecke, die Strecke ist ", "Off track, the track is ") + ((_x > 0) ? vh_tx("rechts", "right") : vh_tx("links", "left")), true);
            vh_log("rennen", "Neben der Strecke bei Knoten " + string(_pos) + ", seitlich " + string(round(_x)) + ", halbe Breite " + string(round(_halfw)));
        }
    }
    else
        _r.off_t0 = 0;
    // ---- wrong way
    var _wd = abs(angle_difference(_tpos[3], _o.dir));
    if (_wd > 110 && _spd > 3)
    {
        if (_r.wrong_t0 == 0)
            _r.wrong_t0 = _now;
        if ((_now - _r.wrong_t0) > 1000 && (_now - _r.wrong_said) > 5000 && vh_get("WrongWayHint"))
        {
            _r.wrong_said = _now;
            vh_smp(17);
            vh_say(vh_tx("Falsche Richtung, umdrehen!", "Wrong way, turn around!"), true);
            vh_log("rennen", "Falsche Richtung bei Knoten " + string(_pos));
        }
    }
    else
        _r.wrong_t0 = 0;
    // ---- stuck: hardly any progress in 3 s although the player accelerates (speed alone is misleading at the barrier)
    if (_ret.on || _o.crash || (_now - _r.go_t) < 5000)
    {
        _r.prog_t = _now;
        _r.prog_at = _r.prog;
        _r.gas_n = 0;
    }
    else if ((_now - _r.prog_t) > 3000)
    {
        var _made = _r.prog - _r.prog_at;
        var _gas = _r.gas_n;
        _r.prog_t = _now;
        _r.prog_at = _r.prog;
        _r.gas_n = 0;
        // pinned for 5 s counts as stuck too, even when the car creeps along the barrier
        var _pinned = _r.pin_t0 != 0 && (_now - _r.pin_t0) > 5000;
        if ((_made < 14 || _pinned) && _gas > 90 && (_now - _r.stuck_said) > 6000)
        {
            _r.stuck_said = _now;
            vh_smp(21);
            vh_log("rennen", "Festgefahren bei Knoten " + string(_pos) + ", seitlich " + string(round(_x)) + ", nur " + string(_made) + " Knoten in 3 s, Stick " + vh_num(global.vh_ctrl.raw, 2));
            if (vh_get("AutoReturn"))
                vh_return_start(false);
            else
                vh_say(vh_tx("Festgefahren. F8 oder linker Stick führt zurück.", "Stuck. F8 or left stick button takes you back."), true);
        }
    }
    // ---- automatic return when off track for a while
    if (_o.offroad && !_ret.on && vh_get("AutoReturn") && _r.off_t0 != 0 && (_now - _r.off_t0) > 4000 && _spd < 4)
        vh_return_start(false);

    // ---- place
    if (vh_get("PlaceCalls") && _r.place > 0 && _o.place != _r.place)
    {
        if (_r.place_pending != _o.place)
        {
            _r.place_pending = _o.place;
            _r.place_t = _now;
        }
        else if ((_now - _r.place_t) > 900)
        {
            vh_smp((_o.place < _r.place) ? 13 : 14);
            vh_say(vh_place_text(_o.place), false);
            vh_log("rennen", "Platz " + string(_r.place) + " -> " + string(_o.place));
            _r.place = _o.place;
            _r.place_pending = -1;
        }
    }
    else if (_o.place == _r.place)
        _r.place_pending = -1;
    if (_r.place <= 0)
        _r.place = _o.place;
    // ---- laps
    if (_o.lap > _r.lap)
    {
        if (_r.lap >= 0 && vh_get("LapCalls") && !obj_track.rally && _o.lap < global.maxLaps)
        {
            vh_smp(15);
            if (_o.lap == (global.maxLaps - 1))
                vh_say(vh_tx("Letzte Runde! ", "Final lap! ") + vh_place_text(_o.place), false);
            else
                vh_say(vh_tx("Runde ", "Lap ") + string(_o.lap + 1) + vh_tx(" von ", " of ") + string(global.maxLaps) + ", " + vh_place_text(_o.place), false);
        }
        else if (_r.lap >= 0 && obj_track.rally && vh_get("LapCalls"))
            vh_smp(19);
        vh_log("rennen", "Runde " + string(_o.lap));
        _r.lap = _o.lap;
    }
    // ---- boost level
    var _bl = floor(_o.boost);
    if (_bl > _r.boost && vh_get("BoostTones"))
        vh_smp(12, 0, 0.8, 1 + ((_bl - 1) * 0.25));
    _r.boost = _bl;
    // ---- timer
    if (instance_exists(obj_timer) && vh_get("TimeWarn"))
    {
        var _sec = ceil(obj_timer.secs);
        if (_r.timer_last >= 0 && _sec > (_r.timer_last + 1))
        {
            vh_smp(19);
            vh_say(vh_tx("Plus ", "Plus ") + string(_sec - _r.timer_last) + vh_tx(" Sekunden, ", " seconds, ") + string(_sec), false);
            _r.timer_said = {};
        }
        else if (_sec != _r.timer_last && _sec > 0)
        {
            var _sk = string(_sec);
            if ((_sec == 10 || _sec == 5) && !variable_struct_exists(_r.timer_said, _sk))
            {
                variable_struct_set(_r.timer_said, _sk, true);
                vh_smp(18);
                vh_say(string(_sec) + vh_tx(" Sekunden!", " seconds!"), false);
            }
            else if (_sec < 5)
                vh_smp(18, 0, 0.6, 1.3);
        }
        _r.timer_last = _sec;
    }
    // ---- opponents (knock)
    if (vh_get("OpponentKnock"))
    {
        var _near = undefined;
        var _nd = 999;
        with (obj_car)
        {
            if (id == _car || ghost)
                continue;
            var _d = obj.track_pos - _o.track_pos;
            if (abs(_d) < 12 && abs(_d) < _nd)
            {
                _nd = abs(_d);
                _near = { d: _d, x: obj.xoff - _o.xoff };
            }
        }
        if (!is_undefined(_near))
        {
            var _iv = lerp(200, 700, clamp(abs(_near.d) / 12, 0, 1));
            if ((_now - _r.knock_t) > _iv)
            {
                _r.knock_t = _now;
                vh_smp((_near.d >= 0) ? 9 : 10, clamp(-_near.x / 120, -1, 1), vh_get("OpponentVolume") / 100);
            }
        }
    }
    // ---- obstacles, boost gates, time clocks
    if (vh_get("ObstacleWarn"))
    {
        var _horizon = max(8, _nps * 1.3);
        var _objs = [obj_tires, obj_cone, obj_beachball, obj_bumper_left, obj_snake_cone, obj_boost_gate, obj_clock_green, obj_slalom_l];
        for (var _q = 0; _q < array_length(_objs); _q++)
        {
            var _type = _objs[_q];
            with (_type)
            {
                if (!variable_instance_exists(id, "position"))
                    continue;
                if (variable_instance_exists(id, "obj") && is_struct(obj))
                {
                    if (variable_struct_exists(obj, "hit"))
                    {
                        var _h = obj.hit;
                        if (is_bool(_h) ? _h : (_h != noone && _h != 0))
                            continue;
                    }
                    if (variable_struct_exists(obj, "ghost") && obj.ghost)
                        continue;
                }
                if (ds_map_exists(_r.obst, id))
                    continue;
                var _dn = vh_nodes_ahead(_pos, position);
                if (_dn < 1 || _dn > _horizon)
                    continue;
                var _on = vh_node(position);
                var _ox = dot_product(lengthdir_x(1, _on[3] + 90), lengthdir_y(1, _on[3] + 90), x - _on[0], y - _on[1]);
                var _rel = _ox - _x;
                ds_map_set(_r.obst, id, _now);
                var _kind = 0;
                if (object_index == obj_boost_gate)
                    _kind = 1;
                else if (object_is_ancestor(object_index, obj_clock_green) || object_index == obj_clock_green)
                    _kind = 2;
                else if (object_index == obj_slalom_l || object_index == obj_slalom_r)
                    _kind = 3;
                var _pan = clamp(-_rel / 150, -1, 1);
                vh_smp((_kind == 1 || _kind == 2) ? 20 : 11, _pan);
                if ((_now - _r.obst_said) > 800)
                {
                    _r.obst_said = _now;
                    var _side = (abs(_rel) < 70) ? vh_tx("vor dir", "ahead") : ((_rel > 0) ? vh_tx("links", "left") : vh_tx("rechts", "right"));
                    var _nm = vh_tx("Hindernis ", "Obstacle ");
                    if (_kind == 1)
                        _nm = vh_tx("Boost-Tor ", "Boost gate ");
                    else if (_kind == 2)
                        _nm = vh_tx("Uhr ", "Clock ");
                    else if (_kind == 3)
                        _nm = vh_tx("Slalomtor ", "Slalom gate ");
                    vh_say(_nm + _side, false);
                }
                vh_log("rennen", object_get_name(object_index) + " bei Knoten " + string(position) + ", seitlich " + string(round(_ox)) + ", ich " + string(round(_x)) + ", Abstand " + string(round(_dn)) + " Knoten");
            }
        }
    }
}


function vh_node_dir(_i)
{
    var _n = vh_node(_i);
    return _n[3];
}

// highest speed at which this car can follow the curve without braking or drifting (grip turns the
// direction of travel by about grip / speed per step; one step covers speed / node distance nodes)
function vh_curve_speed(_cv, _car)
{
    var _peak = max(0.2, _cv.peak);
    // two limits: tyre grip, and how fast the car can be turned at all (handling = degrees per step at full lock)
    return min(sqrt((obj_track.sep * radtodeg(_car.grip * 0.75)) / _peak), (_car.handling * obj_track.sep) / _peak);
}

// before "Go": grid place, laps and what the track does right after the start
function vh_prestart(_r, _o)
{
    if (!vh_get("CurveCalls"))
        return;
    var _s = "";
    if (_o.place > 0 && vh_racers() > 1)
        _s = vh_tx("Startplatz ", "Grid place ") + string(_o.place) + ", ";
    if (!obj_track.rally && global.maxLaps > 1)
        _s += string(global.maxLaps) + vh_tx(" Runden. ", " laps. ");
    var _nx = undefined;
    var _nd = 99999;
    for (var _k = 0; _k < array_length(_r.curves); _k++)
    {
        var _cv = _r.curves[_k];
        var _ds = vh_nodes_ahead(_o.position, _cv.s);
        var _de = vh_nodes_ahead(_o.position, _cv.e);
        if (_ds <= 0 && _de > 4)
        {
            _s += vh_tx("Start in einer Kurve: ", "Start inside a curve: ") + vh_curve_text(_cv) + ((_cv.dir > 0) ? vh_tx(". Bei Los links lenken.", ". On Go steer left.") : vh_tx(". Bei Los rechts lenken.", ". On Go steer right."));
            _nx = undefined;
            _nd = -1;
            break;
        }
        if (_ds > 0 && _ds < _nd)
        {
            _nd = _ds;
            _nx = _cv;
        }
    }
    if (!is_undefined(_nx))
        _s += vh_tx("Erste Kurve: ", "First curve: ") + vh_curve_text(_nx) + ".";
    vh_say(_s, false);
    vh_log("rennen", "Startansage: " + _s);
}
