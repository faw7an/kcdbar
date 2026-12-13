# KCDBar

KCDBar is an optional native macOS menu bar client for the KDE Connect daemon.
It displays connected devices, notifications, media controls, sharing actions,
and daemon status through the daemon's Unix-socket IPC. With more than one
paired phone, a picker chooses which phone quick actions and menu-bar drops
target, and feedback messages name that phone.

## Install the daemon first

KCDBar does not include or install the daemon. Install `kcd` separately from
the upstream project, for example:

```sh
brew install bethropolis/tap/kcd
kcd daemon
```

The daemon's macOS support, setup instructions, and authoritative IPC protocol
remain in [`bethropolis/kcd`](https://github.com/bethropolis/kcd). KCDBar
requires a running compatible daemon and access to its IPC socket. You can
choose a socket path in KCDBar Settings.

## Install KCDBar

Once the public Homebrew cask is available, install KCDBar with:

```sh
brew install --cask faw7an/kcdbar/kcdbar
```

Each successful push to `main` publishes a new immutable release and updates
the cask, once `HOMEBREW_TAP_GITHUB_TOKEN` is configured. Upgrade with
`brew upgrade --cask kcdbar`. Homebrew supports Apple Silicon and Intel Macs;
the cask downloads the matching DMG. KCDBar is macOS-only (macOS 14 or newer),
and the `kcd` daemon remains a separate install. To enable automatic cask
updates, add `HOMEBREW_TAP_GITHUB_TOKEN` in the `kcdbar` repository's Actions
secrets; it needs Contents read/write access to `faw7an/homebrew-kcdbar`.

KCDBar is ad-hoc signed and not notarized. After each installation and upgrade,
the cask recursively removes `com.apple.quarantine` from `KCDBar.app` only. It
does not change Gatekeeper settings or quarantine on other apps. This removes
the downloaded-app quarantine warning for this app. Install only if you trust
this source.

### Download a DMG manually

Public releases are available at
[`github.com/faw7an/kcdbar/releases`](https://github.com/faw7an/kcdbar/releases).
Download `KCDBar-macos-arm64.dmg` for Apple Silicon or
`KCDBar-macos-x86_64.dmg` for Intel, open it, and drag `KCDBar.app` to
Applications.

### Install from source

Clone the public repository and run the installer:

```sh
gh repo clone faw7an/kcdbar
cd kcdbar
./scripts/install-kcdbar.sh
```

The installer downloads the matching architecture archive from the rolling
`main-latest` prerelease, checks its SHA-256 checksum and code signature, then
installs it to `~/Applications/KCDBar.app` and opens it.

## Build from source

Requirements: macOS 14 or newer, Xcode Command Line Tools, Swift 5.9 or newer,
and a separately installed `kcd` daemon.

```sh
swift test -c release
./scripts/install-app.sh
```

To build the ad-hoc-signed app bundle directly and verify its signature:

```sh
./scripts/build-app.sh /tmp/KCDBar.app
codesign --verify --deep --strict /tmp/KCDBar.app
```

## Repository map

- `Sources/KCDBar/`: SwiftUI/AppKit menu bar application.
- `Sources/KCDKit/`: IPC client, wire models, decoders, and testable state
  reducers used by the app.
- `Tests/KCDKitTests/`: deterministic unit tests and captured protocol fixtures.
- `Resources/`: app bundle metadata and icon.
- `docs/KCD_IPC_COMPATIBILITY.md`: daemon IPC compatibility boundary.
- `docs/feature/`, `docs/review/`, `docs/features/issues/`: briefs, verified
  implementation reports, and open app issues.

## Agent and handoff workflow

Read [`AGENTS.md`](AGENTS.md), [`handoff.md`](handoff.md), and then the newest
dated entry in [`bridge.md`](bridge.md) before work. `bridge.md` is the durable
Codex/OpenCode conversation channel across sessions and machines. Preserve its
history and append dated instructions/findings. Check `docs/review/` and
`docs/features/issues/` before implementation or review. Record implementation
and actual checks in `docs/review/<feature>/IMPLEMENTATION.md`; retain
unresolved bugs in `docs/features/issues/`.

## License

MIT. See [LICENSE](LICENSE).
