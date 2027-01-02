Pod::Spec.new do |s|
  s.name             = 'shared_sqlite_http_sync'
  s.version          = '0.4.0'
  s.summary          = 'Syncs shared_sqlite tables with a REST API'
  s.description      = <<-DESC
  Keeps shared_sqlite tables in sync with a REST API, in both directions.
                       DESC
  s.homepage         = 'https://nesmin.dev'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'Nesmin' => 'nesrullah@nesmin.dev' }
  s.source           = { :path => '.' }
  s.source_files     = 'shared_sqlite_http_sync/Sources/shared_sqlite_http_sync/**/*.swift'
  s.dependency 'Flutter'
  s.dependency 'shared_sqlite_ios'
  s.platform = :ios, '13.0'
  s.library = 'sqlite3'

  # Flutter.framework does not contain a i386 slice.
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version = '5.0'
end
