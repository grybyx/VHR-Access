#!/bin/bash
# Build script for VHRAccess (Victory Heat Rally accessibility mod).
# Needs: dotnet-sdk-10.0, mono-devel (mcs), gcc-mingw-w64-x86-64, go, python3, git
# Env:   GAME_DIR  = folder with the ORIGINAL data.win of Victory Heat Rally
#        UTMT_DIR  = clone of https://github.com/UnderminersTeam/UndertaleModTool (with submodules)
#        OUT_DIR   = output folder (default ./out)
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
OUT_DIR="${OUT_DIR:-$HERE/out}"
: "${GAME_DIR:?set GAME_DIR (folder with the original data.win)}"
: "${UTMT_DIR:?set UTMT_DIR (clone of UndertaleModTool)}"
VERSION=$(grep -o 'VHRA_VERSION "[^"]*"' "$HERE/dll/vhra.c" | cut -d'"' -f2)
mkdir -p "$OUT_DIR/pkg/VHRAccess" "$OUT_DIR/tmp"
echo "== VHRAccess $VERSION"

# 1) UndertaleModLib without NuGet-only dependencies (texture conversion stubbed, not needed here)
UM="$OUT_DIR/tmp/umlib"
rm -rf "$UM"; mkdir -p "$UM/src"
cp -r "$UTMT_DIR/UndertaleModLib" "$UM/src/"
cp -r "$UTMT_DIR/Underanalyzer/Underanalyzer" "$UM/src/"
rm -rf "$UM/src/UndertaleModLib/Scripting" "$UM/src/UndertaleModLib/Util/ScriptingUtil.cs" \
       "$UM/src/UndertaleModLib/Project/ProjectContextScripts.cs" "$UM/src/UndertaleModLib/Project/ProjectContextScriptInterface.cs" \
       "$UM/src/UndertaleModLib/Util/TextureWorker.cs" "$UM/src/UndertaleModLib/Util/TextureGroupPacker.cs"
cp "$HERE/tools/umlib/"*.csproj "$UM/"
mkdir -p "$UM/stubs"; cp "$HERE/tools/umlib/stubs/"*.cs "$UM/stubs/"
(cd "$UM" && python3 "$HERE/tools/umlib/fixup.py" src/UndertaleModLib)
rm -rf "$OUT_DIR/tmp/vhrtool" "$OUT_DIR/tmp/vhrtool_bin"; cp -r "$HERE/tools/vhrtool" "$OUT_DIR/tmp/vhrtool"
sed -i "s#../umlib/#$UM/#g" "$OUT_DIR/tmp/vhrtool/vhrtool.csproj"
(cd "$OUT_DIR/tmp/vhrtool" && dotnet build -c Release -o "$OUT_DIR/tmp/vhrtool_bin" | grep -E " error |Build succeeded")

# 2) inject GML into a copy of data.win, then make the patch
dotnet "$OUT_DIR/tmp/vhrtool_bin/vhrtool.dll" patch "$GAME_DIR/data.win" "$HERE/gml" "$OUT_DIR/tmp/data_mod.win"
(cd "$HERE/patcher" && GOFLAGS=-mod=mod go build -o "$OUT_DIR/tmp/mkpatch" ./mkpatch \
   && GOOS=windows GOARCH=amd64 GOFLAGS=-mod=mod go build -ldflags "-s -w" -o "$OUT_DIR/pkg/VHRAccess_install.exe" ./install)
"$OUT_DIR/tmp/mkpatch" "$GAME_DIR/data.win" "$OUT_DIR/tmp/data_mod.win" "$OUT_DIR/pkg/VHRAccess/VHRAccess_data.vpatch"

# 3) native DLL and speech server
(cd "$HERE/dll" && x86_64-w64-mingw32-gcc -O2 -Wall -Wno-unused-function -shared -s -o "$OUT_DIR/pkg/VHRAccess/VHRAccess.dll" vhra.c \
   -lole32 -luuid -lshell32 -luser32 -static-libgcc -Wl,-Map,"$OUT_DIR/tmp/VHRAccess.map")
mcs -sdk:4.5 -platform:anycpu -target:exe -optimize+ -out:"$OUT_DIR/pkg/VHRAccess/VHRAccessSpeech.exe" "$HERE/speech/Server.cs"
mcs -sdk:4.5 -platform:x86 -target:exe -optimize+ -out:"$OUT_DIR/pkg/VHRAccess/VHRAccessSpeech32.exe" "$HERE/speech/Server.cs"
cp "$HERE/speech/VHRAccessSpeech.exe.config" "$OUT_DIR/pkg/VHRAccess/"
cp "$HERE/speech/VHRAccessSpeech.exe.config" "$OUT_DIR/pkg/VHRAccess/VHRAccessSpeech32.exe.config"

# 4) documents and scripts
cp "$HERE/dist/"* "$OUT_DIR/pkg/" 2>/dev/null || true
cp "$HERE/dist_mod/"* "$OUT_DIR/pkg/VHRAccess/" 2>/dev/null || true
echo "== fertig: $OUT_DIR/pkg"
