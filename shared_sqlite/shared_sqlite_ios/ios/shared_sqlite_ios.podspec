Pod::Spec.new do |s|
  s.name             = 'shared_sqlite_ios'
  s.version          = '0.4.0'
  s.summary          = 'iOS implementation of shared_sqlite'
  s.description      = <<-DESC
  iOS implementation of shared_sqlite - A SQLite plugin accessible from both native and Flutter code.
                       DESC
  s.homepage         = 'https://nesmin.dev'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'Nesmin' => 'nesrullah@nesmin.dev' }
  s.source           = { :path => '.' }
  s.source_files     = 'shared_sqlite_ios/Sources/shared_sqlite_ios/**/*.swift'
  s.dependency 'Flutter'
  s.platform = :ios, '13.0'
  s.library = 'sqlite3'

  # Flutter.framework does not contain a i386 slice.
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version = '5.0'
end
