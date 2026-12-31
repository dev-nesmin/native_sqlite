#!/usr/bin/env bash
# Regenerates the JNIgen (Kotlin) and FFIgen (Swift) bindings of the Android
# and iOS packages and of the example app. Requires macOS with Xcode, the
# Android SDK, and `flutter pub get`.

set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
android_package="$repo_root/shared_sqlite/shared_sqlite_android"
sync_package="$repo_root/shared_sqlite/shared_sqlite_http_sync"
ios_package="$repo_root/shared_sqlite/shared_sqlite_ios"
example="$repo_root/example"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

run_dart() {
  local package="$1"
  shift
  (cd "$package" && bash "$repo_root/tool/sdk.sh" dart "$@")
}

kotlin_bindings() {
  # JNIgen reads compiled classes, so both modules are built first.
  (cd "$example" && bash "$repo_root/tool/sdk.sh" flutter build apk --config-only)
  (cd "$example/android" && ./gradlew --quiet \
    :shared_sqlite_android:bundleLibRuntimeToJarDebug \
    :shared_sqlite_http_sync:bundleLibRuntimeToJarDebug \
    :app:bundleDebugClassesToCompileJar)
  local plugin_jar sync_jar app_jar
  plugin_jar="$(find "$example/build/shared_sqlite_android/intermediates/runtime_library_classes_jar/debug" -name classes.jar)"
  sync_jar="$(find "$example/build/shared_sqlite_http_sync/intermediates/runtime_library_classes_jar/debug" -name classes.jar)"
  app_jar="$(find "$example/build/app/intermediates/compile_app_classes_jar/debug" -name classes.jar)"
  run_dart "$android_package" tool/jnigen.dart "$plugin_jar"
  run_dart "$sync_package" tool/jnigen.dart "$sync_jar"
  run_dart "$example" tool/jnigen.dart "$app_jar"
}

swift_bindings() {
  local flutter_bin frameworks swift
  flutter_bin="$(cd "$example" && bash "$repo_root/tool/sdk.sh" flutter --version --machine |
    sed -n 's/.*"flutterRoot": "\(.*\)".*/\1/p')"
  frameworks="$flutter_bin/bin/cache/artifacts/engine/ios/Flutter.xcframework/ios-arm64_x86_64-simulator"
  if [[ ! -d "$frameworks" ]]; then
    (cd "$example" && bash "$repo_root/tool/sdk.sh" flutter precache --ios)
  fi
  swift=(xcrun --sdk iphonesimulator swiftc -target arm64-apple-ios13.0-simulator
    -F "$frameworks" -I "$work" -suppress-warnings)

  "${swift[@]}" -emit-module -emit-module-path "$work/shared_sqlite_ios.swiftmodule" \
    -module-name shared_sqlite_ios -parse-as-library \
    -emit-objc-header-path "$work/bridge.h" \
    "$ios_package"/ios/shared_sqlite_ios/Sources/shared_sqlite_ios/*.swift
  "${swift[@]}" -typecheck -module-name shared_sqlite_http_sync -parse-as-library \
    -emit-objc-header-path "$work/sync.h" \
    "$sync_package"/ios/shared_sqlite_http_sync/Sources/shared_sqlite_http_sync/*.swift
  "${swift[@]}" -typecheck -module-name Runner -parse-as-library \
    -import-objc-header "$example/ios/Runner/Runner-Bridging-Header.h" \
    -emit-objc-header-path "$work/demo.h" \
    "$example"/ios/Runner/*.swift "$example"/ios/Runner/Generated/*.swift

  run_dart "$ios_package" tool/ffigen.dart "$work/bridge.h"
  run_dart "$sync_package" tool/ffigen.dart "$work/sync.h"
  run_dart "$example" tool/ffigen.dart "$work/demo.h"
}

kotlin_bindings
swift_bindings
