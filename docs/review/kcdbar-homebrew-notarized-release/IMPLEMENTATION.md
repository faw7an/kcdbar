# KCDBar Homebrew and notarized release automation

## Prepared

- Made `faw7an/kcdbar` public at the user's direction so source and ordinary
  release assets can be downloaded without authentication.
- Created the public `faw7an/homebrew-kcdbar` tap. Its README documents the
  install and upgrade commands; the cask is intentionally not present until a
  signed and notarized build can be published.
- Updated `.github/workflows/release.yml` to optionally import a Developer ID
  certificate, sign with hardened runtime and secure timestamp, notarize and
  staple each app and DMG, then publish immutable architecture DMGs with exact
  SHA-256 values and update the tap cask after both architecture builds pass.
- Kept the existing rolling release path working when credentials are absent.
  In that state it produces the existing ad-hoc artifacts and clearly skips
  Homebrew publication.
- Updated the local build script to use Developer ID signing when configured
  and retain ad-hoc signing for ordinary local builds. Updated install and
  release documentation, including the separate daemon requirement.

## Required GitHub Actions secrets

Configure all eight secrets in `faw7an/kcdbar` before expecting Homebrew
publication:

- `APPLE_DEVELOPER_ID_P12_BASE64`
- `APPLE_DEVELOPER_ID_P12_PASSWORD`
- `APPLE_DEVELOPER_IDENTITY`
- `APPLE_TEAM_ID`
- `APPLE_NOTARY_KEY_ID`
- `APPLE_NOTARY_ISSUER_ID`
- `APPLE_NOTARY_PRIVATE_KEY_BASE64`
- `HOMEBREW_TAP_GITHUB_TOKEN` with contents write access to
  `faw7an/homebrew-kcdbar`

The available local identity is Apple Development, not Developer ID
Application. No Actions secrets were present during this implementation, so a
notarized first release and installable cask could not be published or tested.
The repository's existing `v0.1.0` release predates notarization and may still
show a Gatekeeper warning.

## Checks

- `ruby -e 'require "yaml"; YAML.load_file(".github/workflows/release.yml")'` —
  passed.
- `bash -n scripts/build-app.sh scripts/install-kcdbar.sh scripts/install-app.sh` —
  passed.
- `git diff --check` — passed.
- No GitHub Actions run with Developer ID/notary secrets, Homebrew cask audit,
  or clean-Mac Gatekeeper first-launch verification was possible without those
  credentials and a notarized artifact.
