#!/usr/bin/env bash
# Native Android WebView APK + companion ZIP, without Gradle.
# Use ANDROID_BUILD_TOOLS to select modern SDK tools (D8) or install legacy dx.
set -euo pipefail
cd "$(dirname "$0")"
AJ="${ANDROID_JAR:-/usr/lib/android-sdk/platforms/android-23/android.jar}"
KEYSTORE="${KEYSTORE:-key.jks}"
export KEYSTORE_PASS="${KEYSTORE_PASS:-android}"
if [[ -n "${ANDROID_BUILD_TOOLS:-}" ]]; then
  export PATH="$ANDROID_BUILD_TOOLS:$PATH"
fi
[[ -f "$AJ" ]] || { echo "Set ANDROID_JAR to an installed Android platform android.jar." >&2; exit 1; }
for tool in aapt zipalign apksigner zip python3 java keytool; do
  command -v "$tool" >/dev/null || { echo "Missing tool: $tool" >&2; exit 1; }
done
if [[ -n "${EXPLICIT_KEYSTORE_ONLY:-}" && ! -f "$KEYSTORE" ]]; then
  echo "Requested keystore is missing. Set KEYSTORE to your existing private keystore." >&2; exit 1
fi
if command -v javac >/dev/null; then JC=(javac); else JC=(java -m jdk.compiler/com.sun.tools.javac.Main); fi
if command -v jar >/dev/null; then JAR=(jar); else JAR=(java -m jdk.jartool/sun.tools.jar.Main); fi
rm -rf obj out assets; mkdir -p obj/classes obj/gen out assets
python3 build_ui.py
aapt package -f -m -J obj/gen -M AndroidManifest.xml -S res -I "$AJ"
"${JC[@]}" -nowarn -source 8 -target 8 -bootclasspath "$AJ" -classpath "$AJ" -d obj/classes src/in/subhrajit/pcmonitor/*.java $(find obj/gen -name R.java)
if command -v d8 >/dev/null; then
  "${JAR[@]}" cf obj/classes.jar -C obj/classes .
  d8 --min-api 24 --lib "$AJ" --output obj obj/classes.jar
else
  DX="$(command -v dalvik-exchange || command -v dx)" || { echo 'D8 or dx is required.' >&2; exit 1; }
  "$DX" --dex --output=obj/classes.dex obj/classes
fi
aapt package -f -M AndroidManifest.xml -S res -A assets -I "$AJ" -F obj/unsigned.apk
(cd obj && zip -q unsigned.apk classes.dex)
zipalign -f 4 obj/unsigned.apk obj/aligned.apk
# Preserve existing key for updates. A newly created key is suitable only for testing/fresh installs.
[ -f "$KEYSTORE" ] || keytool -genkeypair -keystore "$KEYSTORE" -storepass:env KEYSTORE_PASS -keypass:env KEYSTORE_PASS \
  -alias k -keyalg RSA -keysize 2048 -validity 10000 -dname CN=PCMonitor
apksigner sign --ks "$KEYSTORE" --ks-pass env:KEYSTORE_PASS --out "out/PC Monitor.apk" obj/aligned.apk
apksigner verify --verbose "out/PC Monitor.apk"
zipalign -c 4 "out/PC Monitor.apk"
(cd ../pc-helper && zip -q "../app/out/PC Monitor helper.zip" Install.bat install.ps1 agent.ps1 readers.ps1 trends.ps1 notify.ps1 native.cs lhm-files.txt web.html uninstall.ps1 Inter-OFL.txt && zip -qj "../app/out/PC Monitor helper.zip" ../LICENSE)
ls -l out
