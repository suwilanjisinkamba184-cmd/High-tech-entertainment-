#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
NATIVE_DIR="$ROOT_DIR/hte-universe-native"
APP_DIR="$NATIVE_DIR/app"
MANIFEST="$APP_DIR/src/main/AndroidManifest.xml"
APP_GRADLE="$APP_DIR/build.gradle.kts"

# Known former Compose product screens must remain deleted, not dormant fallbacks.
legacy_ui_paths=(
  "$APP_DIR/src/main/java/com/hightechentertainment/app/MainActivity.kt"
  "$APP_DIR/src/main/java/com/hightechentertainment/app/UniverseShell.kt"
  "$APP_DIR/src/main/java/com/hightechentertainment/app/FounderStudioScreen.kt"
  "$APP_DIR/src/main/java/com/hightechentertainment/app/SettingsHub.kt"
  "$APP_DIR/src/main/java/com/hightechentertainment/app/VoiceAssistantDialog.kt"
  "$APP_DIR/src/main/java/com/hightechentertainment/app/MemberCenter.kt"
  "$APP_DIR/src/main/java/com/hightechentertainment/app/Universe2026Home.kt"
  "$APP_DIR/src/main/java/com/hightechentertainment/app/HteSplashScreen.kt"
  "$APP_DIR/src/main/java/com/hightechentertainment/app/ui/design/HteComponents.kt"
  "$APP_DIR/src/main/java/com/hightechentertainment/app/ui/design/HteGlowingIconBadge.kt"
  "$APP_DIR/src/main/java/com/hightechentertainment/app/ui/design/HteIcons.kt"
  "$APP_DIR/src/main/java/com/hightechentertainment/app/ui/design/HteTheme.kt"
)
for path in "${legacy_ui_paths[@]}"; do
  if [[ -e "$path" ]]; then
    echo "::error::Legacy native Compose UI file has been restored: ${path#"$ROOT_DIR/"}"
    exit 1
  fi
done

# No Compose presentation API or Activity content renderer may exist in the
# native application source. Kotlin platform services remain permitted.
if grep -R -n -E '@Composable|androidx\.compose|ComposeView|AbstractComposeView|setContent[[:space:]]*[{]' \
  "$APP_DIR/src" --include='*.kt'; then
  echo "::error::Jetpack Compose UI code is forbidden. Implement product UI in Flutter."
  exit 1
fi

# No Compose UI dependencies, compiler plugin, or build feature may be re-added.
if grep -R -n -E 'androidx\.compose|org\.jetbrains\.kotlin\.plugin\.compose|composeOptions|buildFeatures[[:space:]]*[{][^}]*compose' \
  "$NATIVE_DIR" --include='*.gradle' --include='*.gradle.kts' --include='*.toml'; then
  echo "::error::Jetpack Compose Gradle configuration is forbidden."
  exit 1
fi

python3 - "$MANIFEST" <<'PY'
import sys
import xml.etree.ElementTree as ET

android = "{http://schemas.android.com/apk/res/android}"
root = ET.parse(sys.argv[1]).getroot()
launchers = []
for activity in root.findall("./application/activity"):
    intent_filters = activity.findall("intent-filter")
    for intent_filter in intent_filters:
        actions = {node.get(android + "name") for node in intent_filter.findall("action")}
        categories = {node.get(android + "name") for node in intent_filter.findall("category")}
        if "android.intent.action.MAIN" in actions and "android.intent.category.LAUNCHER" in categories:
            launchers.append(activity.get(android + "name"))
if launchers != [".HteFlutterActivity"]:
    raise SystemExit(f"Expected only .HteFlutterActivity as launcher; found {launchers!r}")
PY

if grep -n -E 'androidx\.compose|org\.jetbrains\.kotlin\.plugin\.compose|composeOptions' "$APP_GRADLE"; then
  echo "::error::Compose build configuration detected in app Gradle file."
  exit 1
fi

# Keep the full official logo for brand/splash surfaces and the simplified crop for launcher use.
FLUTTER_LOGO="$ROOT_DIR/hte-universe-flutter/assets/brand/hte-universe-official-logo.webp"
ANDROID_LOGO="$APP_DIR/src/main/res/drawable-nodpi/ht_logo_official.webp"
ANDROID_LAUNCHER_MARK="$APP_DIR/src/main/res/drawable-nodpi/ht_launcher_mark.png"
WEBSITE_LOGO="$ROOT_DIR/website/public/images/brand/hte-universe-official-logo.webp"
WEBSITE_ICON="$ROOT_DIR/website/public/images/brand/apple-touch-icon.png"
WEBSITE_NAV="$ROOT_DIR/website/src/components/PublicPageNav.astro"
WEBSITE_LAYOUT="$ROOT_DIR/website/src/layouts/SiteLayout.astro"
FLUTTER_PUBSPEC="$ROOT_DIR/hte-universe-flutter/pubspec.yaml"
FLUTTER_SHELL="$ROOT_DIR/hte-universe-flutter/lib/src/hte_shell.dart"
MODULE_PUBSPEC_TEMPLATE="$ROOT_DIR/.github/templates/hte-flutter-module-pubspec.yaml"
ANDROID_INSET="$APP_DIR/src/main/res/drawable/ht_logo_inset.xml"
test -s "$FLUTTER_LOGO"
test -s "$ANDROID_LOGO"
test -s "$ANDROID_LAUNCHER_MARK"
test -s "$WEBSITE_LOGO"
test -s "$WEBSITE_ICON"
! grep -q "monochrome" "$APP_DIR/src/main/res/mipmap-anydpi-v26/ic_launcher.xml"
! grep -q "monochrome" "$APP_DIR/src/main/res/mipmap-anydpi-v26/ic_launcher_round.xml"
grep -Fq 'assets/brand/hte-universe-official-logo.webp' "$FLUTTER_PUBSPEC"
grep -Fq 'assets/brand/hte-universe-official-logo.webp' "$FLUTTER_SHELL"
grep -Fq 'assets/brand/hte-universe-official-logo.webp' "$MODULE_PUBSPEC_TEMPLATE"
! grep -Fq 'assets/brand/high-tech-logo.svg' "$MODULE_PUBSPEC_TEMPLATE"
grep -Fq '@drawable/ht_launcher_mark' "$ANDROID_INSET"
grep -Fq 'images/brand/hte-universe-official-logo.webp' "$WEBSITE_NAV"
grep -Fq 'images/brand/apple-touch-icon.png' "$WEBSITE_LAYOUT"
if grep -R -n 'assets/brand/high-tech-logo.svg' "$ROOT_DIR/hte-universe-flutter/lib" "$ROOT_DIR/hte-universe-flutter/pubspec.yaml"; then
  echo "::error::Retired Flutter logo is still referenced. Use only the user-supplied official HTE logo."
  exit 1
fi

echo "Flutter-only UI and official supplied-logo invariants verified."
