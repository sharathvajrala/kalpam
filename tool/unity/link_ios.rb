# Embeds a prebuilt UnityFramework.framework in the Runner target, the
# step flutter_embed_unity 2.0.0 documents as "Frameworks, Libraries and
# Embedded Content -> UnityFramework.framework (Embed & Sign)". The plugin
# loads it at runtime from Runner.app/Frameworks, so it is embedded, not
# linked. Also moves "Thin Binary" below "Embed Frameworks" (build cycle).
#
#   ruby tool/unity/link_ios.rb ios/Runner.xcodeproj UnityFrameworkBuild/UnityFramework.framework
require 'xcodeproj'

proj_path, fw_rel = ARGV
abort "usage: link_ios.rb <Runner.xcodeproj> <framework path relative to ios/>" unless proj_path && fw_rel

project = Xcodeproj::Project.open(proj_path)
target = project.targets.find { |t| t.name == 'Runner' } or abort 'Runner target not found'

group = project.main_group.find_subpath('Frameworks', true)
ref = group.files.find { |f| f.path == fw_rel }
unless ref
  ref = group.new_reference(fw_rel)
  ref.source_tree = 'SOURCE_ROOT'
  ref.last_known_file_type = 'wrapper.framework'
  ref.name = 'UnityFramework.framework'
end

embed = target.copy_files_build_phases.find { |p| p.symbol_dst_subfolder_spec == :frameworks }
unless embed
  embed = target.new_copy_files_build_phase('Embed Frameworks')
  embed.symbol_dst_subfolder_spec = :frameworks
end
unless embed.files_references.include?(ref)
  bf = embed.add_file_reference(ref, true)
  bf.settings = { 'ATTRIBUTES' => %w[CodeSignOnCopy RemoveHeadersOnCopy] }
end

dir = File.dirname(fw_rel)
target.build_configurations.each do |c|
  fsp = c.build_settings['FRAMEWORK_SEARCH_PATHS'] || ['$(inherited)']
  fsp = [fsp] if fsp.is_a?(String)
  entry = "$(PROJECT_DIR)/#{dir}"
  fsp << entry unless fsp.include?(entry)
  c.build_settings['FRAMEWORK_SEARCH_PATHS'] = fsp
end

thin = target.build_phases.find { |p| p.respond_to?(:name) && p.name == 'Thin Binary' }
if thin
  target.build_phases.delete(thin)
  target.build_phases << thin
end

project.save
puts "Embedded #{fw_rel} in Runner (Embed Frameworks: #{embed.files.map { |f| f.display_name }.join(', ')})"
puts "Build phases: #{target.build_phases.map(&:display_name).join(' -> ')}"
