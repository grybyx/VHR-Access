using System; using System.IO; using System.Linq;
using UndertaleModLib; using UndertaleModLib.Models; using UndertaleModLib.Compiler;

// Build step: injects the VHRAccess GML code into a copy of data.win.
static partial class P {
  static readonly (string entry, string search, string replace)[] Hooks = {
    ("gml_Room_rm_init_Create", "instance_create(0, 0, obj_dynamic_3d_sprite_drawer);", "instance_create(0, 0, obj_dynamic_3d_sprite_drawer);\ninstance_create(0, 0, obj_vhra);"),
    ("gml_GlobalScript_draw_text_shadow_outline", "var _i, _surf;", "vh_cap(arg2, arg0, arg1);\nvar _i, _surf;"),
    ("gml_GlobalScript_drawOutline", "var xx = arg0;", "vh_cap(arg2, arg0, arg1);\nvar xx = arg0;"),
    ("gml_GlobalScript_draw_text_outline_ext", "function draw_text_outline_ext(arg0, arg1, arg2, arg3, arg4, arg5, arg6, arg7 = false)\n{", "function draw_text_outline_ext(arg0, arg1, arg2, arg3, arg4, arg5, arg6, arg7 = false)\n{\nvh_cap(arg2, arg0, arg1);"),
    ("gml_Object_obj_controller_Step_1", "obj.lstick.x = floor(input_check_axis(\"hstick\", profile, device_index, controller_type, device_strict) * ppow) / ppow;", "obj.lstick.x = floor(input_check_axis(\"hstick\", profile, device_index, controller_type, device_strict) * ppow) / ppow;\nvh_ctrl_hook();"),
    ("gml_Object_obj_main_Step_0", "if (keyboard_check_pressed(122))\n{\nglobal.new_car_draw = !global.new_car_draw;\n}", "// F11 belongs to the VHRAccess mod menu"),
  };

  static int Patch(string inWin, string gmlDir, string outWin){
    var d = Load(inWin);
    var g = new CodeImportGroup(d) { ThrowOnNoOpFindReplace = true };
    // new code: global scripts first, then object events
    var files = Directory.GetFiles(gmlDir, "*.gml").OrderBy(f => Path.GetFileName(f).StartsWith("gml_GlobalScript_") ? 0 : 1).ThenBy(f => f).ToArray();
    foreach (var f in files) {
      string name = Path.GetFileNameWithoutExtension(f);
      g.QueueReplace(name, File.ReadAllText(f));
      Console.WriteLine("neu: " + name);
    }
    foreach (var h in Hooks) { g.QueueTrimmedLinesFindReplace(h.entry, h.search, h.replace); Console.WriteLine("Hook: " + h.entry); }
    CompileResult res;
    try { res = g.Import(false); }
    catch (Exception e) { Console.Error.WriteLine("IMPORT FEHLER: " + e.Message); return 2; }
    if (!res.Successful) { Console.Error.WriteLine(res.PrintAllErrors(true)); return 3; }
    var o = d.GameObjects.ByName("obj_vhra");
    if (o == null) { Console.Error.WriteLine("obj_vhra fehlt"); return 4; }
    o.Persistent = true; o.Visible = false;
    using (var fs = File.Create(outWin)) UndertaleIO.Write(fs, d);
    Console.WriteLine("geschrieben: " + outWin);
    return 0;
  }
}
