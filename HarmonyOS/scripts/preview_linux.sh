#!/usr/bin/env bash
# Optional Linux-only replay with the 5.1.0 SDK Previewer. See docs/BUILD.md.
set -euo pipefail
umask 077
source_dir=$(cd "$(dirname "$0")/.." && pwd -P)
cases="$source_dir/tests/preview"
dest=${1:?Usage: bash scripts/preview_linux.sh NEW_FOLDER empty|demo|import|small|large}
mode=${2:?Select empty, demo, import, small or large.}
: "${HARMONY_TOOLS:?Set an absolute SDK 5.1 CLI path}"
: "${SUBNOOK_ZLIB_SOURCE:?Set an absolute path to the unmodified OpenHarmony third_party_zlib checkout}"
[[ "$HARMONY_TOOLS" == /* && "$SUBNOOK_ZLIB_SOURCE" == /* ]]
for cmd in Xvfb xdpyinfo mcookie xauth gcc python3 bwrap; do command -v "$cmd" >/dev/null; done
python3 -c 'from websockets.sync.client import connect'
if [[ -e /tmp/.X11-unix/X77 || -e /tmp/.X77-lock ]]; then
  echo 'Display :77 is already in use. Run after the other synthetic preview has finished.' >&2
  exit 1
fi
flags=(--linux-alias)
case "$mode" in
  empty) names=(03-create 06-icons 07-currency 08-pause) ;;
  demo) flags+=(--demo); names=(01-stats 02-calendar 04-edit-delete 05-settle 09-cards 10-editor-pay) ;;
  import) flags+=(--fixture); names=(11-import) ;;
  small) flags+=(--demo --card small); names=(12-small) ;;
  large) flags+=(--demo --card large); names=(13-large) ;;
  *) echo 'Use empty, demo, import, small or large.' >&2; exit 2 ;;
esac
if [[ "$(realpath -m "$dest")/" == "$source_dir/"* ]]; then
  echo 'Output must be outside the source folder.' >&2
  exit 2
fi
mkdir -- "$dest"
cd "$dest"
out=$PWD
mkdir logs runtime-libs
export XAUTHORITY="$out/preview.Xauthority" DISPLAY=:77
if [[ -z "${JAVA_HOME:-}" ]]; then
  JAVA_HOME=$(dirname "$(dirname "$(readlink -f "$(command -v java)")")")
  export JAVA_HOME
fi
python3 "$source_dir/scripts/preview_copy.py" "$out/preview-build" "${flags[@]}"
python3 "$cases/compile.py"
(
  cd "$SUBNOOK_ZLIB_SOURCE"
  gcc -fPIC -O2 -shared -DHAVE_UNISTD_H -I. ./*.c contrib/minizip/{ioapi,unzip,zip}.c -o "$out/runtime-libs/libshared_libz.so"
)
ln -s "$HARMONY_TOOLS/sdk/default/openharmony/previewer/common/bin/libhilog_linux.so" runtime-libs/libhilog.so
touch "$XAUTHORITY"
xauth -f "$XAUTHORITY" add "$DISPLAY" . "$(mcookie)"
Xvfb "$DISPLAY" -screen 0 1280x2560x24 -nolisten tcp -auth "$XAUTHORITY" >logs/xvfb.log 2>&1 &
pid=$!
trap 'kill "$pid" 2>/dev/null || true' EXIT
for i in {1..100}; do
  if xdpyinfo -display "$DISPLAY" >/dev/null 2>&1; then break; fi
  sleep .04
done
xdpyinfo -display "$DISPLAY" >/dev/null
for name in "${names[@]}"; do
  printf 'Previewing %s\n' "$name"
  python3 "$cases/driver.py" "$cases/$name.json" | tee "logs/scenario-$name.log"
done
