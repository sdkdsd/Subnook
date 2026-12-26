#!/usr/bin/env bash
# Start a private SDK preview with read-only app resources and an empty /tmp.
set -euo pipefail
tag=$1
height=$2
[[ "$tag" =~ ^subnook_[0-9]+$ && "$height" =~ ^(320|670|1560)$ ]]
test -f preview-build/PREVIEW_ONLY
SDK="$HARMONY_TOOLS/sdk/default"
P="$SDK/openharmony/previewer/common/bin"
INTER="$PWD/preview-build/entry/.preview/default/intermediates"
LIB="$PWD/runtime-libs"
ulimit -c 0
export LD_LIBRARY_PATH="$LIB:$P:$P/module:$SDK/hms/previewer/module"
export LIBGL_ALWAYS_SOFTWARE=1
exec bwrap --die-with-parent --ro-bind /usr /usr --symlink usr/lib /lib --symlink usr/lib64 /lib64 --symlink usr/bin /bin \
  --ro-bind /etc/ld.so.cache /etc/ld.so.cache --ro-bind /etc/fonts /etc/fonts --ro-bind /etc/localtime /etc/localtime \
  --dev /dev --proc /proc --tmpfs /tmp --ro-bind /tmp/.X11-unix/X77 /tmp/.X11-unix/X77 \
  --ro-bind "/tmp/${tag}_commandPipe" "/tmp/${tag}_commandPipe" \
  --ro-bind "$SDK" "$SDK" --ro-bind "$INTER" "$INTER" --ro-bind "$XAUTHORITY" "$XAUTHORITY" \
  --ro-bind "$LIB" "$LIB" --ro-bind "$INTER"/loader_out/default/ets /data/storage/el1/bundle/entry/ets/modules.abc \
  --chdir "$P" -- "$P"/Previewer -j /data/storage/el1/bundle/entry/ets/modules.abc \
  -ljPath "$INTER"/loader/default/loader.json -url entry/ets/pages/Index -arp "$INTER"/res/default \
  -hsp "$SDK"/hms/previewer -pm Stage -cm light -av ACE_2_0 -shape rect -device phone -lws 22983 \
  -s "$tag" -n Subnook -l zh_CN -or 720 "$height" -cr 720 "$height" -sd 320 -o portrait
