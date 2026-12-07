#!/usr/bin/env ruby
# Optional regeneration; the generated project is committed and opens directly.
require 'xcodeproj'
root = File.expand_path('..', __dir__)
project = Xcodeproj::Project.new(File.join(root, 'BuildFlo.xcodeproj'))
app = project.new_target(:application, 'BuildFlo', :ios, '17.0')
app_group = project.main_group.new_group('BuildFlo', 'BuildFlo')
Dir.glob(File.join(root, 'BuildFlo', '**', '*.swift')).sort.each do |path|
  ref = app_group.new_file(path.delete_prefix(File.join(root, 'BuildFlo') + '/'))
  app.source_build_phase.add_file_reference(ref)
end
resources = app_group.new_file('Resources/Assets.xcassets')
app.resources_build_phase.add_file_reference(resources)
app.resources_build_phase.add_file_reference(app_group.new_file('Resources/PrivacyInfo.xcprivacy'))
Dir.glob(File.join(root, 'BuildFlo/Resources', '*.png')).sort.each { |path| app.resources_build_phase.add_file_reference(app_group.new_file('Resources/' + File.basename(path))) }
app.build_configurations.each do |config|
  config.build_settings.merge!({ 'PRODUCT_BUNDLE_IDENTIFIER' => 'com.buildflo.ios', 'SWIFT_VERSION' => '5.0', 'TARGETED_DEVICE_FAMILY' => '1,2', 'GENERATE_INFOPLIST_FILE' => 'YES', 'INFOPLIST_KEY_CFBundleDisplayName' => 'BuildFlo', 'INFOPLIST_KEY_UILaunchScreen_Generation' => 'YES', 'INFOPLIST_KEY_UIApplicationSceneManifest_Generation' => 'YES', 'INFOPLIST_KEY_UISupportedInterfaceOrientations_iPhone' => 'UIInterfaceOrientationPortrait UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight', 'INFOPLIST_KEY_UISupportedInterfaceOrientations_iPad' => 'UIInterfaceOrientationPortrait UIInterfaceOrientationPortraitUpsideDown UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight', 'INFOPLIST_KEY_LSSupportsOpeningDocumentsInPlace' => 'YES', 'MARKETING_VERSION' => '0.1.0', 'CURRENT_PROJECT_VERSION' => '1', 'CODE_SIGN_STYLE' => 'Automatic', 'ASSETCATALOG_COMPILER_APPICON_NAME' => 'AppIcon', 'SWIFT_EMIT_LOC_STRINGS' => 'YES', 'SUPPORTS_MACCATALYST' => 'NO' })
  config.build_settings['SWIFT_ACTIVE_COMPILATION_CONDITIONS'] = 'DEBUG' if config.name == 'Debug'
  config.build_settings['INFOPLIST_FILE'] = config.name == 'Debug' ? 'BuildFlo/Resources/DebugInfo.plist' : 'BuildFlo/Resources/Info.plist'
  # Xcode 15's simulator asset helper is signature-invalid on this development Mac.
  # PNG fallback icons are bundled; device/Release builds retain the asset catalog.
  config.build_settings['EXCLUDED_SOURCE_FILE_NAMES[sdk=iphonesimulator*]'] = 'Assets.xcassets' if config.name == 'Debug'
end
unit = project.new_target(:unit_test_bundle, 'BuildFloTests', :ios, '17.0')
ui = project.new_target(:ui_test_bundle, 'BuildFloUITests', :ios, '17.0')
[unit, ui].each do |target|
  target.add_dependency(app)
  group = project.main_group.new_group(target.name, target.name)
  Dir.glob(File.join(root, target.name, '*.swift')).sort.each { |path| target.source_build_phase.add_file_reference(group.new_file(File.basename(path))) }
  target.build_configurations.each do |config|
    config.build_settings.merge!({ 'PRODUCT_BUNDLE_IDENTIFIER' => "com.buildflo.#{target.name}", 'SWIFT_VERSION' => '5.0', 'GENERATE_INFOPLIST_FILE' => 'YES', 'TARGETED_DEVICE_FAMILY' => '1,2', 'CODE_SIGN_STYLE' => 'Automatic' })
    if target == unit
      config.build_settings['TEST_HOST'] = '$(BUILT_PRODUCTS_DIR)/BuildFlo.app/BuildFlo'
      config.build_settings['BUNDLE_LOADER'] = '$(TEST_HOST)'
    else
      config.build_settings['TEST_TARGET_NAME'] = 'BuildFlo'
    end
  end
end
project.save
scheme = Xcodeproj::XCScheme.new
scheme.add_build_target(app)
scheme.set_launch_target(app)
scheme.add_test_target(unit)
scheme.add_test_target(ui)
scheme.test_action.environment_variables = Xcodeproj::XCScheme::EnvironmentVariables.new([{key: 'BUILDFLO_LIVE_API', value: '$(BUILDFLO_LIVE_API)', enabled: true}])
scheme.test_action.xml_element.attributes['shouldUseLaunchSchemeArgsEnv'] = 'NO'
scheme.save_as(File.join(root, 'BuildFlo.xcodeproj'), 'BuildFlo', true)
