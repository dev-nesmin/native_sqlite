import 'package:code_assets/code_assets.dart';
import 'package:hooks/hooks.dart';
import 'package:native_toolchain_c/native_toolchain_c.dart';

/// Compiles the block trampolines that FFIgen generates for the Swift demo.
Future<void> main(List<String> args) => build(args, (input, output) async {
  if (!input.config.buildCodeAssets || input.config.code.targetOS != OS.iOS) {
    return;
  }
  await CBuilder.library(
    name: 'native_demo',
    assetName: 'services/native_demo/native_demo_ios.g.dart',
    sources: ['src/native_demo_ios.g.m'],
    language: Language.objectiveC,
    frameworks: ['Foundation'],
    flags: ['-fobjc-arc', '-Wl,-undefined,dynamic_lookup'],
  ).run(input: input, output: output);
});
