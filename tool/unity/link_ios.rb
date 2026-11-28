# Puts a prebuilt UnityFramework.framework inside Runner.app/Frameworks,
# where flutter_embed_unity 2.0.0 loads it at runtime. The plugin compiles
# and links against its own UnityFramework stub (a Swift package binary
# target), so the real framework must NOT be a file reference in the Runner
# project: a second "UnityFramework" there makes Xcode 26 fail with "Unable
# to resolve module dependency: 'UnityFramework'", and the CocoaPods route
# fails to link (_OBJC_CLASS_$_UnityFramework). A Run Script phase copies
# and signs it instead, after the other frameworks are embedded.
#
#   ruby tool/unity/link_ios.rb ios/Runner.xcodeproj UnityFrameworkBuild/UnityFramework.framework
require 'xcodeproj'

proj_path, fw_rel = ARGV
abort "usage: link_ios.rb <Runner.xcodeproj> <framework path relative to ios/>" unless proj_path && fw_rel

project = Xcodeproj::Project.open(proj_path)
target = project.targets.find { |t| t.name == 'Runner' } or abort 'Runner target not found'

name = 'Embed UnityFramework'
phase = target.shell_script_build_phases.find { |p| p.name == name } || target.new_shell_script_build_phase(name)
phase.shell_path = '/bin/sh'
phase.input_paths = ["$(PROJECT_DIR)/#{fw_rel}"]
phase.output_paths = ['$(TARGET_BUILD_DIR)/$(FRAMEWORKS_FOLDER_PATH)/UnityFramework.framework']
phase.shell_script = <<~SH
  set -e
  SRC="${PROJECT_DIR}/#{fw_rel}"
  DST="${TARGET_BUILD_DIR}/${FRAMEWORKS_FOLDER_PATH}"
  mkdir -p "$DST"
  rm -rf "$DST/UnityFramework.framework"
  cp -R "$SRC" "$DST/"
  rm -rf "$DST/UnityFramework.framework/Headers" "$DST/UnityFramework.framework/Modules"
  if [ -n "${EXPANDED_CODE_SIGN_IDENTITY:-}" ] && [ "${CODE_SIGNING_ALLOWED:-YES}" != "NO" ]; then
    codesign --force --sign "$EXPANDED_CODE_SIGN_IDENTITY" --timestamp=none "$DST/UnityFramework.framework"
  fi
  echo "Embedded UnityFramework.framework ($(du -sh "$DST/UnityFramework.framework" | cut -f1))"
SH

# Keep it after the standard embed phase, and Thin Binary last.
target.build_phases.delete(phase)
target.build_phases << phase
thin = target.build_phases.find { |p| p.respond_to?(:name) && p.name == 'Thin Binary' }
if thin
  target.build_phases.delete(thin)
  target.build_phases << thin
end

project.save
puts "Runner build phases: #{target.build_phases.map(&:display_name).join(' -> ')}"
