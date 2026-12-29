# Contributing to shared_sqlite

Thank you for helping improve shared_sqlite. Changes should keep the Dart API,
Android, iOS, web, generated code, and documentation consistent.

## Setup

The repository pins Flutter with [Puro](https://puro.dev/). Install Puro, then
run from the repository root:

```sh
puro flutter pub get
puro dart run melos run analyze
puro dart run melos run analyze:dart
puro dart run melos run test:all
```

Android builds require Java 17 or newer. Building the iOS example requires
Xcode and CocoaPods.

## Making changes

- Open an issue for substantial API, migration, or generator design changes.
- Use conventional commit or PR-title prefixes such as `feat:`, `fix:`,
  `docs:`, `test:`, or `chore:`.
- Add focused tests for behavior changes and keep platform behavior aligned.
- Update documentation and examples when public behavior changes.
- Do not include credentials, VM-service URIs, database contents, signing
  identities, or machine-specific paths.

Generated Dart, Kotlin, Swift, and schema files must be regenerated rather
than edited by hand. After changing `SharedSqliteBridge.kt`,
`SharedSqliteBridge.swift`, or the example's `NativeDemo` classes, run
`tool/generate_bindings.sh` (macOS with Xcode and the Android SDK) to update the
JNIgen and FFIgen bindings. After changing models or the generator, run:

```sh
cd example
puro flutter pub run build_runner build
cd ..
./tool/test_generated_code.sh
```

Review generated diffs carefully. Never rewrite or delete committed migration
snapshots unless the migration design explicitly requires it.

## Before opening a pull request

Run the aggregate tests and the builds relevant to your change. At minimum:

```sh
puro dart run melos run test:all
./tool/test_generated_code.sh
git diff --check
```

Use the pull-request checklist and explain any platform or integration test
that could not be run. Report security issues privately as described in
[SECURITY.md](SECURITY.md).

## Publishing

Publish from a clean `main` whose CI run is green. Each package must be on
pub.dev before the packages that depend on it, so keep this order:

1. `shared_sqlite_annotations` and `shared_sqlite/shared_sqlite_platform_interface`
2. `shared_sqlite/shared_sqlite_android`, `shared_sqlite/shared_sqlite_ios` and
   `shared_sqlite/shared_sqlite_web`
3. `shared_sqlite/shared_sqlite`
4. `shared_sqlite_generator`

In each package, check the file list first and then publish:

```sh
puro flutter pub publish --dry-run
puro flutter pub publish
```

A published version can't be changed or deleted, only retracted. For a later
release, update the versions and changelogs, then run
`puro dart tool/check_package_versions.dart`.
