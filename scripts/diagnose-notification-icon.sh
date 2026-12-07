#!/bin/bash
set -euo pipefail

# Read-only report for the blank KCDBar notification identity tile.
# It does not modify the app, notification settings, LaunchServices, or caches.

BID="io.github.bethropolis.kcd.KCDBar.v2"
LOWER_BID="$(printf '%s' "${BID}" | tr '[:upper:]' '[:lower:]')"
LSREG="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"

APP=""
for candidate in "/Applications/KCDBar.app" "${HOME}/Applications/KCDBar.app"; do
    if [[ -d "${candidate}" ]]; then
        APP="${candidate}"
        break
    fi
done

echo "== macOS =="
sw_vers

echo
echo "== KCDBar bundle =="
if [[ -z "${APP}" ]]; then
    echo "KCDBar.app not found in /Applications or ~/Applications"
    exit 1
fi
echo "path: ${APP}"
echo "bundle id: $(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "${APP}/Contents/Info.plist")"
echo "short version: $(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "${APP}/Contents/Info.plist")"
echo "build: $(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "${APP}/Contents/Info.plist")"
echo "icon file: $(/usr/libexec/PlistBuddy -c 'Print :CFBundleIconFile' "${APP}/Contents/Info.plist" 2>/dev/null || echo '(none)')"
echo "icon name: $(/usr/libexec/PlistBuddy -c 'Print :CFBundleIconName' "${APP}/Contents/Info.plist" 2>/dev/null || echo '(none)')"
ls -l "${APP}/Contents/Resources/AppIcon.icns" "${APP}/Contents/Resources/Assets.car" 2>/dev/null || true
shasum -a 256 "${APP}/Contents/Resources/AppIcon.icns" 2>/dev/null || true
if codesign --verify --deep --strict "${APP}" >/dev/null 2>&1; then
    echo "signature: OK"
else
    echo "signature: FAILED"
fi
echo "running process:"
pgrep -fl 'KCDBar' || true

echo
echo "== Assets.car =="
if [[ -f "${APP}/Contents/Resources/Assets.car" ]]; then
    echo "AppIcon mentions: $(xcrun --sdk macosx assetutil --info "${APP}/Contents/Resources/Assets.car" 2>/dev/null | grep -c 'AppIcon' || true)"
    xcrun --sdk macosx assetutil --info "${APP}/Contents/Resources/Assets.car" 2>/dev/null \
        | grep -i -E 'appearance|luminosity|dark' | head -20 || true
else
    echo "Assets.car missing"
fi

echo
echo "== LaunchServices resolution =="
echo -n "exact id: "
osascript -e "POSIX path of (path to application id \"${BID}\")" 2>&1 || echo "not resolved"
echo -n "lowercase id: "
osascript -e "POSIX path of (path to application id \"${LOWER_BID}\")" 2>&1 || echo "not resolved"
echo "mdfind:"
mdfind "kMDItemCFBundleIdentifier == '${BID}'" 2>/dev/null || true

echo
echo "== LaunchServices records (version, path) =="
"${LSREG}" -dump 2>/dev/null | perl -0777 -ne '
    for $block (split /^-{20,}$/m) {
        next unless $block =~ /identifier:\s+\Q'"${BID}"'\E/;
        ($path) = $block =~ /path:\s+(.+)/;
        ($version) = $block =~ /version:\s+([0-9.]+)/;
        print(($version // "?"), "\t", ($path // "?"), "\n");
    }
' || true

echo
echo "== usernoted app row =="
DB="${HOME}/Library/Group Containers/group.com.apple.usernoted/db2/db"
if command -v sqlite3 >/dev/null 2>&1 && [[ -f "${DB}" ]]; then
    sqlite3 -readonly "${DB}" \
        "SELECT app_id, identifier, badge FROM app WHERE identifier LIKE '%kcdbar%';" 2>&1 || true
else
    echo "sqlite3 or usernoted database unavailable"
fi

echo
echo "== ncprefs =="
rm -f /tmp/kcd-ncprefs.plist
if defaults export com.apple.ncprefs /tmp/kcd-ncprefs.plist >/dev/null 2>&1 \
    && [[ -s /tmp/kcd-ncprefs.plist ]]; then
    plutil -p /tmp/kcd-ncprefs.plist 2>/dev/null \
        | grep -i -B4 -A12 'kcdbar' || echo "no KCDBar entry"
else
    echo "com.apple.ncprefs domain is empty or missing"
fi

echo
echo "== notification daemons =="
pgrep -fl 'usernotif|usernoted|NotificationCenter' || true

echo
echo "== icon style hints =="
defaults read -g 2>/dev/null | grep -i -E 'icon|appearance' | head -10 || true
defaults read com.apple.dock 2>/dev/null | grep -i -E 'icon|appearance' | head -10 || true

echo
echo "== recent KCDBar log lines =="
log show --last 30m --predicate 'process == "KCDBar"' --info --debug 2>/dev/null \
    | grep 'KCDBar:' | tail -20 || echo "no recent KCDBar log lines"
