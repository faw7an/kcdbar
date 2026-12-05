# KCDBar versioned DMG releases

## Goal

Keep the existing private `main-latest` rolling release and architecture-aware
installer, and add versioned GitHub releases with a downloadable macOS DMG for
Apple Silicon and Intel Macs.

## Requirements

- Continue running Swift tests and packaging on native Apple Silicon and Intel
  macOS runners for every push to `main`.
- Also run that build matrix for version tags matching `v*`.
- Each architecture job must produce both its existing zip archive and a
  compressed DMG containing `KCDBar.app`.
- A push to `main` updates the private `main-latest` prerelease. A `v*` tag
  creates or updates a versioned, non-prerelease GitHub release with both
  architecture DMGs, the zip archives, and SHA-256 checksums.
- Document how an authenticated repository user downloads and opens a DMG.
  Do not imply that private release assets support anonymous `curl` or public
  Homebrew installation.
- Keep KCDBar a macOS-only client of the separately installed daemon. It
  supports Apple Silicon (`arm64`) and Intel (`x86_64`), not Windows or Linux.

## Acceptance

- Workflow syntax and shell commands validate locally where available.
- Existing `install-kcdbar.sh` continues to work from the rolling zip assets.
- Both versioned release assets are architecture-labeled and checksummed.
- Private access and the daemon dependency are clear in the README.
