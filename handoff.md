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

## Extraction acceptance still to complete

- [ ] Add and verify the app-only GitHub Actions release workflow on both
      architectures.
- [ ] Remove the duplicate KCDBar package, installer, and KCDBar release jobs
      from `faw7an/kcd`, while preserving all Go daemon macOS support.
- [ ] Update the daemon fork's README and `docs/MACOS_SUPPORT.md` with the new
      repository link and independent install steps.
- [ ] Verify both repositories' bridge and handoff instructions from their
      clean checkouts.

## Existing app issues

App-focused issues and previous implementation reports were copied to this
repo. Review the latest entries before assigning work. Issue 006 concerns SFTP
and spans the daemon and bar; daemon-side ownership remains in `faw7an/kcd`.
