#!/usr/bin/env bash
# Build a release HAP with the official CLI tools. This script never selects a signing configuration.
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ -f PREVIEW_ONLY ]]; then
  echo "Preview-only copy. Build the unmodified source project instead." >&2
  exit 2
fi
if [[ -n "${HARMONY_TOOLS:-}" ]]; then
  export DEVECO_SDK_HOME="$HARMONY_TOOLS/sdk" DEVECO_NODE_HOME="$HARMONY_TOOLS/tool/node"
  export PATH="$DEVECO_NODE_HOME/bin:$HARMONY_TOOLS/bin:$PATH"
fi
if [[ -z "${JAVA_HOME:-}" ]] && command -v java >/dev/null; then
  export JAVA_HOME="$(dirname "$(dirname "$(readlink -f "$(command -v java)")")")"
fi
command -v hvigorw >/dev/null || { echo "Set HARMONY_TOOLS to the command-line-tools directory." >&2; exit 2; }
hvigorw --mode module -p module=entry@default -p product=default -p buildMode=release assembleHap --no-daemon
result='entry/build/default/outputs/default/entry-default-unsigned.hap'
test -s "$result"
printf 'Unsigned HAP   %s/%s\n' "$PWD" "$result"
