#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .tests
for source in entry/src/main/ets/model/*.ets; do
  cp "$source" ".tests/$(basename "$source" .ets).ts"
done
if [[ -n "${HARMONY_TOOLS:-}" ]]; then
  export PATH="$HARMONY_TOOLS/tool/node/bin:$PATH"
  export SUBNOOK_TYPESCRIPT="$HARMONY_TOOLS/hvigor/hvigor/node_modules/typescript"
  TSC=(node "$HARMONY_TOOLS/hvigor/hvigor/node_modules/typescript/bin/tsc")
else
  export SUBNOOK_TYPESCRIPT="${SUBNOOK_TYPESCRIPT:-$(npm root -g)/typescript}"
  TSC=(tsc)
fi
"${TSC[@]}" --strict --module commonjs --target es2020 --outDir .tests/js .tests/*.ts
node --test tests/*.test.cjs
