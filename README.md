# KCDBar

KCDBar is an optional native macOS menu bar client for the KDE Connect daemon.
It displays connected devices, notifications, media controls, sharing actions,
and daemon status through the daemon's Unix-socket IPC.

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

## Download a release

This repository is private. Installers need GitHub CLI access to
`faw7an/kcdbar` and must authenticate first:

```sh
gh auth login
gh repo clone faw7an/kcdbar
cd kcdbar
./scripts/install-kcdbar.sh
```

The script downloads the matching arm64 or Intel archive from the rolling
`main-latest` prerelease, verifies its SHA-256 checksum and code signature, then
installs it to `~/Applications/KCDBar.app` and opens it. Each push to `main`
rebuilds the rolling release. Versioned releases also provide a DMG for each
Mac architecture. In a versioned release, download
`KCDBar-macos-arm64.dmg` for Apple Silicon or `KCDBar-macos-x86_64.dmg` for
Intel, open it, and drag `KCDBar.app` to Applications. You can download a
versioned DMG with `gh release download vX.Y.Z --repo faw7an/kcdbar
--pattern 'KCDBar-macos-arm64.dmg'` (replace the tag and asset for your Mac).
The application is ad-hoc signed and not notarized.

KCDBar is macOS-only and supports Apple Silicon and Intel Macs. It requires a
separately installed, running `kcd` daemon. Since this repository is private,
release downloads require GitHub access; anonymous `curl` and public Homebrew
installation are not available.

Only users granted access to this private repository can clone it or download
its releases. Do not treat the private release URL as a public install link.

## Build from source

Requirements: macOS 14 or newer, Xcode Command Line Tools, Swift 5.9 or newer,
and a separately installed `kcd` daemon.

```sh
swift test -c release
./scripts/install-app.sh
```

To only build a signed app bundle:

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
