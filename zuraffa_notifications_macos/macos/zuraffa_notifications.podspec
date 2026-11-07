#
# ZuraffaNotifications macOS podspec — the macOS native plugin.
#
Pod::Spec.new do |s|
  s.name             = 'zuraffa_notifications_macos'
  s.version          = '0.1.0'
  s.summary          = 'The macOS implementation of zuraffa_notifications.'
  s.description      = 'Real local notifications via UNUserNotificationCenter.'
  s.homepage         = 'https://zuraffa.com'
  s.license          = { :type => 'Apache-2.0', :file => '../LICENSE' }
  s.author           = { 'Zuraffa' => 'https://github.com/arrrrny' }
  s.source           = { :path => '.' }
  s.source_files     = 'zuraffa_notifications_macos/Sources/zuraffa_notifications_macos/**/*'
  s.dependency 'FlutterMacOS'
  s.platform         = :osx, '10.15'
  s.swift_version    = '5.9'
end
