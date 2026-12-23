#!/bin/sh
# Builds the downloads for itch.io in build/: the .love file, and versions for
# Windows and Linux with LÖVE inside, both as a single executable and as an
# archive. Usage: dist/itch.sh (from the repo root)
# Needs curl, zip, unzip, mksquashfs, ImageMagick and the mingw-w64 compiler.
set -e
LOVE=11.5
URL=https://github.com/love2d/love/releases/download/$LOVE
NAME=orbital-ballistics
ID=io.github.mandarancio.Orbital_Ballistics
VERSION=$(sed -n 's/.*<release version="\([^"]*\)".*/\1/p' dist/$ID.metainfo.xml | head -1)
RUNTIME=https://github.com/AppImage/type2-runtime/releases/download/20251108/runtime-x86_64
make love
mkdir -p build/cache
fetch() {
  [ -f "build/cache/$1" ] || { curl -fL -o "build/cache/$1.part" "$URL/$1" && mv "build/cache/$1.part" "build/cache/$1"; }
}
fetch love-$LOVE-win64.zip
fetch love-$LOVE-x86_64.AppImage
[ -f build/cache/runtime ] || { curl -fL -o build/cache/runtime.part $RUNTIME && mv build/cache/runtime.part build/cache/runtime; }

rm -rf build/$NAME-windows build/$NAME-linux build/*.zip build/*.tar.gz build/*.exe build/*.AppImage build/tmp
cp orbital-ballistics.love build/$NAME.love

mkdir -p build/tmp build/$NAME-windows
unzip -q build/cache/love-$LOVE-win64.zip -d build/tmp
W=build/tmp/love-$LOVE-win64
cat $W/love.exe orbital-ballistics.love > build/$NAME-windows/OrbitalBallistics.exe
cp $W/*.dll build/$NAME-windows
cp $W/license.txt build/$NAME-windows/LICENSE.love.txt
cp LICENSE dist/LICENSE.whitrabt.txt build/$NAME-windows
(cd build && zip -qr9 $NAME-windows.zip $NAME-windows)

# single file for Windows: all the files as resources of dist/windows.c
R=build/tmp/windows.rc
magick src/assets/icon.png -define icon:auto-resize=256,64,48,32,16 build/tmp/icon.ico
cat > build/tmp/manifest.xml <<'X'
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<assembly xmlns="urn:schemas-microsoft-com:asm.v1" manifestVersion="1.0">
  <trustInfo xmlns="urn:schemas-microsoft-com:asm.v3"><security><requestedPrivileges>
    <requestedExecutionLevel level="asInvoker" uiAccess="false"/>
  </requestedPrivileges></security></trustInfo>
</assembly>
X
V=$(echo $VERSION | tr . ,),0
cat > $R <<X
1 ICON "build/tmp/icon.ico"
1 24 "build/tmp/manifest.xml"
1 VERSIONINFO FILEVERSION $V PRODUCTVERSION $V
BEGIN
  BLOCK "StringFileInfo" BEGIN BLOCK "040904b0" BEGIN
    VALUE "FileDescription", "Orbital Ballistics"
    VALUE "ProductName", "Orbital Ballistics"
    VALUE "FileVersion", "$VERSION"
    VALUE "ProductVersion", "$VERSION"
    VALUE "LegalCopyright", "Martino Ferrari, GPL-3.0"
  END END
  BLOCK "VarFileInfo" BEGIN VALUE "Translation", 0x409, 1200 END
END
X
# LANGUAGE keeps apart the strings of two lines, or windres joins them
for f in build/$NAME-windows/*; do
  echo "LANGUAGE 9, 1" >> $R
  echo "\"$(basename $f)\" RCDATA \"$f\"" >> $R
done
x86_64-w64-mingw32-windres $R -O coff -o build/tmp/windows.o
x86_64-w64-mingw32-gcc -Os -Wall -Wextra -s -mwindows -nostdlib -ffreestanding -fno-stack-protector -Wl,-e,start \
  dist/windows.c build/tmp/windows.o -o build/OrbitalBallistics.exe -lkernel32 -luser32

chmod +x build/cache/love-$LOVE-x86_64.AppImage
(cd build/tmp && ../cache/love-$LOVE-x86_64.AppImage --appimage-extract >/dev/null)
mv build/tmp/squashfs-root build/$NAME-linux
cp orbital-ballistics.love build/$NAME-linux/game.love
cp LICENSE dist/LICENSE.whitrabt.txt build/$NAME-linux
cat > build/$NAME-linux/OrbitalBallistics <<'R'
#!/bin/sh
here="$(dirname "$(readlink -f "$0")")"
exec "$here/AppRun" "$here/game.love" "$@"
R
chmod +x build/$NAME-linux/OrbitalBallistics
tar -C build -czf build/$NAME-linux.tar.gz $NAME-linux

# single file for Linux: an AppImage is a small program followed by a squashfs
A=build/tmp/appdir
cp -r build/$NAME-linux $A
rm -f $A/OrbitalBallistics $A/love.desktop $A/love.svg $A/.DirIcon
mv $A/AppRun $A/love.sh
cp dist/$ID.desktop dist/$ID.svg $A
cp src/assets/icon.png $A/.DirIcon
cat > $A/AppRun <<R
#!/bin/sh
export APPDIR="\$(dirname "\$(readlink -f "\$0")")"
export SDL_VIDEO_X11_WMCLASS=$ID SDL_VIDEO_WAYLAND_WMCLASS=$ID
exec "\$APPDIR/love.sh" "\$APPDIR/game.love" "\$@"
R
chmod +x $A/AppRun
mksquashfs $A build/tmp/image -root-owned -noappend -quiet -no-progress -comp zstd
cat build/cache/runtime build/tmp/image > build/OrbitalBallistics-x86_64.AppImage
chmod +x build/OrbitalBallistics-x86_64.AppImage

rm -rf build/tmp
ls -lh build/*.exe build/*.AppImage build/$NAME.love build/*.zip build/*.tar.gz
