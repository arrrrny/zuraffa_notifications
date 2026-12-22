#
# ZuraffaPermissions iOS/macOS podspec — the shared native plugin.
#
Pod::Spec.new do |s|
  s.name             = 'zuraffa_notifications_ios'
  s.version          = '0.1.0'
  s.summary          = 'The iOS implementation of zuraffa_notifications.'
  s.description      = 'Real local notifications via UNUserNotificationCenter.'
  s.homepage         = 'https://zuraffa.com'
  s.license          = { :type => 'Apache-2.0', :file => '../LICENSE' }
  s.author           = { 'Zuraffa' => 'https://github.com/arrrrny' }
  s.source           = { :path => '.' }
  s.source_files     = 'zuraffa_notifications_ios/Sources/zuraffa_notifications_ios/**/*'
  s.dependency 'Flutter'
  s.platform         = :ios, '13.0'
  s.swift_version    = '5.9'
end
