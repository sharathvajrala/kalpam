#!/usr/bin/env bash
# Builds UnityFramework.framework from a Unity export at ios/unityLibrary and
# embeds it in Runner. Usage: tool/unity/link_ios.sh iphoneos|iphonesimulator
set -euo pipefail
SDK="${1:-iphoneos}"
cd "$(dirname "$0")/../.."
U=ios/unityLibrary
test -f "$U/Unity-iPhone.xcodeproj/project.pbxproj" || { echo "::error::No Unity export at $U"; exit 1; }
OUT="$PWD/ios/UnityFrameworkBuild"
rm -rf "$OUT" && mkdir -p "$OUT"
echo "== Building UnityFramework ($SDK). The IL2CPP C++ compile takes a while."
set -o pipefail
xcodebuild build \
  -project "$U/Unity-iPhone.xcodeproj" \
  -target UnityFramework \
  -configuration Release \
  -sdk "$SDK" \
  ARCHS=arm64 ONLY_ACTIVE_ARCH=NO \
  CONFIGURATION_BUILD_DIR="$OUT" \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" \
  ENABLE_BITCODE=NO \
  | tee "$OUT/../unityframework-build.log" | grep -E "error:|BUILD (SUCCEEDED|FAILED)" || true
test -d "$OUT/UnityFramework.framework" || { echo "::error::UnityFramework.framework was not built. Last lines:"; tail -60 "$OUT/../unityframework-build.log"; exit 1; }
echo "== UnityFramework.framework"
du -sh "$OUT/UnityFramework.framework"
ls "$OUT/UnityFramework.framework" | head -20
lipo -info "$OUT/UnityFramework.framework/UnityFramework" || true
test -d "$OUT/UnityFramework.framework/Data" && echo "Data folder embedded in the framework" || echo "::warning::No Data folder inside UnityFramework.framework"
# Hand the real framework to the plugin. flutter_embed_unity 2.0.0's
# CocoaPods spec vendors UnityFrameworkStubs/StaticFramework/UnityFramework.xcframework
# (a stub with no code); replacing it with an xcframework of the real
# (dynamic) UnityFramework makes CocoaPods link it into the plugin and embed
# it in Runner.app/Frameworks, the same result as Xcode's "Embed & Sign" step.
# Its Swift Package route cannot be used: Xcode 26 fails on the stub with
# "Unable to resolve module dependency: 'UnityFramework'".
flutter config --no-enable-swift-package-manager
PLUG=$(python3 - <<'PY'
import json, urllib.parse
d = json.load(open('.dart_tool/package_config.json'))
p = [x for x in d['packages'] if x['name'] == 'flutter_embed_unity_2022_3_ios'][0]['rootUri']
print(urllib.parse.unquote(p.replace('file://', '')))
PY
)
STUB="$PLUG/ios/flutter_embed_unity_2022_3_ios/UnityFrameworkStubs/StaticFramework/UnityFramework.xcframework"
test -d "$(dirname "$STUB")" || { echo "::error::Plugin stub folder not found at $STUB"; exit 1; }
rm -rf "$STUB"
xcodebuild -create-xcframework -framework "$OUT/UnityFramework.framework" -output "$STUB"
echo "== Plugin now vendors the real UnityFramework: $(du -sh "$STUB" | cut -f1)"
ls "$STUB"
# Undo any earlier Runner-project edits from the previous approach.
git checkout -- ios/Runner.xcodeproj/project.pbxproj 2>/dev/null || true
