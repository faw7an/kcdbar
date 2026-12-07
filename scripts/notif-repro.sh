#!/bin/bash
set -euo pipefail

# Builds and runs a tiny accessory (LSUIElement) app that posts a notification
# with a controlled shape, using KCDBar's icon assets. This isolates macOS 27
# notification behaviour from KCDBar itself.
#
# Variants:
#   A  plain title/body
#   B  + attachment
#   C  + attachment + subtitle + threadIdentifier + reply text-input action
#   D  same as C, but a fresh bundle identifier
#   E  subtitle + threadIdentifier + reply action, no attachment

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
VARIANT="${1:-A}"

case "${VARIANT}" in
    A|B|C|D|E) ;;
    *)
        echo "usage: $0 [A|B|C|D|E]" >&2
        exit 2
        ;;
esac

APP_NAME="KCDNotifRepro"
BASE_APP="${HOME}/Applications/${APP_NAME}.app"
FRESH_APP="${HOME}/Applications/${APP_NAME}-Fresh.app"
APP="${BASE_APP}"

command -v xcrun >/dev/null 2>&1 || { echo "xcrun not found; install Xcode." >&2; exit 1; }
command -v codesign >/dev/null 2>&1 || { echo "codesign not found." >&2; exit 1; }

SOURCE_APP="${KCD_REPRO_SOURCE:-}"
if [[ -z "${SOURCE_APP}" ]]; then
    for candidate in "/Applications/KCDBar.app" "${HOME}/Applications/KCDBar.app"; do
        if [[ -d "${candidate}" ]]; then
            SOURCE_APP="${candidate}"
            break
        fi
    done
fi

if [[ -n "${SOURCE_APP}" ]]; then
    VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' \
        "${SOURCE_APP}/Contents/Info.plist" 2>/dev/null || echo '?')"
    echo "Icon source: ${SOURCE_APP} (build ${VERSION})"
    if [[ -f "${SOURCE_APP}/Contents/Resources/Assets.car" ]]; then
        RENDITIONS="$(xcrun --sdk macosx assetutil --info \
            "${SOURCE_APP}/Contents/Resources/Assets.car" 2>/dev/null \
            | grep -c 'AppIcon' || true)"
        echo "Assets.car present in icon source (AppIcon mentions: ${RENDITIONS})"
    else
        echo "Assets.car missing in icon source; the repro will use the ICNS only"
    fi
else
    echo "KCDBar.app not found; using the repository ICNS"
fi

BUILD_DIR="$(mktemp -d "${TMPDIR:-/tmp}/kcdnotifrepro.XXXXXX")"
trap 'rm -rf "${BUILD_DIR}"' EXIT

xcrun swiftc -O \
    -framework AppKit -framework UserNotifications \
    -o "${BUILD_DIR}/${APP_NAME}" "${SCRIPT_DIR}/notif-repro/main.swift"

rm -rf "${BASE_APP}" "${FRESH_APP}"
mkdir -p "${BASE_APP}/Contents/MacOS" "${BASE_APP}/Contents/Resources"
cp "${BUILD_DIR}/${APP_NAME}" "${BASE_APP}/Contents/MacOS/${APP_NAME}"
cp "${SCRIPT_DIR}/notif-repro/Info.plist" "${BASE_APP}/Contents/Info.plist"
cp "${REPO_DIR}/Resources/Assets.xcassets/AppIcon.appiconset/icon_256x256.png" \
    "${BASE_APP}/Contents/Resources/attachment.png"

if [[ -n "${SOURCE_APP}" ]]; then
    cp "${SOURCE_APP}/Contents/Resources/AppIcon.icns" \
        "${BASE_APP}/Contents/Resources/AppIcon.icns"
    if [[ -f "${SOURCE_APP}/Contents/Resources/Assets.car" ]]; then
        cp "${SOURCE_APP}/Contents/Resources/Assets.car" \
            "${BASE_APP}/Contents/Resources/Assets.car"
    else
        /usr/libexec/PlistBuddy -c 'Delete :CFBundleIconName' \
            "${BASE_APP}/Contents/Info.plist" 2>/dev/null || true
    fi
else
    cp "${REPO_DIR}/Resources/AppIcon.icns" \
        "${BASE_APP}/Contents/Resources/AppIcon.icns"
    /usr/libexec/PlistBuddy -c 'Delete :CFBundleIconName' \
        "${BASE_APP}/Contents/Info.plist" 2>/dev/null || true
fi

if [[ "${VARIANT}" == "D" ]]; then
    cp -R "${BASE_APP}" "${FRESH_APP}"
    /usr/libexec/PlistBuddy -c \
        'Set :CFBundleIdentifier io.github.bethropolis.kcd.KCDNotifRepro.fresh' \
        "${FRESH_APP}/Contents/Info.plist"
    /usr/libexec/PlistBuddy -c 'Set :CFBundleName KCDNotifReproFresh' \
        "${FRESH_APP}/Contents/Info.plist"
    /usr/libexec/PlistBuddy -c 'Set :CFBundleDisplayName KCDNotifReproFresh' \
        "${FRESH_APP}/Contents/Info.plist"
    APP="${FRESH_APP}"
fi

codesign --force --deep --sign - "${APP}" >/dev/null
LSREG="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
if [[ -x "${LSREG}" ]]; then
    "${LSREG}" -f "${APP}" >/dev/null 2>&1 || true
fi

pkill -x "${APP_NAME}" 2>/dev/null || true
sleep 0.3
open -n "${APP}" --args "${VARIANT}"

cat <<EOF

Posted repro variant ${VARIANT} from:
  ${APP}

Look at the notification's leading identity tile.

Variants:
  A  plain title/body
  B  + attachment
  C  + attachment + subtitle + threadIdentifier + reply action
  D  same as C, fresh bundle identifier
  E  subtitle + threadIdentifier + reply action, no attachment

The first run of A (and of D) asks for notification permission — allow it.
If no notification appears, check the app log:
  log show --last 2m --predicate 'process == "KCDNotifRepro"' --info --debug | tail -20
Remove the repro later with:
  rm -rf "${BASE_APP}" "${FRESH_APP}"
EOF
