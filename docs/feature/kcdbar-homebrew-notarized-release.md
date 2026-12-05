# Automatic Homebrew releases for KCDBar

Status: Implementation in progress; first notarized Homebrew publication requires Apple and GitHub credentials.

## Goal

On every push to `main`, test and build KCDBar for Apple Silicon and Intel,
Developer ID sign and notarize the app, publish immutable public release assets,
and update a public Homebrew cask to that build. Keep the source repository
public as authorized by the user and keep the daemon separately installed.

## Distribution boundary

- The user authorized making `faw7an/kcdbar` public on 2026-12-06.
- Publish a separate public tap repository, `faw7an/homebrew-kcdbar`, containing
  the KCDBar cask and public release assets. Users install with
  `brew install --cask faw7an/kcdbar/kcdbar`.
- Publish per-architecture DMGs at immutable release URLs in that tap repo.
  Generate cask version and SHA-256 values from those exact artifacts; do not
  use mutable URLs or `sha256 :no_check`.
- Keep the existing `main-latest` and version-tag releases if practical.
  Homebrew release assets are public.
- Document `brew upgrade --cask kcdbar`, the separate `kcd` daemon dependency,
  supported architectures, source privacy, and public binary distribution.

## Signing and notarization

Homebrew does not remove macOS quarantine or bypass Gatekeeper. Distribution
without the first-open warning requires a valid Apple Developer ID Application
signature and Apple notarization. Sign the app with hardened runtime and secure
timestamp, submit it to Apple's notary service, staple the ticket, then package
and verify the resulting app/DMG. Never remove the quarantine attribute as an
installation workaround.

Required private GitHub Actions secrets (names may be adjusted consistently in
workflow/docs):

- `APPLE_DEVELOPER_ID_P12_BASE64`
- `APPLE_DEVELOPER_ID_P12_PASSWORD`
- `APPLE_DEVELOPER_IDENTITY`
- `APPLE_TEAM_ID`
- `APPLE_NOTARY_KEY_ID`
- `APPLE_NOTARY_ISSUER_ID`
- `APPLE_NOTARY_PRIVATE_KEY_BASE64`
- `HOMEBREW_TAP_GITHUB_TOKEN` (contents write to the public tap repo)

The current `kcdbar` repository has no Actions secrets, and the available local
identity is Apple Development, not Developer ID Application. Do not publish an
unsigned or ad-hoc-signed cask as if it avoids Gatekeeper. Keep ordinary app
builds/releases working while the Homebrew cask publication is skipped until
all required credentials are configured.

## Implementation plan

1. Keep the now-public source repo and create the public
   `faw7an/homebrew-kcdbar` tap.
2. Add an optional release signing mode to `scripts/build-app.sh`; retain local
   ad-hoc signing when no release identity is set. Release mode must use the
   configured Developer ID identity and hardened runtime.
3. Update the `main` workflow to preflight required secrets, import the
   certificate into a temporary keychain, submit/notarize/staple the app, create
   per-architecture DMGs, and verify signature/notarization before upload.
4. After both architecture jobs pass, publish immutable versioned DMGs and
   checksums to the public tap repo. Generate and commit a cask with the exact
   asset URLs and hashes. Keep publish steps serialized to prevent an older run
   from moving the tap backwards; only the latest successful main commit may
   update the cask.
5. Add a deterministic Homebrew cask validation step, update README/install
   docs, and record manual first-install/upgrade verification for macOS.
6. Update the implementation report with actual Actions results and outstanding
   manual checks. Do not call the no-warning result complete until a clean Mac
   install verifies Developer ID identity and notarization.

## Acceptance

- A push to `main` that passes tests builds signed, notarized arm64 and x86_64
  apps and publishes immutable public DMGs with SHA-256 checksums.
- The public cask is updated only after both architecture artifacts pass
  validation; formula URLs/hashes match the uploaded files.
- `brew install --cask faw7an/kcdbar/kcdbar` installs the supported build, and
  `brew upgrade --cask kcdbar` moves it to the newest successful main build.
- The source repository and Homebrew assets are public.
- Native first-install Gatekeeper behavior is verified separately; do not
  claim that Homebrew alone suppresses Gatekeeper warnings.
