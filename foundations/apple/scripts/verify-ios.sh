#!/bin/bash
# 在本机按 SwiftPM 清单编译 iOS 公开库，排除仅供 Mac 使用的产品和展示程序。
set -euo pipefail
cd "$(dirname "$0")/../../.."
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
xcodebuild -version
python3 -B -m unittest discover -s foundations/apple/Tests -p 'test_lucide_icons.py'
targets="$(xcrun swift package dump-package | python3 -c '
import json, sys
for product in json.load(sys.stdin)["products"]:
    if "library" in product["type"] and not product["name"].startswith("EMac"):
        print(*product["targets"], sep="\n")
')"
test -n "$targets"
for sdk in iphonesimulator iphoneos; do
    triple=arm64-apple-ios26.0
    if [[ "$sdk" == iphonesimulator ]]; then triple+=-simulator; fi
    sdk_path="$(xcrun --sdk "$sdk" --show-sdk-path)"
    while read -r target; do
        echo "Building $target ($triple)"
        xcrun swift build --disable-automatic-resolution --target "$target" \
            --triple "$triple" --sdk "$sdk_path" --scratch-path .build-ios
    done <<< "$targets"
done
