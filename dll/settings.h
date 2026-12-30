/* settings of VHRAccess - order must match the S_ enum */
enum {
    S_MODLANG, S_OUTPUT, S_RATE, S_VOLUME, S_DUCKSPEECH, S_DUCKTONES, S_DUCKLEVEL,
    S_READMENUS, S_READDIALOGS, S_READHINTS, S_READOTHER,
    S_CURVES, S_CURVEBEEPS, S_BRAKEHINT, S_CURVELEAD, S_PLACECALLS, S_LAPCALLS, S_TIMEWARN, S_BOOSTTONES,
    S_STEERTONE, S_CORRIDOR, S_EDGEWARN, S_OFFTRACK, S_WRONGWAY,
    S_OPPKNOCK, S_OPPVOL, S_OBSTACLES,
    S_TONEVOL, S_MENUTONES,
    S_STEERASSIST, S_AUTORETURN,
    S_PADMENU, S_PADSTATUS, S_PADRETURN, S_PADSTOP,
    S_VERBOSE, S_MENUEVERYSTART, S_WALLCALLS, S_STEERGUARD
};

enum { EV_STATUS = 1, EV_SURROUND, EV_RETURN, EV_READSCREEN, EV_REPEATSEL, EV_KEYS, EV_MARK, EV_DUMP, EV_SETTINGS, EV_TRACKINFO, EV_TONETEST, EV_CONTROLS };

