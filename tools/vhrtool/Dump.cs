using System; using System.IO; using System.Linq; using System.Text;
using UndertaleModLib; using UndertaleModLib.Models; using UndertaleModLib.Decompiler;

// Analysis helper: decompiles the game's GML so the mod can be written against it.
static partial class P {
  static UndertaleData Load(string p){ using var fs=File.OpenRead(p); return UndertaleIO.Read(fs, (w,b)=>Console.Error.WriteLine("WARN "+w), m=>{}); }
  static int Dump(string win, string outdir){
    var d=Load(win);
    Directory.CreateDirectory(outdir);
    var info=new StringBuilder();
    info.AppendLine($"GM {d.GeneralInfo.Major}.{d.GeneralInfo.Minor}.{d.GeneralInfo.Release}.{d.GeneralInfo.Build} bc {d.GeneralInfo.BytecodeVersion} name {d.GeneralInfo.Name?.Content} display {d.GeneralInfo.DisplayName?.Content}");
    info.AppendLine("ROOMS: "+string.Join(", ", d.Rooms.Select(r=>r.Name.Content)));
    foreach(var o in d.GameObjects){ info.Append("OBJ "+o.Name.Content+" parent="+(o.ParentId?.Name.Content??"-")+" events:"); for(int t=0;t<o.Events.Count;t++) foreach(var e in o.Events[t]) info.Append($" {(EventType)t}:{e.EventSubtype}"); info.AppendLine(); }
    foreach(var s in d.Scripts) info.AppendLine("SCRIPT "+s.Name.Content+" -> "+s.Code?.Name.Content);
    foreach(var e in d.Extensions){ info.AppendLine("EXT "+e.Name.Content); foreach(var f in e.Files) { info.AppendLine("  file "+f.Filename.Content); foreach(var fn in f.Functions) info.AppendLine("   fn "+fn.Name.Content+" ext="+fn.ExtName.Content);} }
    File.WriteAllText(Path.Combine(outdir,"_info.txt"), info.ToString());
    var g=new GlobalDecompileContext(d); var set=d.ToolInfo.DecompilerSettings;
    var cd=Path.Combine(outdir,"code"); Directory.CreateDirectory(cd); int ok=0, fail=0;
    foreach(var c in d.Code){ if(c.ParentEntry!=null) continue;
      string txt; try{ txt=new Underanalyzer.Decompiler.DecompileContext(g,c,set).DecompileToString(); ok++; } catch(Exception ex){ txt="/* DECOMPILE FAILED: "+ex.Message+" */"; fail++; }
      File.WriteAllText(Path.Combine(cd, c.Name.Content+".gml"), txt); }
    var sb=new StringBuilder(); foreach(var s in d.Strings) sb.AppendLine(s.Content.Replace("\n","\\n")); File.WriteAllText(Path.Combine(outdir,"_strings.txt"), sb.ToString());
    Console.WriteLine($"decompiled {ok}, failed {fail}"); return 0;
  }
  static int Main(string[] a){
    if(a[0]=="dump") return Dump(a[1],a[2]);
    if(a[0]=="patch") return Patch(a[1],a[2],a[3]);
    return 1;
  }
}
