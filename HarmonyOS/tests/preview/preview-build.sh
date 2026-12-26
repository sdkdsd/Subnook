#!/usr/bin/env bash
set -euo pipefail
cd preview-build
test -f PREVIEW_ONLY
export DEVECO_SDK_HOME="$HARMONY_TOOLS/sdk" DEVECO_NODE_HOME="$HARMONY_TOOLS/tool/node"
export PATH="$DEVECO_NODE_HOME/bin:$HARMONY_TOOLS/bin:$PATH"
hvigorw --mode module -p module=entry@default -p product=default -p buildRoot=.preview -p buildMode=debug -p pageType=page -p previewMode=true -p previewResource=true -p isPreview=true -p requiredDeviceType=phone -p previewerPage=pages/Index -p previewerHost=127.0.0.1 -p previewerPort=9345 -p previewerPageType=page PreviewBuild --stacktrace --no-daemon
