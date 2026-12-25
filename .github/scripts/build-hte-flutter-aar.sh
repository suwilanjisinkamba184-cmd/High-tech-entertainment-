#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"
MODULE_DIR="$ROOT_DIR/hte-universe-flutter-module"
SOURCE_DIR="$ROOT_DIR/hte-universe-flutter"

# Keep Flutter's public Supabase client configuration identical to the values
# supplied to the native Gradle build. These are public client values only;
# never pass a service-role key or other privileged credential here.
SUPABASE_URL_VALUE="${SUPABASE_URL:-https://wqrxacjbsldbnoekbkbf.supabase.co}"
SUPABASE_PUBLISHABLE_KEY_VALUE="${SUPABASE_PUBLISHABLE_KEY:-sb_publishable_hB_aRh-dnicpRQq3wiRtWg_JTdhmMda}"

python3 - "$SUPABASE_URL_VALUE" "$SUPABASE_PUBLISHABLE_KEY_VALUE" <<'PY'
import sys
from urllib.parse import urlparse

url, key = (value.strip() for value in sys.argv[1:])
parsed = urlparse(url)
if parsed.scheme != "https" or not parsed.hostname or parsed.username or parsed.password:
    raise SystemExit("SUPABASE_URL must be a valid HTTPS URL.")
if not key or key.lower() in {"your-key", "your_supabase_key", "placeholder"}:
    raise SystemExit("SUPABASE_PUBLISHABLE_KEY is missing or is a placeholder.")
if not (key.startswith("sb_publishable_") or key.startswith("eyJ")):
    raise SystemExit("SUPABASE_PUBLISHABLE_KEY must be a Supabase publishable key or legacy anon JWT.")
PY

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
        gradlePluginPortal()
        google()
        mavenCentral()
    }
}

// Flutter's generated add-to-app plugin build invokes AGP's Dokka-backed
// javaDoc*Generation tasks. They are documentation-only and the Dokka analyzer
// cannot read the plugin's newer Kotlin 2.4 metadata reliably. The AAR does not
// ship generated Javadoc, so disable only these documentation tasks; compilation,
// packaging, lint, and tests remain enabled for every variant.
gradle.beforeProject { project ->
    project.tasks.configureEach { task ->
        if (task.name.startsWith('javaDoc') && task.name.endsWith('Generation')) {
            task.enabled = false
        }
    }
}
GRADLE
AAR_LOG="$(mktemp --suffix=.log)"
cleanup() {
  rm -f "$INIT_FILE" "$AAR_LOG"
}
trap cleanup EXIT

(
  cd "$MODULE_DIR"
  flutter pub get

  # Keep the generated add-to-app wrapper on the Gradle 9.6 line required
  # by this Flutter toolchain. Do not pin the Kotlin DSL plugin independently:
  # the Flutter SDK supplies its plugin version (the latest CI log resolved
  # 6.6.4). If resolution fails, diagnose repository/network resolution first.
  GENERATED_WRAPPER="$MODULE_DIR/.android/gradle/wrapper/gradle-wrapper.properties"
  if [[ ! -f "$GENERATED_WRAPPER" ]]; then
    echo "Flutter did not generate the expected Android Gradle wrapper: $GENERATED_WRAPPER" >&2
    exit 1
  fi
  if ! grep -q 'distributionUrl=.*gradle-9\.6\.0-' "$GENERATED_WRAPPER"; then
    sed -i 's#distributionUrl=.*#distributionUrl=https\\://services.gradle.org/distributions/gradle-9.6.0-bin.zip#' "$GENERATED_WRAPPER"
  fi

  for attempt in 1 2 3; do
    set +e
    flutter build aar --verbose \
      --dart-define="SUPABASE_URL=$SUPABASE_URL_VALUE" \
      --dart-define="SUPABASE_PUBLISHABLE_KEY=$SUPABASE_PUBLISHABLE_KEY_VALUE" 2>&1 | tee "$AAR_LOG"
    build_status=${PIPESTATUS[0]}
    set -e
    if [[ "$build_status" -eq 0 ]]; then
      break
    fi
    if grep -Eqi 'HTTP 429|429 Too Many Requests|status code 429|Too Many Requests' "$AAR_LOG" && [[ "$attempt" -lt 3 ]]; then
      wait_seconds=$((attempt * 20))
      echo "Maven Central rate-limited dependency resolution (attempt ${attempt}/3); retrying in ${wait_seconds}s."
      sleep "$wait_seconds"
      continue
    fi
    echo "Flutter AAR build failed on attempt ${attempt}/3; not retrying a non-rate-limit failure." >&2
    exit "$build_status"
  done
)

REPO_DIR="$MODULE_DIR/build/host/outputs/repo/com/hightechentertainment/hte_universe_flutter"
test -f "$REPO_DIR/flutter_debug/1.0/flutter_debug-1.0.pom"
test -f "$REPO_DIR/flutter_release/1.0/flutter_release-1.0.pom"
test -f "$REPO_DIR/flutter_debug/1.0/flutter_debug-1.0.aar"
test -f "$REPO_DIR/flutter_release/1.0/flutter_release-1.0.aar"
