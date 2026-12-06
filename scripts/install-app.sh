#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PACKAGE_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
DESTINATION="${1:-${HOME}/Applications/KCDBar.app}"
PARENT_DIR="$(dirname "${DESTINATION}")"
STAGED_APP="${PARENT_DIR}/.KCDBar.app.$$.tmp"

mkdir -p "${PARENT_DIR}"
trap 'rm -rf "${STAGED_APP}"' EXIT
"${SCRIPT_DIR}/build-app.sh" "${STAGED_APP}"
codesign --verify --deep --strict "${STAGED_APP}"

if [[ -e "${DESTINATION}" ]]; then
    BACKUP_APP="${PARENT_DIR}/.KCDBar.app.$$.backup"
    /bin/mv "${DESTINATION}" "${BACKUP_APP}"
    if ! /bin/mv "${STAGED_APP}" "${DESTINATION}"; then
        /bin/mv "${BACKUP_APP}" "${DESTINATION}"
        exit 1
    fi
    /bin/rm -rf "${BACKUP_APP}"
else
    /bin/mv "${STAGED_APP}" "${DESTINATION}"
fi

trap - EXIT
printf 'Installed %s\n' "${DESTINATION}"
# Force LaunchServices to re-read the replaced bundle so Finder, Dock, and the
# notification identity resolve the new icon instead of a cached previous copy.
LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
if [[ -x "${LSREGISTER}" ]]; then
    "${LSREGISTER}" -f "${DESTINATION}"
fi
pkill -x KCDBar 2>/dev/null || true
open "${DESTINATION}"
