# KCDBar Standalone Repository Extraction

## Result

KCDBar is now in private repository `faw7an/kcdbar`, separate from
`faw7an/kcd`, which continues to own the daemon and its macOS support. The
Swift package's Git subtree history was preserved. KCDBar remains a client of
the daemon's Unix-socket IPC; no Go daemon source was copied into this repo.

The extracted repository includes `KCDBar`, `KCDKit`, all `KCDKitTests` and
fixtures, bundle metadata/icon, build/install scripts, app-specific issue and
review records, agent handoff/bridge instructions, an app-facing IPC contract,
and a KCDBar-only GitHub Actions workflow. The workflow tests and builds on
native arm64 and Intel macOS runners and publishes installable archives plus
checksums to the private rolling `main-latest` prerelease after every push to
`main`.

The release installer requires authenticated GitHub CLI access because the
repository is private. It selects the host architecture, verifies the
downloaded SHA-256 checksum and bundle signature, and installs/opens the app.
It does not install or start the daemon.

## Checks run locally

- `swift test -c release` — passed, 67 tests in 10 suites.
- `./scripts/build-app.sh /tmp/KCDBar-standalone.app` — passed.
- `codesign --verify --deep --strict /tmp/KCDBar-standalone.app` — passed.
- Verified `Contents/Resources/AppIcon.icns` exists.
- `plutil -lint Resources/Info.plist` — passed.
- `bash -n scripts/build-app.sh scripts/install-app.sh scripts/install-kcdbar.sh` — passed.
- Parsed `.github/workflows/release.yml` with Ruby YAML — passed.
- `git diff --check` — passed before commit.

## Still to verify

- The first push-triggered GitHub Actions run must pass on both macOS
  architectures and publish the rolling prerelease.
- The user should grant repository access to anyone who needs to install this
  private app. Private release assets are not public curl downloads.
- Physical phone and native UI checks remain listed in
  [`docs/MACOS_TESTING.md`](../../MACOS_TESTING.md) and the copied issue files.
- The `faw7an/kcd` fork still needs its duplicate KCDBar source, installer, and
  release job removed, with daemon-side macOS support retained and its README/
  support documentation linked to this repository.
