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
  DEPLOYMENT_POSTPROCESSING=YES STRIP_INSTALLED_PRODUCT=YES STRIP_STYLE=non-global COPY_PHASE_STRIP=YES \
  DEBUG_INFORMATION_FORMAT=dwarf-with-dsym GCC_GENERATE_DEBUGGING_SYMBOLS=NO \
  | tee "$OUT/../unityframework-build.log" | grep -E "error:|BUILD (SUCCEEDED|FAILED)" || true
test -d "$OUT/UnityFramework.framework" || { echo "::error::UnityFramework.framework was not built. Last lines:"; tail -60 "$OUT/../unityframework-build.log"; exit 1; }
# Size (founder size fix, 29 Nov 2026): no symbol table in the shipped
# binary; print what the framework is made of.
xcrun strip -x "$OUT/UnityFramework.framework/UnityFramework" 2>/dev/null || true
echo "== UnityFramework.framework"
du -sh "$OUT/UnityFramework.framework"
echo "   binary: $(du -h "$OUT/UnityFramework.framework/UnityFramework" | cut -f1)  Data: $(du -sh "$OUT/UnityFramework.framework/Data" 2>/dev/null | cut -f1)"
du -sh "$OUT/UnityFramework.framework/Data"/* 2>/dev/null | sort -h | tail -8 || true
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
# Compile against the stub's two small headers (the plugin's whole API
# surface); Unity's full header set does not build as an explicit Clang
# module on Xcode 26 ("Unable to resolve module dependency"). Link and embed
# the real binary and Data.
case "$SDK" in iphonesimulator) SLICE=ios-arm64_x86_64-simulator ;; *) SLICE=ios-arm64 ;; esac
HYB="$PWD/ios/UnityFrameworkHybrid/UnityFramework.framework"
rm -rf "$(dirname "$HYB")" && mkdir -p "$(dirname "$HYB")"
cp -R "$OUT/UnityFramework.framework" "$HYB"
rm -rf "$HYB/Headers" "$HYB/Modules"
# The pub cache is restored between runs, so the slot may already hold a
# hybrid from an earlier run (other slice name): take the stub headers from
# whichever slice is there; they are the same two small headers.
SRC="$STUB/$SLICE/UnityFramework.framework"
[ -d "$SRC/Headers" ] || SRC=$(dirname "$(find "$STUB" -type d -path '*UnityFramework.framework/Headers' | head -1)")
[ -d "$SRC/Headers" ] || { echo "::error::No UnityFramework stub headers under $STUB"; exit 1; }
echo "== Stub headers from $SRC"
cp -R "$SRC/Headers" "$HYB/Headers"
cp -R "$SRC/Modules" "$HYB/Modules"
rm -rf "$STUB"
xcodebuild -create-xcframework -framework "$HYB" -output "$STUB"
echo "== Plugin now vendors the real UnityFramework: $(du -sh "$STUB" | cut -f1)"
ls "$STUB"
# Undo any earlier Runner-project edits from the previous approach.
git checkout -- ios/Runner.xcodeproj/project.pbxproj 2>/dev/null || true
# Xcode 26 plans explicit Swift module builds before CocoaPods' copy phase
# has placed the vendored xcframework ("Unable to resolve module
# dependency: 'UnityFramework'"). Build these targets with implicit modules;
# Flutter passes FLUTTER_XCODE_* through to xcodebuild for every target.
if [ -n "${GITHUB_ENV:-}" ]; then
  echo "FLUTTER_XCODE_SWIFT_ENABLE_EXPLICIT_MODULES=NO" >> "$GITHUB_ENV"
  echo "FLUTTER_XCODE__EXPERIMENTAL_SWIFT_EXPLICIT_MODULES=NO" >> "$GITHUB_ENV"
fi
# CocoaPods only puts the vendored xcframework's slice on the plugin's search
# path after its copy phase runs, which is too late for the Swift compile
# ("No such module 'UnityFramework'"). Put the same framework on every
# target's framework search path up front.
if [ -n "${GITHUB_ENV:-}" ]; then
  echo "FLUTTER_XCODE_FRAMEWORK_SEARCH_PATHS=$(dirname "$HYB") \$(inherited)" >> "$GITHUB_ENV"
fi
# The plugin's static library references the UnityFramework class, so the
# app itself must link the framework ("Undefined symbol:
# _OBJC_CLASS_$_UnityFramework" otherwise). Check the class is exported,
# then link it into every target explicitly.
echo "== Exported UnityFramework class symbol:"
nm -gU "$HYB/UnityFramework" 2>/dev/null | grep 'OBJC_CLASS_\$_UnityFramework$' || echo "::warning::UnityFramework class symbol not exported by $HYB/UnityFramework"
if [ -n "${GITHUB_ENV:-}" ]; then
  echo "FLUTTER_XCODE_OTHER_LDFLAGS=\$(inherited) -F$(dirname "$HYB") -framework UnityFramework" >> "$GITHUB_ENV"
  # Unity builds UnityFramework for arm64 only (device, and the Apple-silicon
  # Simulator). A generic simulator build also asks for x86_64, which has no
  # UnityFramework slice ("Undefined symbols for architecture x86_64").
  echo "FLUTTER_XCODE_ARCHS=arm64" >> "$GITHUB_ENV"
  echo "FLUTTER_XCODE_EXCLUDED_ARCHS=x86_64" >> "$GITHUB_ENV"
fi
