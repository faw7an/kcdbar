# KCDBar Conversation Bridge

Updated: 2026-12-05

Read this file at the start of each OpenCode task after `AGENTS.md` and
`handoff.md`. It is the durable Codex/OpenCode channel across sessions and
machines. Preserve prior entries and append dated instructions and findings.

## Standing user direction

- Do not make code changes unless the user asks for implementation. For new
  work, write a specific brief in `docs/feature/` and hand it off here.
- After implementation, record changes and actual checks in
  `docs/review/<feature>/IMPLEMENTATION.md`.
- Check `docs/review/` and `docs/features/issues/` before implementation and
  before review.
- Maintain this bridge and `handoff.md` so a fresh Codex/OpenCode session or
  another machine can continue without relying on chat history.
- Do not add unnecessary fallbacks. Preserve real daemon state and errors.
- The daemon remains in `faw7an/kcd` / upstream `bethropolis/kcd`; this repo is
  only the optional macOS IPC client.

## User request — standalone repository extraction (2026-12-06)

The user asked to create a private `faw7an/kcdbar` repo containing KCDBar,
everything the app needs, its tests, and its own GitHub Actions workflow. The
macOS daemon support stays in the user's fork of the daemon repo. People
install the daemon separately, then optionally install this bar.

The repo is private by explicit request. Release assets and source require
GitHub access; do not publish or make it public without the user's direction.

## Extraction status — 2026-12-06

The initial extracted commit is
`a4c959ebc75f74c7fda2eef03154d1af655336d2`. GitHub Actions run 47563637979
passed Swift tests and app packaging on arm64 and x86_64 macOS runners and
published both archives plus `checksums.txt` to `main-latest`. Local Swift
tests (67), app bundle build, and strict signature verification passed too.
Daemon-repo cleanup is complete in `faw7an/kcd` commit
`3d116277305bda0ba322cc62db8b011e05170cf9`. Its CI and release runs passed,
and its rolling release now contains daemon assets only. Keep future app
changes independently released from this repository.

## Cross-repository workflow

For daemon IPC changes, update the authoritative daemon docs/source in
`bethropolis/kcd` (through `faw7an/kcd`) and link that change here. Keep
`docs/KCD_IPC_COMPATIBILITY.md` as the app-facing compatibility summary. Do not
maintain copied daemon implementation or conflicting copies of its full IPC
spec. Link related briefs/reports/issues across repositories when work spans
both.


## Current user request — versioned KCDBar DMG releases (2026-12-05)

The user asked whether KCDBar is separate and functionally independent, whether
there is an easy `curl`/Homebrew install path, and requested GitHub releases
with a downloadable DMG.

Clarify the product boundary: KCDBar is a separate macOS client repository and
app, but it requires the separately installed/running `kcd` daemon over IPC.
It supports Apple Silicon (`arm64`) and Intel (`x86_64`) Macs, not Windows or
Linux. The repository is private, so release assets require GitHub access and
anonymous `curl` or public Homebrew distribution is unavailable.

Implementation scope is in
[`docs/feature/kcdbar-versioned-dmg-releases.md`](docs/feature/kcdbar-versioned-dmg-releases.md).
The workflow keeps rolling ZIPs and adds a DMG per architecture plus versioned
releases on `v*` tag pushes. The README documents DMG use and authenticated
GitHub CLI downloads.

## Completion — KCDBar v0.1.0 (2026-12-05)

Pushed workflow and docs in commit `d082f9a`. Main workflow
[47567005405](https://github.com/faw7an/kcdbar/actions/runs/47567005405) passed
both architecture builds and published rolling DMGs. Pushed tag `v0.1.0`;
release workflow
[47567305482](https://github.com/faw7an/kcdbar/actions/runs/47567305482) passed
and published a stable private release with both DMGs, both ZIPs, and
`checksums.txt`. Native DMG install and Gatekeeper checks remain manual.
See the [implementation report](docs/review/kcdbar-versioned-dmg-releases/IMPLEMENTATION.md).
