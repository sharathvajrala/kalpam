#!/usr/bin/env bash
# Links a Unity Android export (unity-export/android/unityLibrary) into the
# Flutter app at android/unityLibrary, on a machine without the Unity editor.
# The export is made in the unityci/editor container, so it points at that
# container's SDK/NDK under /opt/unity; the Gradle buildIl2Cpp task then runs
# the IL2CPP C++ compile with the NDK Unity expects. Usage: tool/unity/link_android.sh [export dir]
set -euo pipefail
cd "$(dirname "$0")/../.."
EXP="${1:-unity-export/android}"
rm -rf android/unityLibrary
mv "$EXP/unityLibrary" android/unityLibrary
U=android/unityLibrary
# Artifact upload/download drops the executable bit.
chmod -R a+x "$U/src/main/Il2CppOutputProject/IL2CPP/build/deploy" 2>/dev/null || true
find "$U" -type f \( -name '*.sh' -o -name il2cpp -o -name bee_backend -o -name UnityLinker \) -exec chmod a+x {} + || true

SDK="${ANDROID_SDK_ROOT:-${ANDROID_HOME:-/usr/local/lib/android/sdk}}"
# NDK version the export asks for (ndkVersion in build.gradle, or the
# unity.androidNdkVersion property), default Unity 6000.3's r27c.
NDKV=$(grep -rhoE "ndkVersion *=? *['\"][0-9.]+['\"]" "$U/build.gradle" 2>/dev/null | grep -oE "[0-9]+\.[0-9]+\.[0-9]+" | head -1 || true)
[ -n "$NDKV" ] || NDKV=$(grep -rhoE "unity.androidNdkVersion=[0-9.]+" "$EXP" android 2>/dev/null | cut -d= -f2 | head -1 || true)
[ -n "$NDKV" ] || NDKV=27.2.12479018
echo "== Unity export wants NDK $NDKV"
if [ ! -d "$SDK/ndk/$NDKV" ]; then
  { yes || true; } | "$SDK/cmdline-tools/latest/bin/sdkmanager" --install "ndk;$NDKV" > /dev/null
fi
NDK="$SDK/ndk/$NDKV"
test -d "$NDK" || { echo "::error::NDK $NDKV could not be installed"; exit 1; }

echo "== Paths baked into the export:"
grep -rnI "/opt/unity" "$U" --include='*.gradle' --include='*.properties' --include='*.kts' --include='*.json' --include='*.xml' | cut -c1-200 | head -20 || true
# Point every editor-container path at the runner's SDK/NDK.
grep -rlI "/opt/unity" "$U" --include='*.gradle' --include='*.properties' --include='*.kts' --include='*.json' --include='*.xml' 2>/dev/null | while read -r f; do
  sed -i -e "s#/opt/unity/Editor/Data/PlaybackEngines/AndroidPlayer/NDK#$NDK#g" \
         -e "s#/opt/unity/Editor/Data/PlaybackEngines/AndroidPlayer/SDK#$SDK#g" "$f"
done
# unity.* properties from the export root (SDK/NDK/JDK paths for buildIl2Cpp).
if [ -f "$EXP/gradle.properties" ]; then
  grep -E "^unity\." "$EXP/gradle.properties" | grep -vE "androidSdkPath|androidNdkPath|jdkPath" >> android/gradle.properties || true
fi
{
  echo "unity.androidSdkPath=$SDK"
  echo "unity.androidNdkPath=$NDK"
  echo "unity.androidNdkVersion=$NDKV"
  echo "unity.jdkPath=${JAVA_HOME:-}"
} >> android/gradle.properties
export ANDROID_NDK_ROOT="$NDK" ANDROID_NDK_HOME="$NDK"
echo "== Linked: $(ls "$U" | tr '\n' ' ')"
ls "$U/src/main/jniLibs" 2>/dev/null || true
