# KCDBar Handoff

Updated: 2026-12-06

## Current state

KCDBar was extracted from `faw7an/kcd` into this private repository while
preserving the Swift package's subtree history. This repository owns the
SwiftUI/AppKit app, `KCDKit`, its fixtures/tests, app resources, app installer,
and KCDBar release workflow. The daemon and daemon-side macOS support remain in
`faw7an/kcd`, a fork of `bethropolis/kcd`.

KCDBar connects to a separately installed daemon through Unix-socket IPC. It
does not contain or install the daemon. See
[`docs/KCD_IPC_COMPATIBILITY.md`](docs/KCD_IPC_COMPATIBILITY.md).

## Read first

Read `AGENTS.md`, this handoff, then the latest dated entry in `bridge.md`.
`bridge.md` is the durable conversation bridge for Codex/OpenCode across
sessions and machines. Preserve prior notes and append dated updates. Check
`docs/review/` and `docs/features/issues/` before app work.

## Build and test

```sh
swift test -c release
./scripts/build-app.sh /tmp/KCDBar.app
codesign --verify --deep --strict /tmp/KCDBar.app
```

`scripts/install-kcdbar.sh` downloads the matching architecture asset from the
private `main-latest` release using authenticated `gh`, verifies SHA-256 and
the app signature, then installs and opens it. Native macOS UI, notifications,
permissions, and phone behavior still need device checks as documented in
`docs/MACOS_TESTING.md` and the individual issue/review files.

## Extraction status

- [x] App-only GitHub Actions workflow passed on arm64 and x86_64 and published
      private `main-latest` archives and checksums (run 47563637979).
- [x] Daemon-repo cleanup, README/support links, and daemon-only release
      workflow are committed to `faw7an/kcd` main; CI and release runs passed.
- [x] Both repositories include handoff/bridge instructions for clean
      cross-session and cross-machine continuation.

## Current checkpoint and next steps

Latest app commit is `d9b9106`. Its docs-only push triggered workflow run
[47564949485](https://github.com/faw7an/kcdbar/actions/runs/47564949485), which
was still running at handoff. The previous app workflow on `33ff8ca` passed
(run `47564263164`) and published both architecture archives and checksums.
The daemon split is complete in `faw7an/kcd` commit `3d11627`, with follow-up
handoff/report commit `fcbff44`; its code-changing commit's CI and release runs
passed (`47564339245`, `47564339191`). A docs-only follow-up main release run
for `fcbff44` was still running:
[47564935684](https://github.com/faw7an/kcd/actions/runs/47564935684).

Next: read this file and the newest `bridge.md` entry, verify both pending
workflow results, and update the extraction report only if they differ from the
previous successful runs. Confirm private `main-latest` app assets and that the
daemon rolling release contains only daemon archives. Then the repo split task
is complete; remaining native UI/phone checks belong to the app issue queue.
Avoid another push solely for docs until these workflows finish, since each
push triggers the release workflow.

This handoff update is also being pushed as a docs commit and will start a new
app release workflow. Check the newest Actions run before treating the listed
run ID as current.

## Existing app issues

App-focused issues and previous implementation reports were copied to this
repo. Review the latest entries before assigning work. Issue 006 concerns SFTP
and spans the daemon and bar; daemon-side ownership remains in `faw7an/kcd`.
