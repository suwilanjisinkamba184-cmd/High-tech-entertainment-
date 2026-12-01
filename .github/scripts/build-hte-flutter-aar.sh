#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"
MODULE_DIR="$ROOT_DIR/hte-universe-flutter-module"
SOURCE_DIR="$ROOT_DIR/hte-universe-flutter"

rm -rf "$MODULE_DIR"
flutter create --template module --project-name hte_universe_flutter_module --platforms=android "$MODULE_DIR"
cp "$ROOT_DIR/.github/templates/hte-flutter-module-pubspec.yaml" "$MODULE_DIR/pubspec.yaml"
rm -rf "$MODULE_DIR/lib" "$MODULE_DIR/assets"
cp -R "$SOURCE_DIR/lib" "$MODULE_DIR/lib"
cp -R "$SOURCE_DIR/assets" "$MODULE_DIR/assets"

(
  cd "$MODULE_DIR"
  flutter pub get
  flutter build aar
)

test -d "$MODULE_DIR/build/host/outputs/repo"
