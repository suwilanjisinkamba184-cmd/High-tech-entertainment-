#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"
MODULE_DIR="$ROOT_DIR/hte-universe-flutter-module"
SOURCE_DIR="$ROOT_DIR/hte-universe-flutter"

rm -rf "$MODULE_DIR"
flutter create --template module --project-name hte_universe_flutter_module "$MODULE_DIR"
cp "$ROOT_DIR/.github/templates/hte-flutter-module-pubspec.yaml" "$MODULE_DIR/pubspec.yaml"
rm -rf "$MODULE_DIR/lib" "$MODULE_DIR/assets"
cp -R "$SOURCE_DIR/lib" "$MODULE_DIR/lib"
cp -R "$SOURCE_DIR/assets" "$MODULE_DIR/assets"

# The generated Flutter Gradle build also resolves Kotlin DSL plugin artifacts.
# Ensure plugin marker and transitive dependencies can be fetched from the
# canonical Google and Maven Central repositories, not only the Plugin Portal.
GRADLE_USER_HOME_DIR="${GRADLE_USER_HOME:-$HOME/.gradle}"
INIT_DIR="$GRADLE_USER_HOME_DIR/init.d"
mkdir -p "$INIT_DIR"
INIT_FILE="$(mktemp --suffix=.gradle "$INIT_DIR/hte-universe-maven-repos.XXXXXX")"
cat > "$INIT_FILE" <<'GRADLE'
gradle.beforeSettings { settings ->
    settings.pluginManagement.repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}
GRADLE
cleanup() {
  rm -f "$INIT_FILE"
}
trap cleanup EXIT

(
  cd "$MODULE_DIR"
  flutter pub get
  flutter build aar
)

REPO_DIR="$MODULE_DIR/build/host/outputs/repo/com/hightechentertainment/hte_universe_flutter"
test -f "$REPO_DIR/flutter_debug/1.0/flutter_debug-1.0.pom"
test -f "$REPO_DIR/flutter_release/1.0/flutter_release-1.0.pom"
test -f "$REPO_DIR/flutter_debug/1.0/flutter_debug-1.0.aar"
test -f "$REPO_DIR/flutter_release/1.0/flutter_release-1.0.aar"
