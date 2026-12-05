# KCDBar versioned DMG releases

## Delivered

- GitHub Actions now runs for pushes to `main` and version tags matching
  `v*`, on native Apple Silicon and Intel macOS runners.
- Each architecture job still runs Swift tests and builds/signature-checks the
  app, then creates both its existing ZIP and a compressed DMG.
- The rolling `main-latest` prerelease remains available for the authenticated
  shell installer. Version tags publish non-prerelease GitHub releases with
  both architecture DMGs, both ZIPs, and a SHA-256 manifest.
- The README explains the manual DMG install, authenticated GitHub CLI
  download, private access requirement, macOS-only support, both architectures,
  and the separate daemon dependency.

## Compatibility and distribution choices

KCDBar is separate from the daemon repository and application bundle, but it is
not functionally standalone: it requires the separately installed `kcd`
daemon and uses its Unix-socket IPC. The app supports macOS on Apple Silicon
(`arm64`) and Intel (`x86_64`). This repository is private, so raw anonymous
`curl` downloads and public Homebrew installation cannot access its assets.
The existing authenticated `gh` installer remains available, and versioned
DMGs support ordinary browser downloads for users with repository access.

## Files changed

- `.github/workflows/release.yml`
- `README.md`
- `docs/feature/kcdbar-versioned-dmg-releases.md`
- `handoff.md`
- `bridge.md`

## Checks

- Ruby YAML parser loaded `.github/workflows/release.yml` successfully.
- `bash -n scripts/install-kcdbar.sh` passed.
- `git diff --check` passed.
- Main workflow run
  [47567005405](https://github.com/faw7an/kcdbar/actions/runs/47567005405)
  passed Swift tests, app packaging, and DMG creation on arm64 and x86_64. The
  rolling `main-latest` now includes both DMGs, both ZIPs, and checksums.
- Versioned release workflow run
  [47567305482](https://github.com/faw7an/kcdbar/actions/runs/47567305482)
  passed on arm64 and x86_64. Private release
  [`v0.1.0`](https://github.com/faw7an/kcdbar/releases/tag/v0.1.0) is published
  as a non-prerelease with both DMGs, both ZIPs, and checksums.
- Native DMG opening, dragging the app to Applications, and first-launch
  Gatekeeper behavior remain macOS manual checks. The app is ad-hoc signed and
  not notarized.
