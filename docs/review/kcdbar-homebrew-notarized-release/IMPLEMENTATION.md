# KCDBar Homebrew releases for a free Apple developer account

## Current behavior

- `main` builds arm64 and Intel KCDBar bundles with ad-hoc signatures and
  verifies them using `codesign --verify --deep --strict`.
- The workflow publishes immutable, versioned DMGs to the public tap and updates
  the cask with the actual SHA-256 values.
- The cask uses Homebrew's structured `postflight_steps` hook to run
  `/usr/bin/xattr -dr com.apple.quarantine <appdir>/KCDBar.app` after install and
  upgrade, with `sudo: false`. The scope is exactly this app bundle.
- The cask and READMEs state that the app is not notarized, explain quarantine
  removal, and provide source-build commands. No system-wide Gatekeeper setting
  is changed.

## Validation

- Current cask loaded with `brew info --cask` and displayed the caveats.
- Clean install of cask version `0.1.0.12` succeeded. Recursive `xattr -lr
  /Applications/KCDBar.app` showed no `com.apple.quarantine` attribute; only
  `com.apple.provenance` remained.
- `codesign --verify --deep --strict /Applications/KCDBar.app` passed; the
  signature reports `Signature=adhoc`.
- Upgrade validation is pending the next main build, which will publish cask
  version `0.1.0.13`. Verify Homebrew upgrade reaches that version and the
  postflight removes quarantine again.
- A full Homebrew metadata refresh stalled; updating the KCDBar tap directly
  succeeded. Cask resolution and installation worked with auto-update disabled.

## Required secret

`HOMEBREW_TAP_GITHUB_TOKEN` is the only Actions secret. It is a fine-grained
GitHub token limited to `faw7an/homebrew-kcdbar` with Contents read/write
permission. No Apple credentials are needed.
