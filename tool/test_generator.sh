#!/usr/bin/env bash
# Tests the generator. `dart test` also provides the SQLite library that some
# of the tests need.

set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$repo_root/shared_sqlite_generator"
exec bash "$repo_root/tool/sdk.sh" dart test "$@"
