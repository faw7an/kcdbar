# KCDBar Agent Instructions

KCDBar is a native Swift macOS menu bar client for a separately installed
`kcd` daemon. It communicates through the daemon's Unix-socket IPC. This repo
does not own or bundle KDE Connect protocol transport, daemon services, or the
daemon installer.

## Read first

At the start of work, read these in order:

1. This file.
2. [`handoff.md`](handoff.md) for current repo state and next steps.
3. [`bridge.md`](bridge.md), newest dated entry first, for the user's latest
   direction and Codex/OpenCode conversation updates.
4. Relevant implementation reports in `docs/review/` and issue reports in
   `docs/features/issues/`.
5. The matching brief in `docs/feature/`, if one exists.

`bridge.md` is the cross-session and cross-machine communication mechanism.
Preserve prior entries and append dated updates. Keep `handoff.md` current when
the active task, branch, checks, or remaining work changes.

## Scope and daemon compatibility

### Local companion repository

In the current workspace, the daemon repository is the sibling directory
`../kcd`; this app repository is `../kcdbar`. OpenCode may inspect both
checkouts for cross-repository work. Keep KCDBar UI/app/installer changes here
and daemon/protocol/IPC-server changes in `../kcd`. For work crossing the IPC
boundary, read both repositories' `AGENTS.md`, `handoff.md`, and newest
`bridge.md` entries, and coordinate through their feature briefs and review
records. On machines without the sibling checkout, use `faw7an/kcd` and follow
its own instructions.

- Keep daemon code and daemon-side macOS support in
  [`bethropolis/kcd`](https://github.com/bethropolis/kcd). Coordinate required
  IPC changes there; do not copy Go code here.
- KCDBar must not download, install, start, or bundle the daemon. Users install
  the daemon separately and KCDBar connects to its IPC socket.
- Preserve the current IPC request/response and watch-stream behavior. New
  daemon integration must be additive and documented in
  `docs/KCD_IPC_COMPATIBILITY.md`; the authoritative full protocol is upstream.
- Keep app code modular and use the existing `KCDKit` models/reducers where
  appropriate. Do not add unnecessary fallbacks or fake daemon state/actions.
- Preserve notification privacy: never log notification body, sender, or
  message content.
- Keep the app bundle identifier stable unless the user explicitly requests a
  migration; changing it affects macOS notification and permission identity.

## Testing and validation

Run relevant checks that the current environment supports. On macOS, the
release-gate commands are:

```sh
swift test -c release
./scripts/build-app.sh /tmp/KCDBar.app
codesign --verify --deep --strict /tmp/KCDBar.app
```

GitHub Actions tests and packages on native Apple Silicon and Intel macOS
runners. SwiftUI/AppKit, Notification Center, Login Item, permissions, menu bar
behavior, and physical phone integration need native macOS/device verification;
never claim them passed unless actually tested. Add regression tests for state
logic changes and run the full Swift test suite.

## User handoff and review

- Do not make code changes unless the user requests implementation. For new
  work, create/update `docs/feature/<feature>.md` and hand it through
  `bridge.md`.
- Check all applicable `docs/features/issues/` and `docs/review/` files before
  implementing and before closing review.
- Write verified changes and commands/results to
  `docs/review/<feature>/IMPLEMENTATION.md`. Keep unresolved defects in
  `docs/features/issues/`; do not erase the audit trail.
- Keep the install and release path scoped to the KCDBar app. Private release
  downloads require repository access and authenticated GitHub CLI.
