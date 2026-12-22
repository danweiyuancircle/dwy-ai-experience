#!/bin/bash
# 在 Apple Silicon 本机验证发布源码，复用仓库根 SwiftPM 构建目录。
set -euo pipefail
cd "$(dirname "$0")/../../.."
if [[ "$(uname -s)" != Darwin || "$(uname -m)" != arm64 ]]; then
    echo "需要原生 Apple Silicon macOS 环境。" >&2
    exit 1
fi
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
sw_vers
xcodebuild -version
xcodegen --version
xcrun swift --version
xcrun swift package dump-package >/dev/null
APPLE_TEMPLATE_TOOL_TESTS=1 python3 -B -m unittest discover -s foundations/apple/Tests -p 'test_*.py'
xcrun swift test --disable-automatic-resolution
xcrun swift build --disable-automatic-resolution --triple arm64-apple-macosx26.0
