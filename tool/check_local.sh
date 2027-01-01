#!/usr/bin/env bash
# Runs the macOS jobs of CI on this Mac and a connected iPhone, and marks the
# commit as checked on GitHub, so that CI skips them.
#
#   tool/check_local.sh [iPhone UDID]
#
# The UDID is remembered in this clone's Git settings. The phone must be
# connected by cable and unlocked; no other device is ever used. Only accounts
# with write access can mark a commit, and CI only accepts the repository
# owner's mark. Run it again after `git push` if the commit wasn't on GitHub.

set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
context=local-mac-checks
bundle_id=com.example.sharedSqliteExample
commit="$(git rev-parse HEAD)"
passed_file="$(git rev-parse --git-common-dir)/$context"

mark() {
  if ! gh api "repos/{owner}/{repo}/commits/$commit" --silent 2>/dev/null; then
    echo "All checks passed. Push the commit, then run this again to mark it."
    return
  fi
  gh api "repos/{owner}/{repo}/statuses/$commit" --silent \
    -f state=success -f "context=$context" \
    -f description="Mac and iPhone checks passed locally"
  echo "Marked ${commit:0:7} on GitHub. CI will skip the macOS jobs."
}

if [[ "$(uname -s)" != Darwin ]]; then
  echo "These checks need a Mac. CI runs them for you." >&2
  exit 1
fi
if [[ -n "$(git status --porcelain)" ]]; then
  echo "Commit or stash your changes first; only commits can be checked." >&2
  exit 1
fi
if grep -qsx "$commit" "$passed_file"; then
  mark
  exit
fi

device="${1:-$(git config sharedsqlite.iphone || true)}"
if [[ -z "$device" ]]; then
  echo "Usage: tool/check_local.sh <iPhone UDID>" >&2
  exit 64
fi

require_unlocked() {
  local state
  state="$(xcrun devicectl device info lockState --timeout 20 --device "$device" 2>&1 || true)"
  if [[ "$state" != *'passcodeRequired: false'* ]]; then
    echo "$state" >&2
    echo "Connect the iPhone by cable and unlock it." >&2
    return 1
  fi
}
require_unlocked
git config sharedsqlite.iphone "$device"

work="$(mktemp -d)"
cleanup() {
  kill $(jobs -p) 2>/dev/null || true
  git worktree remove --force "$work/generated" 2>/dev/null || true
  git worktree remove --force "$work/ios" 2>/dev/null || true
}
trap cleanup EXIT
git worktree add --quiet --detach "$work/generated" "$commit"
git worktree add --quiet --detach "$work/ios" "$commit"

# The jobs generated-code and bindings-up-to-date.
check_generated() {
  cd "$work/generated"
  SHARED_SQLITE_CHECK_GENERATED_DIFF=1 ./tool/test_generated_code.sh
  bash tool/generate_bindings.sh
  git diff --exit-code -- shared_sqlite example
}

# The jobs ios and ios-integration, with the iPhone instead of a simulator.
check_ios() {
  cd "$work/ios"
  flutter() { bash "$work/ios/tool/sdk.sh" flutter "$@"; }
  flutter pub get
  cd example
  flutter build ios --simulator --debug --no-codesign
  (cd ios && xcodebuild -quiet -workspace Runner.xcworkspace -scheme Runner \
    -sdk iphonesimulator -configuration Debug build-for-testing CODE_SIGNING_ALLOWED=NO)
  flutter build ios --profile -t integration_test/database_test.dart
  run_on_iphone
  FLUTTER_SWIFT_PACKAGE_MANAGER=true flutter build ios --simulator --debug --no-codesign
}

run_on_iphone() {
  local log="$work/iphone.log" launcher result=
  require_unlocked
  xcrun devicectl device install app --timeout 120 --device "$device" \
    build/ios/Profile-iphoneos/Runner.app
  xcrun devicectl device process launch --console --terminate-existing \
    --environment-variables '{"OS_ACTIVITY_DT_MODE":"YES"}' \
    --device "$device" "$bundle_id" >"$log" 2>&1 &
  launcher=$!
  for _ in $(seq 1 240); do
    # Printed by the tests themselves, after the last one.
    result="$(grep -oE 'All tests passed!|Some tests failed\.' "$log" | head -1 || true)"
    if [[ -n "$result" ]] || ! kill -0 "$launcher" 2>/dev/null; then break; fi
    sleep 1
  done
  kill "$launcher" 2>/dev/null || true
  xcrun devicectl device uninstall app --timeout 60 --device "$device" "$bundle_id" || true
  cat "$log"
  [[ "$result" == 'All tests passed!' ]]
}

# `set -e` is off inside functions that are part of a condition, so each check
# runs in a process of its own.
(check_generated) >"$work/generated.log" 2>&1 &
generated=$!
(check_ios) >"$work/ios.log" 2>&1 &
ios=$!
echo "Checking ${commit:0:7}. Logs: $work"

failed=0
report() {
  if wait "$2"; then
    echo "$1: passed"
  else
    echo "$1: FAILED, see $work/$1.log"
    tail -30 "$work/$1.log"
    failed=1
  fi
}
report ios "$ios"
report generated "$generated"
if [[ "$failed" != 0 ]]; then exit 1; fi

echo "$commit" >>"$passed_file"
mark
