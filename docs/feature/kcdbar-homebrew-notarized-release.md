# Automatic Homebrew releases for KCDBar

Status: switched to ad-hoc-signed Homebrew releases for a free Apple developer account.

## Goal

On each push to `main`, test and build KCDBar for Apple Silicon and Intel, then
publish immutable public DMGs and update the public Homebrew cask. The app uses
ad-hoc signing and is not notarized; users may have to approve its first launch
in macOS. Install the `kcd` daemon separately.

## Distribution

- `faw7an/kcdbar` and the tap `faw7an/homebrew-kcdbar` are public.
- Homebrew downloads per-architecture DMGs from immutable releases in the tap
  repo. The workflow calculates real SHA-256 values and writes them to the cask.
- Install with `brew install --cask faw7an/kcdbar/kcdbar`; upgrade with
  `brew upgrade --cask kcdbar`.
- The app supports macOS 14+, Apple Silicon, and Intel. It requires the separate
  `kcd` daemon.
- Do not strip quarantine or otherwise bypass Gatekeeper. Explain the first-run
  approval users may need to make in macOS.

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
- `brew install --cask faw7an/kcdbar/kcdbar` installs KCDBar; users are told that
  macOS may require first-launch approval because the build is not notarized.
- Homebrew does not remove Gatekeeper quarantine or claim to bypass Gatekeeper.
