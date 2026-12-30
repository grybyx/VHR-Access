using System; using System.IO;
namespace ImageMagick {
  public enum MagickFormat { Png, Png32, Bgra, Dds, Rgba }
  public enum PixelInterpolateMethod { Nearest, Bilinear }
  public interface IPixel<T> {}
  public interface IMagickImage<T> : IDisposable { MagickFormat Format { get; set; } uint Width {get;} uint Height {get;} byte[] ToByteArray(); void Write(Stream s); }
  public class MagickReadSettings { public uint? Width {get;set;} public uint? Height {get;set;} public MagickFormat Format {get;set;} public void SetDefine(MagickFormat f, string a, int b){} public void SetDefine(MagickFormat f, string a, string b){} }
  public class MagickImage : IMagickImage<byte> {
    public MagickImage(){ throw new NotSupportedException("ImageMagick stub"); }
    public MagickImage(byte[] d){ throw new NotSupportedException("ImageMagick stub"); }
    public MagickImage(byte[] d, MagickReadSettings s){ throw new NotSupportedException("ImageMagick stub"); }
    public MagickImage(Stream d){ throw new NotSupportedException("ImageMagick stub"); }
    public MagickFormat Format {get;set;} public uint Width=>0; public uint Height=>0;
    public byte[] ToByteArray()=>null; public void Write(Stream s){} public void Dispose(){}
    public object GetPixelsUnsafe()=>null; public object GetPixels()=>null;
  }
}
namespace ICSharpCode.SharpZipLib.BZip2 {
  public static class BZip2 {
    public static void Decompress(Stream i, Stream o, bool own){ throw new NotSupportedException("BZip2 stub"); }
    public static void Compress(Stream i, Stream o, bool own, int level){ throw new NotSupportedException("BZip2 stub"); }
  }
}
namespace UndertaleModLib.Util {
  public class TextureWorker : IDisposable { public void Dispose(){} public static ImageMagick.MagickImage ReadBGRAImageFromFile(string f){ throw new NotSupportedException(); } public static byte[] ReadMaskData(string f,int w,int h){ throw new NotSupportedException(); } }
  public sealed class TextureGroupPacker {
    [Flags] public enum BorderFlags { None=0, Enabled=1, ExtraBorder=2 }
    public TextureGroupPacker(int maxTextureSize = 2048, int border = 2, bool allowCrop = true, GMImage.ImageFormat format = GMImage.ImageFormat.Png){}
    public UndertaleModLib.Models.UndertaleTexturePageItem AddImage(ImageMagick.MagickImage img, BorderFlags f, bool crop){ throw new NotSupportedException(); }
    public void PackPages(){ throw new NotSupportedException(); } public void ImportToData(UndertaleData d){ throw new NotSupportedException(); }
  }
}
