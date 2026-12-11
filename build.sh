#!/bin/sh
# deps (Ubuntu): openjdk-17-jdk-headless aapt apksigner zipalign dalvik-exchange android-sdk-platform-23 zip
set -e
cd "$(dirname "$0")"
J=/usr/lib/android-sdk/platforms/android-23/android.jar
rm -rf out; mkdir -p out/obj out/module
javac -nowarn --release 8 -cp $J -d out/obj app/src/com/netfusion/app/*.java
dalvik-exchange --dex --output=out/classes.dex out/obj
aapt package -f -M app/AndroidManifest.xml -S app/res -A app/assets -I $J -F out/u.apk
(cd out && aapt add u.apk classes.dex > /dev/null)
zipalign -f 4 out/u.apk out/a.apk
KS=${KEYSTORE:-out/debug.keystore}; PASS=${KEYPASS:-android}
[ -z "$CI" ] || [ -n "$KEYSTORE" ] || { echo "CI butuh KEYSTORE tetap" >&2; exit 1; }
[ -z "$KEYSTORE" ] || [ -f "$KEYSTORE" ] || { echo "keystore tidak ada: $KEYSTORE" >&2; exit 1; }
[ -f "$KS" ] || keytool -genkeypair -keystore "$KS" -storepass "$PASS" -keypass "$PASS" -alias nf -keyalg RSA -validity 10000 -dname CN=NetFusion
apksigner sign --ks "$KS" --ks-pass "pass:$PASS" --out out/NetFusion.apk out/a.apk
cp -r module/. out/module/; cp out/NetFusion.apk out/module/
(cd out/module && zip -qr9 ../NetFusion-module.zip .)
