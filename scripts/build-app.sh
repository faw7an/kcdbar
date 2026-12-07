#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PACKAGE_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_ROOT="${PACKAGE_DIR}"
APP_BUNDLE="${1:-${REPO_ROOT}/dist/KCDBar.app}"

swift build -c release --package-path "${PACKAGE_DIR}" --product KCDBar
BUILD_DIR="$(swift build -c release --package-path "${PACKAGE_DIR}" --show-bin-path)"

install -d "${APP_BUNDLE}/Contents/MacOS"
install -d "${APP_BUNDLE}/Contents/Resources"
install -m 755 "${BUILD_DIR}/KCDBar" "${APP_BUNDLE}/Contents/MacOS/KCDBar"
install -m 644 "${PACKAGE_DIR}/Resources/Info.plist" "${APP_BUNDLE}/Contents/Info.plist"
# Give every build a unique version. LaunchServices and Notification Center
# can otherwise keep resolving the previously installed identity for the same
# bundle version, which makes a replaced app icon appear stale.
if [[ -z "${KCDBAR_BUILD:-}" ]]; then
  KCDBAR_BUILD="$(git -C "${REPO_ROOT}" rev-list --count HEAD 2>/dev/null || date +%s)"
fi
if [[ -n "${KCDBAR_VERSION:-}" ]]; then
  /usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString ${KCDBAR_VERSION}" \
    "${APP_BUNDLE}/Contents/Info.plist"
fi
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion ${KCDBAR_BUILD}" \
  "${APP_BUNDLE}/Contents/Info.plist"
# macOS 26 resolves the modern app icon from Assets.car/CFBundleIconName. Keep
# the legacy ICNS for older systems, and add the asset catalog when actool is
# available. Without it, do not advertise CFBundleIconName.
ASSET_INFO="$(mktemp "${TMPDIR:-/tmp}/kcdbar-assets.XXXXXX")"
trap 'rm -f "${ASSET_INFO}"' EXIT
if command -v xcrun >/dev/null 2>&1 && xcrun --find actool >/dev/null 2>&1; then
  if ACTOOL_OUTPUT="$(xcrun actool "${PACKAGE_DIR}/Resources/Assets.xcassets" \
    --compile "${APP_BUNDLE}/Contents/Resources" \
    --platform macosx --target-device mac \
    --minimum-deployment-target 14.0 \
    --app-icon AppIcon \
    --output-partial-info-plist "${ASSET_INFO}" 2>&1)"; then
    /usr/libexec/PlistBuddy -c "Add :CFBundleIconName string AppIcon" \
      "${APP_BUNDLE}/Contents/Info.plist" 2>/dev/null \
      || /usr/libexec/PlistBuddy -c "Set :CFBundleIconName AppIcon" \
        "${APP_BUNDLE}/Contents/Info.plist"
  else
    /bin/rm -f "${APP_BUNDLE}/Contents/Resources/Assets.car"
    printf 'warning: actool failed; using AppIcon.icns only\n' >&2
    printf '%s\n' "${ACTOOL_OUTPUT}" | sed 's/^/actool: /' >&2
  fi
else
  printf 'warning: actool unavailable; using AppIcon.icns only\n' >&2
fi
# actool can emit its own reduced AppIcon.icns alongside Assets.car. Restore
# the full legacy icon after catalog compilation for systems using CFBundleIconFile.
install -m 644 "${PACKAGE_DIR}/Resources/AppIcon.icns" "${APP_BUNDLE}/Contents/Resources/AppIcon.icns"
if [[ -n "${KCD_CODESIGN_IDENTITY:-}" ]]; then
  codesign --force --sign "${KCD_CODESIGN_IDENTITY}" \
    --options runtime --timestamp "${APP_BUNDLE}"
else
  codesign --force --sign - --timestamp=none "${APP_BUNDLE}"
fi

printf 'Built %s\n' "${APP_BUNDLE}"
