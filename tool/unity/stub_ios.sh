#!/usr/bin/env bash
# iOS builds WITHOUT a Unity export (stand-in sanctum): flutter_embed_unity
# still compiles against its stub UnityFramework. Xcode 26 cannot resolve
# that stub through the Swift Package route or with explicit Swift modules
# ("Unable to resolve module dependency: 'UnityFramework'"), so build with
# CocoaPods and implicit modules, the same settings link_ios.sh uses for the
# real framework. Safe to run before link_ios.sh too.
set -euo pipefail
flutter config --no-enable-swift-package-manager
if [ -n "${GITHUB_ENV:-}" ]; then
  echo "FLUTTER_XCODE_SWIFT_ENABLE_EXPLICIT_MODULES=NO" >> "$GITHUB_ENV"
  echo "FLUTTER_XCODE__EXPERIMENTAL_SWIFT_EXPLICIT_MODULES=NO" >> "$GITHUB_ENV"
fi
