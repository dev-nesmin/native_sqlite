import 'package:code_assets/code_assets.dart';
import 'package:hooks/hooks.dart';
import 'package:native_toolchain_c/native_toolchain_c.dart';

/// Compiles the block trampolines that FFIgen generates for the bindings.
///
/// They are looked up by symbol name at runtime. Shipping them as a code asset
/// keeps those symbols when Xcode strips a release app that links the plugin
/// statically.
Future<void> main(List<String> args) => build(args, (input, output) async {
  if (!input.config.buildCodeAssets || input.config.code.targetOS != OS.iOS) {
    return;
  }
  await CBuilder.library(
    name: 'shared_sqlite_bridge',
    assetName: 'src/shared_sqlite_bridge.g.dart',
    sources: ['src/shared_sqlite_bridge.g.m'],
    language: Language.objectiveC,
    frameworks: ['Foundation'],
    // Dart resolves objc_retainBlock from the already loaded runtime.
    flags: ['-fobjc-arc', '-Wl,-undefined,dynamic_lookup'],
  ).run(input: input, output: output);
});
