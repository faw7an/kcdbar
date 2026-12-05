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
- `git diff --check` reported intentional Markdown hard-break trailing spaces in
  inherited documentation; no source files were implicated.

## GitHub Actions and release

Commit `a4c959ebc75f74c7fda2eef03154d1af655336d2` passed workflow run
[47563637979](https://github.com/faw7an/kcdbar/actions/runs/47563637979). The
arm64 and x86_64 jobs each passed Swift tests and app packaging. The publish job
created the private `main-latest` prerelease with `KCDBar-macos-arm64.zip`,
`KCDBar-macos-x86_64.zip`, and `checksums.txt`.

## Still to verify

- The user should grant repository access to anyone who needs to install this
  private app. Private release assets are not public curl downloads.
- Physical phone and native UI checks remain listed in
  [`docs/MACOS_TESTING.md`](../../MACOS_TESTING.md) and the copied issue files.
- Daemon split commit
  [`3d11627`](https://github.com/faw7an/kcd/commit/3d116277305bda0ba322cc62db8b011e05170cf9)
  passed CI run
  [47564339245](https://github.com/faw7an/kcd/actions/runs/47564339245) and
  main release run
  [47564339191](https://github.com/faw7an/kcd/actions/runs/47564339191). Its
  rolling release now contains daemon assets only; stale KCDBar zip assets were
  removed.
