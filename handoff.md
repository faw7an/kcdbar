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

## Versioned DMG release — complete

The user requested easy macOS downloads through a DMG and asked whether KCDBar
is architecture-independent. It is macOS-only and supports Apple Silicon
(`arm64`) and Intel (`x86_64`); it is not a standalone daemon and needs the
separately installed `kcd` service.

The existing `.github/workflows/release.yml` builds both architectures and
publishes ZIPs plus checksums to private `main-latest`. Current work extends
the matrix artifacts with DMGs and adds versioned `v*` tag releases, keeping
the rolling ZIPs for `scripts/install-kcdbar.sh`. The README documents manual
DMG install and authenticated `gh release download`. As the repository is
private, anonymous `curl` or public Homebrew links cannot work.

Feature scope: [`docs/feature/kcdbar-versioned-dmg-releases.md`](docs/feature/kcdbar-versioned-dmg-releases.md).
The workflow is pushed. Main run
[47567005405](https://github.com/faw7an/kcdbar/actions/runs/47567005405) and
versioned release run
[47567305482](https://github.com/faw7an/kcdbar/actions/runs/47567305482) passed
on both architectures. The private [`v0.1.0` release](https://github.com/faw7an/kcdbar/releases/tag/v0.1.0)
contains arm64 and x86_64 DMGs, ZIPs, and checksums. The rolling `main-latest`
release contains the same asset types. See
[`docs/review/kcdbar-versioned-dmg-releases/IMPLEMENTATION.md`](docs/review/kcdbar-versioned-dmg-releases/IMPLEMENTATION.md).

The repository extraction is complete; see
[`docs/review/kcdbar-standalone-repository/IMPLEMENTATION.md`](docs/review/kcdbar-standalone-repository/IMPLEMENTATION.md).
Native UI/phone checks remain in the issue queue.

## Existing app issues

App-focused issues and previous implementation reports were copied to this
repo. Review the latest entries before assigning work. Issue 006 concerns SFTP
and spans the daemon and bar; daemon-side ownership remains in `faw7an/kcd`.
