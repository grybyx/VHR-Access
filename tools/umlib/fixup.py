#!/usr/bin/env python3
"""Removes the parts of UndertaleModLib that need NuGet-only packages (ImageMagick, Roslyn scripting).
Usage: fixup.py <path to UndertaleModLib>"""
import sys, re, os
P = sys.argv[1].rstrip('/') + '/'

def stub(path, sigs):
    s = open(path, encoding='utf-8-sig').read()
    for sig in sigs:
        i = s.find(sig)
        if i < 0:
            print("nicht gefunden:", path, sig); continue
        j = s.index('{', i); d = 0; k = j
        while True:
            c = s[k]
            if c == '{': d += 1
            elif c == '}':
                d -= 1
                if d == 0: break
            k += 1
        s = s[:j] + '{ throw new System.NotSupportedException(); }' + s[k+1:]
    open(path, 'w', encoding='utf-8').write(s)

def sub(path, pat, rep):
    s = open(path, encoding='utf-8-sig').read()
    s = re.sub(pat, rep, s)
    open(path, 'w', encoding='utf-8').write(s)

for f in ['Models/UndertaleShader.cs', 'Models/UndertaleEmbeddedTexture.cs']:
    sub(P + f, r'(?m)^using Microsoft\.CodeAnalysis;\s*$', '')
stub(P + 'Models/UndertaleTexturePageItem.cs', ['public void ReplaceTexture(MagickImage replaceImage)'])
stub(P + 'Util/GMImage.cs', ['private static void AddMagickToPngSettings', 'private MagickReadSettings GetMagickRawToPngSettings',
     'private MagickReadSettings GetMagickDdsToPngSettings', 'public MagickImage GetMagickImage()', 'public static GMImage FromMagickImage',
     'public void SavePng(Stream stream)', 'public GMImage ConvertToRawBgra()', 'public GMImage ConvertToPng()'])
for f in ['SerializableBackground.cs', 'SerializableFont.cs', 'SerializableSprite.cs']:
    p = P + 'Project/SerializableAssets/' + f
    stub(p, ['public void ImportTextures('])
    sub(p, r'projectContext\.TextureWorker\.ExportAsPNG\(.*\);', 'throw new System.NotSupportedException();')
    sub(p, r'TextureWorker\.ExportCollisionMaskPNG\(.*\);', 'throw new System.NotSupportedException();')
sub(P + 'Project/ProjectContext.cs', r'(?m)^(\s*)(RunPreImportScripts\(\);|RunPreAssetImportScripts\(\);|RunPostImportScripts\(\);|DeinitializeScripting\(\);)', r'\1// \2')
print("fixup fertig")
