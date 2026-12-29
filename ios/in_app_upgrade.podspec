Pod::Spec.new do |s|
  s.name             = 'in_app_upgrade'
  s.version          = '0.1.0'
  s.summary          = 'Checks the app store for a newer version and opens the store page.'
  s.homepage         = 'https://github.com/flutter-plugin/in_app_upgrade'
  s.license          = { :type => 'MIT', :file => '../LICENSE' }
  s.author           = 'in_app_upgrade'
  s.source           = { :path => '.' }
  s.source_files     = 'in_app_upgrade/Sources/in_app_upgrade/**/*.swift'
  s.dependency 'Flutter'
  s.platform         = :ios, '13.0'
  s.swift_version    = '5.0'
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES' }
end
