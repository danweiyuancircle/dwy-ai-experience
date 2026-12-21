#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
flutter pub get --enforce-lockfile "$@"
if grep -E '^  (cupertino_ui|material_ui|cached_network_image):' pubspec.lock; then
  echo "发现旧 UI 依赖，运行 flutter pub deps 检查引入链。" >&2
  exit 1
fi
dart format --output=none --set-exit-if-changed packages/{edesign,eimage}/{lib,test} examples/component_gallery/{lib,test}
flutter analyze --no-pub
for member in packages/* examples/component_gallery; do
  case "$member" in
    packages/edatabase|packages/elog|packages/enetwork)
      (cd "$member" && dart test -r expanded) ;;
    *)
      (cd "$member" && flutter test --no-pub -r expanded) ;;
  esac
done
