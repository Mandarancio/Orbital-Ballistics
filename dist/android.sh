#!/bin/sh
# Builds the Android version, build/OrbitalBallistics.apk: the official LÖVE app
# with the game inside, and its own name, icon and permissions (none).
# Usage: dist/android.sh (from the repo root)
# Needs java, curl, zip, unzip, rsvg-convert and ImageMagick. The other tools are
# downloaded to build/cache.
#
# The APK is signed with the key in $KEYSTORE, made the first time. Keep a copy of
# it, out of the repository: phones accept an update only with the same key.
set -e
NAME=orbital-ballistics
ID=io.github.mandarancio.Orbital-Ballistics
PACKAGE=io.github.mandarancio.orbitalballistics
KEYSTORE=${KEYSTORE:-$HOME/.android/$NAME.keystore}
export KEYSTORE_PASS=${KEYSTORE_PASS:-$NAME}
VERSION=$(sed -n 's/.*<release version="\([^"]*\)".*/\1/p' dist/$ID.metainfo.xml | head -1)
CODE=$(echo $VERSION | awk -F. '{print $1*10000+$2*100+$3}')
C=build/cache
make love
mkdir -p $C
fetch() {
  [ -f "$C/$1" ] || { curl -fL -o "$C/$1.part" "$2" && mv "$C/$1.part" "$C/$1"; }
}
fetch love-11.5a-embed.apk https://github.com/love2d/love-android/releases/download/11.5a/love-11.5-android-embed-norecording.apk
fetch apktool.jar https://github.com/iBotPeaches/Apktool/releases/download/v3.0.3/apktool_3.0.3.jar
fetch build-tools.zip https://dl.google.com/android/repository/build-tools_r35_linux.zip
[ -d $C/build-tools ] || { unzip -q $C/build-tools.zip -d $C/build-tools.part && mv $C/build-tools.part $C/build-tools; }
T=$C/build-tools/android-15

A=build/android
rm -rf $A
java -jar $C/apktool.jar d -q -f -o $A $C/love-11.5a-embed.apk
cp $NAME.love $A/assets/game.love
# permissions: the game needs none
sed -i -e '/uses-permission.*android\.permission\./d' -e '/hardware\.bluetooth/d' \
  -e "s/org\.love2d\.android\.\(DYNAMIC\|androidx\)/$PACKAGE.\1/g" \
  -e "s/package=\"org\.love2d\.android\"/package=\"$PACKAGE\"/" \
  -e 's/LÖVE for Android/Orbital Ballistics/g' \
  -e 's/android:usesCleartextTraffic="true"//' \
  -e 's/screenOrientation="landscape"/screenOrientation="sensorLandscape"/' $A/AndroidManifest.xml
sed -i -e "s/versionCode:.*/versionCode: $CODE/" -e "s/versionName:.*/versionName: $VERSION/" $A/apktool.yml

# icon: the whole drawing for old versions; since Android 8 the launcher cuts the
# shape, so there the television is smaller, on a background of the same color
for i in mdpi:48 hdpi:72 xhdpi:96 xxhdpi:144 xxxhdpi:192; do
  rsvg-convert -w ${i#*:} -h ${i#*:} -o $A/res/drawable-${i%:*}/love.png dist/$ID.svg
done
rsvg-convert -w 320 -h 320 -o build/foreground.png dist/$ID.svg
magick build/foreground.png -background none -gravity center -extent 432x432 PNG32:$A/res/drawable-xxxhdpi/love_foreground.png
rm build/foreground.png
mkdir -p $A/res/drawable-anydpi-v26
cat > $A/res/drawable-anydpi-v26/love.xml <<'X'
<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/love_background"/>
    <foreground android:drawable="@drawable/love_foreground"/>
</adaptive-icon>
X
cat > $A/res/values/love_background.xml <<'X'
<?xml version="1.0" encoding="utf-8"?>
<resources><color name="love_background">#ffd2c6ac</color></resources>
X

java -jar $C/apktool.jar b -q -o build/unsigned.apk $A
$T/zipalign -f -p 4 build/unsigned.apk build/aligned.apk
if [ ! -f "$KEYSTORE" ]; then
  mkdir -p "$(dirname "$KEYSTORE")"
  (umask 077 && keytool -genkeypair -keystore "$KEYSTORE" -storepass:env KEYSTORE_PASS -alias $NAME \
    -keyalg RSA -keysize 4096 -validity 20000 -dname "CN=Orbital Ballistics")
  echo "New signing key: $KEYSTORE (keep a copy)"
fi
$T/apksigner sign --ks "$KEYSTORE" --ks-pass env:KEYSTORE_PASS --out build/OrbitalBallistics.apk build/aligned.apk
$T/apksigner verify build/OrbitalBallistics.apk
rm -rf $A build/unsigned.apk build/aligned.apk build/OrbitalBallistics.apk.idsig
ls -lh build/OrbitalBallistics.apk
