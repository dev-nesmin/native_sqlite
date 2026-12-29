#!/usr/bin/env bash

set -euo pipefail

if [[ $# -lt 1 ]]; then
  echo "Usage: sdk.sh flutter|dart [arguments...]" >&2
  exit 64
fi

sdk_tool="$1"
shift
case "$sdk_tool" in
  flutter|dart) ;;
  *)
    echo "Unsupported SDK tool: $sdk_tool" >&2
    exit 64
    ;;
esac

if command -v puro >/dev/null 2>&1; then
  exec puro "$sdk_tool" "$@"
fi
exec "$sdk_tool" "$@"
