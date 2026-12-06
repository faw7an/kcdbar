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
install -m 644 "${PACKAGE_DIR}/Resources/AppIcon.icns" "${APP_BUNDLE}/Contents/Resources/AppIcon.icns"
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
if [[ -n "${KCD_CODESIGN_IDENTITY:-}" ]]; then
  codesign --force --sign "${KCD_CODESIGN_IDENTITY}" \
    --options runtime --timestamp "${APP_BUNDLE}"
else
  codesign --force --sign - --timestamp=none "${APP_BUNDLE}"
fi

printf 'Built %s\n' "${APP_BUNDLE}"
