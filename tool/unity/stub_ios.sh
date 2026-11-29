#!/usr/bin/env bash
# iOS builds WITHOUT a Unity export (stand-in sanctum): flutter_embed_unity
# still compiles against its stub UnityFramework.
# Usage: tool/unity/stub_ios.sh [iphonesimulator|iphoneos]  (default simulator)
# - Xcode 26 cannot resolve the stub through the Swift Package route or with
#   explicit Swift modules ("Unable to resolve module dependency"), so build
#   with CocoaPods and implicit modules.
# - CocoaPods puts the vendored stub on the plugin's search path only after
#   its copy phase, too late for the Swift compile ("No such module
#   'UnityFramework'"), so the stub slice goes on every target's framework
#   search path up front, as link_ios.sh does for the real framework.
# - The pub cache is shared between runs; a Unity run may have left its
#   real-framework hybrid in the plugin's stub slot. Restore the pristine stub.
# link_ios.sh, run after this, overrides these settings for Unity builds.
set -euo pipefail
SDK="${1:-iphonesimulator}"
cd "$(dirname "$0")/../.."
flutter config --no-enable-swift-package-manager
plugin_dir() {
python3 - <<'PY'
import json, urllib.parse
d = json.load(open('.dart_tool/package_config.json'))
p = [x for x in d['packages'] if x['name'] == 'flutter_embed_unity_2022_3_ios'][0]['rootUri']
print(urllib.parse.unquote(p.replace('file://', '')))
PY
}
PLUG=$(plugin_dir)
STUB="$PLUG/ios/flutter_embed_unity_2022_3_ios/UnityFrameworkStubs/StaticFramework/UnityFramework.xcframework"
if [ ! -d "$STUB/ios-arm64_x86_64-simulator" ] || [ ! -d "$STUB/ios-arm64" ]; then
  echo "== Plugin stub slot holds a Unity hybrid from the shared cache; restoring the pristine stub"
  rm -rf "$PLUG"
  flutter pub get
  PLUG=$(plugin_dir)
  STUB="$PLUG/ios/flutter_embed_unity_2022_3_ios/UnityFrameworkStubs/StaticFramework/UnityFramework.xcframework"
fi
case "$SDK" in iphonesimulator) SLICE=ios-arm64_x86_64-simulator ;; *) SLICE=ios-arm64 ;; esac
DIR="$STUB/$SLICE"
test -d "$DIR/UnityFramework.framework/Modules" || { echo "::error::No UnityFramework stub at $DIR"; exit 1; }
echo "== Stub UnityFramework on the search path: $DIR"
if [ -n "${GITHUB_ENV:-}" ]; then
  echo "FLUTTER_XCODE_SWIFT_ENABLE_EXPLICIT_MODULES=NO" >> "$GITHUB_ENV"
  echo "FLUTTER_XCODE__EXPERIMENTAL_SWIFT_EXPLICIT_MODULES=NO" >> "$GITHUB_ENV"
  echo "FLUTTER_XCODE_FRAMEWORK_SEARCH_PATHS=$DIR \$(inherited)" >> "$GITHUB_ENV"
fi
