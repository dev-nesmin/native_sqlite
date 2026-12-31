#!/usr/bin/env bash
# Publishes every package to pub.dev in dependency order. Run by
# .github/workflows/publish.yml, which pub.dev trusts for version tags.
#
# Versions that are already on pub.dev are skipped, so a run that stopped
# halfway can be started again.

set -euo pipefail

version="$1"
dart tool/release.dart check "$version"

# GitHub's identity token expires after a few minutes, so each package gets a
# new one. It is only ever sent to pub.dev.
request_token() {
  PUB_TOKEN="$(curl -sSf -H "Authorization: Bearer $ACTIONS_ID_TOKEN_REQUEST_TOKEN" \
    "$ACTIONS_ID_TOKEN_REQUEST_URL&audience=https://pub.dev" | jq -er .value)"
  echo "::add-mask::$PUB_TOKEN"
  export PUB_TOKEN
}

request_token
dart pub token add https://pub.dev --env-var PUB_TOKEN

packages="$(dart tool/release.dart packages)"
for package in $packages; do
  name="${package##*/}"
  status="$(curl -sS -o /dev/null -w '%{http_code}' \
    "https://pub.dev/api/packages/$name/versions/$version")"
  case "$status" in
    200)
      echo "$name $version is already on pub.dev."
      continue
      ;;
    404) ;;
    *)
      echo "pub.dev answered $status for $name." >&2
      exit 1
      ;;
  esac
  echo "Publishing $name $version"
  request_token
  (cd "$package" && flutter pub publish --force)
done
