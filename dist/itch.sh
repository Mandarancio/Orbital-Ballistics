#!/bin/sh
# Builds the downloads for itch.io in build/: the .love file, and versions for
# Windows and Linux with LÖVE inside. Usage: dist/itch.sh (from the repo root)
set -e
LOVE=11.5
URL=https://github.com/love2d/love/releases/download/$LOVE
NAME=orbital-ballistics
make love
mkdir -p build/cache
fetch() {
  [ -f "build/cache/$1" ] || { curl -fL -o "build/cache/$1.part" "$URL/$1" && mv "build/cache/$1.part" "build/cache/$1"; }
}
fetch love-$LOVE-win64.zip
fetch love-$LOVE-x86_64.AppImage

rm -rf build/$NAME-windows build/$NAME-linux build/*.zip build/*.tar.gz build/tmp
cp planetary-ballistics.love build/$NAME.love

mkdir -p build/tmp build/$NAME-windows
unzip -q build/cache/love-$LOVE-win64.zip -d build/tmp
W=build/tmp/love-$LOVE-win64
cat $W/love.exe planetary-ballistics.love > build/$NAME-windows/OrbitalBallistics.exe
cp $W/*.dll build/$NAME-windows
cp $W/license.txt build/$NAME-windows/LICENSE.love.txt
cp LICENSE dist/LICENSE.whitrabt.txt build/$NAME-windows
(cd build && zip -qr9 $NAME-windows.zip $NAME-windows)

chmod +x build/cache/love-$LOVE-x86_64.AppImage
(cd build/tmp && ../cache/love-$LOVE-x86_64.AppImage --appimage-extract >/dev/null)
mv build/tmp/squashfs-root build/$NAME-linux
cp planetary-ballistics.love build/$NAME-linux/game.love
cp LICENSE dist/LICENSE.whitrabt.txt build/$NAME-linux
cat > build/$NAME-linux/OrbitalBallistics <<'R'
#!/bin/sh
here="$(dirname "$(readlink -f "$0")")"
exec "$here/AppRun" "$here/game.love" "$@"
R
chmod +x build/$NAME-linux/OrbitalBallistics
tar -C build -czf build/$NAME-linux.tar.gz $NAME-linux
rm -rf build/tmp
ls -lh build/$NAME.love build/$NAME-windows.zip build/$NAME-linux.tar.gz
