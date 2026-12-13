# Automatic Homebrew releases for KCDBar

Status: ad-hoc-signed Homebrew distribution with per-app quarantine removal.

## Goal

On each push to `main`, test and build KCDBar for Apple Silicon and Intel, then
publish immutable public DMGs and update the public Homebrew cask. The app uses
ad-hoc signing and is not notarized. The cask removes quarantine from
`KCDBar.app` only after each install and upgrade, without changing system-wide
Gatekeeper settings. Install the `kcd` daemon separately.

## Distribution

- `faw7an/kcdbar` and the tap `faw7an/homebrew-kcdbar` are public.
- Homebrew downloads per-architecture DMGs from immutable releases in the tap
  repo. The workflow calculates real SHA-256 values and writes them to the cask.
- The cask updater is a reusable workflow hosted in the tap repository, so other
  app repositories can publish casks there or to another destination tap using
  the same artifact mapping and checksum flow.
- Install with `brew install --cask faw7an/kcdbar/kcdbar`; upgrade with
  `brew upgrade --cask kcdbar`.
- The app supports macOS 14+, Apple Silicon, and Intel. It requires the separate
  `kcd` daemon.
- The postflight hook removes `com.apple.quarantine` recursively from only
  `KCDBar.app`, without sudo. Do not change Gatekeeper settings or quarantine
  on other apps.

## GitHub Actions secret

Only one secret is required:

- `HOMEBREW_TAP_GITHUB_TOKEN`: a fine-grained token restricted to
  `faw7an/homebrew-kcdbar`, with Contents read/write permission. Add it under
  `faw7an/kcdbar` → Settings → Secrets and variables → Actions.

No Apple Developer ID, App Store Connect, or notarization credentials are
required. The workflow builds the existing ad-hoc-signed app and publishes the
Homebrew release after both architecture builds and Swift tests pass. If the
secret is absent, ordinary GitHub releases continue and only the cask update is
skipped.

## Acceptance

- A successful `main` push updates the rolling release and creates an immutable
  Homebrew release containing arm64 and Intel DMGs.
- The cask points to those exact assets and uses their SHA-256 checksums.
- The cask's structured `postflight_steps` hook removes quarantine after clean
  installs and upgrades.
- Cask caveats and both READMEs state that KCDBar is not notarized, that the cask
  removes quarantine from KCDBar.app only, and how to build from source.
- No system-wide Gatekeeper setting is changed; no sudo is used.
