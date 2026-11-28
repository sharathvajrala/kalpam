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
gem list -i xcodeproj >/dev/null 2>&1 || sudo gem install xcodeproj --no-document
ruby tool/unity/link_ios.rb ios/Runner.xcodeproj UnityFrameworkBuild/UnityFramework.framework
# The plugin's Swift Package route fails to resolve the UnityFramework stub
# module when the real framework is embedded (Xcode 26: "Unable to resolve
# module dependency: 'UnityFramework'"). Its CocoaPods route vendors the stub
# as a static framework, the set-up the plugin documents, so Unity builds use
# CocoaPods for plugins.
flutter config --no-enable-swift-package-manager
