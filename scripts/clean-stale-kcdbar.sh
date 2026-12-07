#!/bin/bash
set -euo pipefail

# Deregisters stale KCDBar copies from LaunchServices without deleting any
# files, then re-registers the installed app. Use --yes for non-interactive.

BID="io.github.bethropolis.kcd.KCDBar.v2"
LSREG="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"

APP=""
for candidate in "/Applications/KCDBar.app" "${HOME}/Applications/KCDBar.app"; do
    if [[ -d "${candidate}" ]]; then
        APP="${candidate}"
        break
    fi
done
if [[ -z "${APP}" ]]; then
    echo "KCDBar.app not found in /Applications or ~/Applications" >&2
    exit 1
fi
APP_REAL="$(cd "$(dirname "${APP}")" && pwd)/$(basename "${APP}")"

echo "Installed: ${APP_REAL}"
echo
echo "LaunchServices paths for ${BID}:"

PATHS="$("${LSREG}" -dump 2>/dev/null | perl -0777 -ne '
    for $block (split /^-{20,}$/m) {
        next unless $block =~ /identifier:\s+\Q'"${BID}"'\E/;
        ($path) = $block =~ /path:\s+(.+)/;
        print "$path\n" if defined $path;
    }
' | sort -u)"

if [[ -z "${PATHS}" ]]; then
    echo "  (none)"
fi

STALE_COUNT=0
while IFS= read -r path; do
    [[ -z "${path}" ]] && continue
    if [[ "${path}" == "${APP_REAL}" ]]; then
        echo "  keep:  ${path}"
    else
        echo "  stale: ${path}"
        STALE[${STALE_COUNT}]="${path}"
        STALE_COUNT=$((STALE_COUNT + 1))
    fi
done <<< "${PATHS}"

if [[ ${STALE_COUNT} -eq 0 ]]; then
    echo
    echo "No stale registrations to remove."
    exit 0
fi

if [[ "${1:-}" != "--yes" ]]; then
    echo
    read -r -p "Deregister ${STALE_COUNT} stale path(s)? No files are deleted. [y/N] " answer
    case "${answer}" in
        y|Y) ;;
        *) echo "Aborted."; exit 0 ;;
    esac
fi

index=0
while [[ ${index} -lt ${STALE_COUNT} ]]; do
    path="${STALE[${index}]}"
    "${LSREG}" -u "${path}" 2>/dev/null || true
    echo "deregistered: ${path}"
    index=$((index + 1))
done

"${LSREG}" -f "${APP_REAL}" 2>/dev/null || true
echo "re-registered: ${APP_REAL}"
echo
echo "Relaunch KCDBar and post a fresh notification."