#define NC(a) a, (int)(sizeof(a) / sizeof(a[0]))
static Setting g_set[] = {
    { "ModLang", T_CHOICE, 0, 0, 2, 1, TX_S_MODLANG, TX_H_MODLANG, NC(ch_modlang), 0, 0 },
    { "Output", T_CHOICE, 1, 0, 2, 1, TX_S_OUTPUT, TX_H_OUTPUT, NC(ch_output), 0, 0 },
    { "Rate", T_INT, 0, -10, 10, 1, TX_S_RATE, TX_H_RATE, NULL, 0, 0, 0 },
    { "Volume", T_INT, 100, 10, 100, 10, TX_S_VOLUME, TX_H_VOLUME, NULL, 0, 0, 1 },
    { "DuckSpeech", T_BOOL, 1, 0, 1, 1, TX_S_DUCKSPEECH, TX_H_DUCKSPEECH, NULL, 0, 0, 0 },
    { "DuckTones", T_BOOL, 0, 0, 1, 1, TX_S_DUCKTONES, TX_H_DUCKTONES, NULL, 0, 0, 0 },
    { "DuckLevel", T_INT, 60, 10, 100, 10, TX_S_DUCKLEVEL, TX_H_DUCKLEVEL, NULL, 0, 0, 1 },

    { "ReadMenus", T_BOOL, 1, 0, 1, 1, TX_S_READMENUS, TX_H_READMENUS, NULL, 0, 0, 0 },
    { "ReadDialogs", T_BOOL, 1, 0, 1, 1, TX_S_READDIALOGS, TX_H_READDIALOGS, NULL, 0, 0, 0 },
    { "ReadHints", T_BOOL, 1, 0, 1, 1, TX_S_READHINTS, TX_H_READHINTS, NULL, 0, 0, 0 },
    { "ReadOtherTexts", T_BOOL, 1, 0, 1, 1, TX_S_READOTHER, TX_H_READOTHER, NULL, 0, 0, 0 },

    { "CurveCalls", T_BOOL, 1, 0, 1, 1, TX_S_CURVES, TX_H_CURVES, NULL, 0, 0, 0 },
    { "CurveBeeps", T_BOOL, 1, 0, 1, 1, TX_S_CURVEBEEPS, TX_H_CURVEBEEPS, NULL, 0, SMP_CURVE_BEEP, 0 },
    { "BrakeHint", T_BOOL, 1, 0, 1, 1, TX_S_BRAKEHINT, TX_H_BRAKEHINT, NULL, 0, 0, 0 },
    { "CurveLead", T_INT, 16, 8, 30, 1, TX_S_CURVELEAD, TX_H_CURVELEAD, NULL, 0, 0, 2 },
    { "PlaceCalls", T_BOOL, 1, 0, 1, 1, TX_S_PLACECALLS, TX_H_PLACECALLS, NULL, 0, SMP_PLACE_UP, 0 },
    { "LapCalls", T_BOOL, 1, 0, 1, 1, TX_S_LAPCALLS, TX_H_LAPCALLS, NULL, 0, SMP_LAP, 0 },
    { "TimeWarn", T_BOOL, 1, 0, 1, 1, TX_S_TIMEWARN, TX_H_TIMEWARN, NULL, 0, SMP_TIMEWARN, 0 },
    { "BoostTones", T_BOOL, 1, 0, 1, 1, TX_S_BOOSTTONES, TX_H_BOOSTTONES, NULL, 0, SMP_BOOST, 0 },

    { "SteerTone", T_BOOL, 1, 0, 1, 1, TX_S_STEERTONE, TX_H_STEERTONE, NULL, 0, SMP_STEER, 0 },
    { "Corridor", T_INT, 50, 10, 90, 10, TX_S_CORRIDOR, TX_H_CORRIDOR, NULL, 0, 0, 1 },
    { "EdgeWarn", T_BOOL, 1, 0, 1, 1, TX_S_EDGEWARN, TX_H_EDGEWARN, NULL, 0, SMP_EDGE, 0 },
    { "OffTrackHint", T_BOOL, 1, 0, 1, 1, TX_S_OFFTRACK, TX_H_OFFTRACK, NULL, 0, SMP_OFFTRACK, 0 },
    { "WrongWayHint", T_BOOL, 1, 0, 1, 1, TX_S_WRONGWAY, TX_H_WRONGWAY, NULL, 0, SMP_WRONGWAY, 0 },

    { "OpponentKnock", T_BOOL, 1, 0, 1, 1, TX_S_OPPKNOCK, TX_H_OPPKNOCK, NULL, 0, SMP_OPP_AHEAD, 0 },
    { "OpponentVolume", T_INT, 100, 0, 200, 10, TX_S_OPPVOL, TX_H_OPPVOL, NULL, 0, SMP_OPP_AHEAD, 1 },
    { "ObstacleWarn", T_BOOL, 1, 0, 1, 1, TX_S_OBSTACLES, TX_H_OBSTACLES, NULL, 0, SMP_OBSTACLE, 0 },

    { "ToneVolume", T_INT, 70, 0, 100, 10, TX_S_TONEVOL, TX_H_TONEVOL, NULL, 0, SMP_MENU, 1 },
    { "MenuTonePreview", T_BOOL, 1, 0, 1, 1, TX_S_MENUTONES, TX_H_MENUTONES, NULL, 0, 0, 0 },

    { "SteerAssist", T_INT, 0, 0, 100, 10, TX_S_STEERASSIST, TX_H_STEERASSIST, NULL, 0, 0, 1 },
    { "AutoReturn", T_BOOL, 1, 0, 1, 1, TX_S_AUTORETURN, TX_H_AUTORETURN, NULL, 0, SMP_ONTRACK, 0 },

    { "PadMenu", T_CHOICE, 1, 0, 5, 1, TX_S_PADMENU, TX_H_PADMENU, NC(ch_padbtn), 0, 0 },
    { "PadStatus", T_CHOICE, 5, 0, 5, 1, TX_S_PADSTATUS, TX_H_PADSTATUS, NC(ch_padbtn), 0, 0 },
    { "PadReturn", T_CHOICE, 4, 0, 5, 1, TX_S_PADRETURN, TX_H_PADRETURN, NC(ch_padbtn), 0, 0 },
    { "PadStop", T_CHOICE, 0, 0, 5, 1, TX_S_PADSTOP, TX_H_PADSTOP, NC(ch_padbtn), 0, 0 },

    { "VerboseLog", T_BOOL, 0, 0, 1, 1, TX_S_VERBOSE, TX_H_VERBOSE, NULL, 0, 0, 0 },
    { "MenuEveryStart", T_BOOL, 0, 0, 1, 1, TX_S_MENUEVERYSTART, TX_H_MENUEVERYSTART, NULL, 0, 0, 0 },
    { "WallCalls", T_BOOL, 1, 0, 1, 1, TX_S_WALLCALLS, TX_H_WALLCALLS, NULL, 0, SMP_WALL, 0 },
    { "SteerGuard", T_BOOL, 0, 0, 1, 1, TX_S_STEERGUARD, TX_H_STEERGUARD, NULL, 0, 0, 0 },
};
