#
# To learn more about a Podspec see http://guides.cocoapods.org/syntax/podspec.html.
# Run `pod lib lint native_perf_monitor.podspec` to validate before publishing.
#
Pod::Spec.new do |s|
  s.name             = 'native_perf_monitor'
  s.version          = '1.0.0'
  s.summary          = 'A Flutter plugin for monitoring native UI performance on Android and iOS,
                          reporting main-thread jank events through method and event channels.'
  s.description      = <<-DESC
A Flutter plugin for monitoring native UI performance on Android and iOS,
                          reporting main-thread jank events through method and event channels.
                       DESC
  s.homepage         = 'https://github.com/jimin5329060/native_perf_monitor'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'Jimin' => '15899650970@163.com' }
  s.source           = { :path => '.' }
  s.source_files = 'native_perf_monitor/Sources/native_perf_monitor/**/*.swift'
  s.dependency 'Flutter'
  s.platform = :ios, '15.0'

  # Flutter.framework does not contain a i386 slice.
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version = '5.0'

  # If your plugin requires a privacy manifest, for example if it uses any
  # required reason APIs, update the PrivacyInfo.xcprivacy file to describe your
  # plugin's privacy impact, and then uncomment this line. For more information,
  # see https://developer.apple.com/documentation/bundleresources/privacy_manifest_files
  s.resource_bundles = {'native_perf_monitor_privacy' => ['native_perf_monitor/Sources/native_perf_monitor/PrivacyInfo.xcprivacy']}
end
