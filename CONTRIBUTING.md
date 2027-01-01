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
`SharedSqliteBridge.swift`, their `HttpSyncBridge` counterparts, or the
example's `NativeDemo` classes, run `tool/generate_bindings.sh` (macOS with Xcode and the Android SDK) to update the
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

## Branches

- `main` is what is on pub.dev. It only changes through a release.
- `develop` is the next version. Start `feat/...` and `fix/...` branches from it
  and open pull requests against it.

CI runs on pull requests into `main`, and `main` only accepts changes that
passed it. To test another branch, start CI by hand on the **Actions** page.

The macOS jobs are slow on GitHub. The repository owner can run them on a Mac
with a connected, unlocked iPhone instead, and CI then skips them:

```sh
tool/check_local.sh <iPhone UDID>   # the UDID is only needed once
git push
tool/check_local.sh                 # marks the pushed commit on GitHub
```

Every new commit needs its own run. Do this before opening the pull request.
For everyone else's commits, CI runs all jobs.

For an urgent fix, branch from `main` and open a pull request against it. After
the release, merge `main` back into `develop`.

## Versions

All packages share one version and are released together, following
[semantic versioning](https://semver.org/). Before 1.0, a breaking change raises
the middle number (0.1.0 to 0.2.0) and anything else the last one.

## Releasing

1. On `develop`, set the version and describe the changes in each
   `CHANGELOG.md`:

   ```sh
   puro dart tool/release.dart set 0.1.0
   puro dart tool/release.dart check
   ```

2. Open a pull request from `develop` into `main` and merge it once CI has
   passed. Then bring `develop` up to date with
   `git fetch && git push origin origin/main:develop`.
3. Tag that commit. The tag starts the
   [publish workflow](.github/workflows/publish.yml), which publishes every
   package in the right order:

   ```sh
   git switch main && git pull
   git tag v0.1.0 && git push origin v0.1.0
   ```

4. Approve the run on the repository's **Actions** page. Nothing is published
   before that.

If the workflow stops halfway, run it again; it skips what is already published.
A published version can't be changed or deleted, only retracted.

The first version of a new package can't be published this way, see below.

### First release

pub.dev accepts a package's first version only from a person. From a clean
`main`, run `puro flutter pub publish` in each folder listed by
`puro dart tool/release.dart packages`, in that order.

Then open **Admin → Automated publishing** for each package on pub.dev, enable
publishing from GitHub Actions, and enter the repository `dev-nesmin/shared_sqlite`
and the tag pattern `v{{version}}`. Also turn on **Require GitHub Actions
environment** and enter `pub.dev`; without it, the approval can be bypassed.
