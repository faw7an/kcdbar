# KCDBar Handoff

Updated: 2026-12-11

## Current state

KCDBar was extracted from `faw7an/kcd` into this repository while
preserving the Swift package's subtree history. This repository owns the
SwiftUI/AppKit app, `KCDKit`, its fixtures/tests, app resources, app installer,
and KCDBar release workflow. The daemon and daemon-side macOS support remain in
`faw7an/kcd`, a fork of `bethropolis/kcd`.

KCDBar connects to a separately installed daemon through Unix-socket IPC. It
does not contain or install the daemon. See
[`docs/KCD_IPC_COMPATIBILITY.md`](docs/KCD_IPC_COMPATIBILITY.md).

## Read first

Read `AGENTS.md`, this handoff, then the latest dated entry in `bridge.md`.
`bridge.md` is the durable conversation bridge for Codex/OpenCode across
sessions and machines. Preserve prior notes and append dated updates. Check
`docs/review/` and `docs/features/issues/` before app work.

## Build and test

```sh
swift test -c release
./scripts/build-app.sh /tmp/KCDBar.app
codesign --verify --deep --strict /tmp/KCDBar.app
```

`scripts/install-kcdbar.sh` downloads the matching architecture asset from the
private `main-latest` release using authenticated `gh`, verifies SHA-256 and
the app signature, then installs and opens it. Native macOS UI, notifications,
permissions, and phone behavior still need device checks as documented in
`docs/MACOS_TESTING.md` and the individual issue/review files.

## Extraction status

- [x] App-only GitHub Actions workflow passed on arm64 and x86_64 and published
      private `main-latest` archives and checksums (run 47563637979).
- [x] Daemon-repo cleanup, README/support links, and daemon-only release
      workflow are committed to `faw7an/kcd` main; CI and release runs passed.
- [x] Both repositories include handoff/bridge instructions for clean
      cross-session and cross-machine continuation.

## Versioned DMG release — complete

The user requested easy macOS downloads through a DMG and asked whether KCDBar
is architecture-independent. It is macOS-only and supports Apple Silicon
(`arm64`) and Intel (`x86_64`); it is not a standalone daemon and needs the
separately installed `kcd` service.

The existing `.github/workflows/release.yml` builds both architectures and
publishes ZIPs plus checksums to private `main-latest`. Current work extends
the matrix artifacts with DMGs and adds versioned `v*` tag releases, keeping
the rolling ZIPs for `scripts/install-kcdbar.sh`. The README documents manual
DMG install and authenticated `gh release download`. As the repository is
private, anonymous `curl` or public Homebrew links cannot work.

Feature scope: [`docs/feature/kcdbar-versioned-dmg-releases.md`](docs/feature/kcdbar-versioned-dmg-releases.md).
The workflow is pushed. Main run
[47567005405](https://github.com/faw7an/kcdbar/actions/runs/47567005405) and
versioned release run
[47567305482](https://github.com/faw7an/kcdbar/actions/runs/47567305482) passed
on both architectures. The private [`v0.1.0` release](https://github.com/faw7an/kcdbar/releases/tag/v0.1.0)
contains arm64 and x86_64 DMGs, ZIPs, and checksums. The rolling `main-latest`
release contains the same asset types. See
[`docs/review/kcdbar-versioned-dmg-releases/IMPLEMENTATION.md`](docs/review/kcdbar-versioned-dmg-releases/IMPLEMENTATION.md).

The repository extraction is complete; see
[`docs/review/kcdbar-standalone-repository/IMPLEMENTATION.md`](docs/review/kcdbar-standalone-repository/IMPLEMENTATION.md).
Native UI/phone checks remain in the issue queue.

## Homebrew KCDBar releases for a free Apple developer account

The user wants Homebrew releases after each successful push to KCDBar `main`
and clarified they use a free Apple developer account. They approved ad-hoc
signed, non-notarized releases with a clear first-launch Gatekeeper caveat.
They also authorized making the source repository public. `faw7an/kcdbar` and the separate tap
[`faw7an/homebrew-kcdbar`](https://github.com/faw7an/homebrew-kcdbar) are public.
Scope is [`docs/feature/kcdbar-homebrew-notarized-release.md`](docs/feature/kcdbar-homebrew-notarized-release.md).

The release workflow publishes immutable arm64 and Intel DMGs and updates the
tap cask using real SHA-256 values. Only `HOMEBREW_TAP_GITHUB_TOKEN` is needed;
it needs Contents read/write access to `faw7an/homebrew-kcdbar`. Builds use the
existing ad-hoc signature and are not notarized. The user's newest request
authorizes the cask to recursively remove `com.apple.quarantine` from
`KCDBar.app` only, after clean installs and upgrades, without sudo or any
system-wide Gatekeeper change. Use `postflight_steps` with the supported `run`
operation. The cask caveat and READMEs must explain the app is not notarized,
the quarantine behavior, and source-build steps. Verify both install and
upgrade with `xattr -lr`; record anything that cannot be tested.

## Active OpenCode task — supplied KCDBar app icon

The user added artwork in `assets/` and requested a plan for replacing the
KCDBar bundle icon. Codex is planning only; OpenCode owns implementation. Read
[`docs/feature/kcdbar-user-supplied-app-icon.md`](docs/feature/kcdbar-user-supplied-app-icon.md),
issue 011, and the existing native app-icon review report before changing files.

The supplied SVG is only a wrapper around the exact PNG bytes; the 1254×1254
PNG is RGB with a baked checkerboard, not transparency. Prefer the PNG as the
raster source only after deriving a clean icon tile without changing the logo.
The current checkout already contains `Resources/AppIcon.icns`, its plist key,
and build-script copy step; older issue/report text claiming these are absent is
stale and must be reconciled during implementation.

## Existing app issues

App-focused issues and previous implementation reports were copied to this
repo. Review the latest entries before assigning work. Issue 006 concerns SFTP
and spans the daemon and bar; daemon-side ownership remains in `faw7an/kcd`.

## Supplied app icon — implemented

`Resources/AppIcon.icns` now contains the new artwork derived from
`assets/kcd logo 1.png`; the checkerboard canvas and dark card were removed, and
the blue logo is kept on a transparent background. `CFBundleIconFile` and the
`build-app.sh` copy step were already correct.

See `docs/review/kcdbar-user-supplied-app-icon/IMPLEMENTATION.md`. Native
Finder/Dock and notification-identity verification remains. The unrelated
Homebrew/notarized-release working-tree edits were not included in the icon
commit.

## Current OpenCode task — blank native notification identity icon

The user supplied a screenshot where the left identity tile in a WhatsApp
Business macOS banner remains blank. The KCDBar bundle icon is already
packaged, and the latest `main` build succeeded for arm64 and Intel; Homebrew
release 0.1.0.15 was published. The updated brief
[`docs/feature/kcdbar-native-notification-app-icon.md`](docs/feature/kcdbar-native-notification-app-icon.md)
asks OpenCode to inspect the exact installed/running bundle and fix only a
proven packaging or icon-resolution problem, then verify a fresh notification
on macOS. macOS owns that leading slot and should display KCDBar's own app
icon; a remote source icon is a separate attachment. Communication Notifications
are not a general forwarded-notification workaround and are out of scope.
Issue 011 remains open pending native verification.

The user's local rebuild still shows a blank banner tile. The tested
`~/Applications/KCDBar.app` is bundle version 48 and is the active process; its
signature verifies, `Assets.car` contains all AppIcon sizes, and LaunchServices
recognizes `iconName: AppIcon` for the exact bundle. There are also duplicate
LaunchServices registrations for the same bundle ID under Trash,
AppTranslocation, and a mounted DMG. See the latest bridge entry and updated
feature brief. OpenCode should diagnose Notification Center's icon association
and duplicate identity records before proposing a targeted fix. Avoid global
cache/database clearing or removing unrelated app copies.

## Native identity icon — artifact and version refresh

The published `main-latest` ZIP from `4d8d9fc` was inspected and already
contains the correct `AppIcon.icns` and plist reference, so the blank leading
tile is not a missing resource. Builds now inject a unique
`CFBundleVersion` per run to avoid stale LaunchServices/Notification Center
identity caching; CI validates the plist and `iconutil` output, and the launch
log reports version/build and icon decode.

Native verification remains. See issue 011 and
`docs/review/kcdbar-native-notification-app-icon/IMPLEMENTATION.md`.

### macOS 26 asset catalog

`Resources/Assets.xcassets/AppIcon.appiconset` was added and `build-app.sh`
compiles it with `actool` into `Assets.car`, setting
`CFBundleIconName=AppIcon`. The legacy ICNS remains. CI requires both the
catalog and name; `install-app.sh` re-registers the bundle. Native verification
remains, and a local build without Xcode/`actool` falls back to ICNS only.

### Squircle jail and full-bleed icon

The v48 bundle had every icon resource and registration the earlier fixes
added, yet the notification tile was blank. Root cause is macOS 26's squircle
jail: the icon was the free-form logo on transparency, which Tahoe shrinks onto
a gray tile. The icon was regenerated with a full-bleed dark-navy background
behind the supplied logo; appiconset PNGs are opaque squares (Tahoe masks
them), ICNS keeps a rounded full-canvas card.

Five stale v1 LaunchServices records also exist (mounted DMG, AppTranslocation,
`~`, another copy). Default resolution is still correct, so treat those as a
secondary cleanup if the new build still shows the old tile.

Native verification remains: rebuild/install, confirm Finder/Quick Look, then a
fresh notification. See issue 011 and the native-icon implementation report.

The initial push of the icon changes (`7206ef5`) passed Swift tests but its
arm64 packaging job failed: `actool` overwrote the full legacy ICNS with a
reduced ICNS before CI's 512×512@2x assertion. `scripts/build-app.sh` now
restores the full ICNS after compiling `Assets.car`. A local package build
passed the exact release assertions for signature, build/version, 512×512 ICNS,
Assets.car, and `CFBundleIconName`. Push the fix and wait for Actions/Homebrew
success before installing the latest release. The native notification icon
still needs user verification.

Update: Homebrew 0.1.0.17 is now installed and the user confirms the banner
tile remains blank. The Mac is macOS 27.2.1 (26B131); the active process is
`/Applications/KCDBar.app` build 17. Signature verification, icon files, ten
asset-catalog renditions, LaunchServices registration, and `NSWorkspace` icon
lookup all succeed. `NSWorkspace.urlForApplication` selects
`/Applications/KCDBar.app`, and the usernoted app table contains the KCDBar
bundle identifier. Thus the full-bleed icon change did not resolve the issue;
“squircle jail” is not a confirmed root cause. Read the latest bridge and issue
011, and investigate Notification Center's app-specific registration on
macOS 27.2.1. Do not reset shared databases or global services.

### Dark icon style and dark appearance variants

The cause of the blank notification tile is now the macOS **Dark** icon style:
with only default app-icon images, the system auto-segments the flat navy
bitmap and the synthesized dark variant reads as blank. Explicit dark-appearance
PNGs were added to `AppIcon.appiconset` (16–1024, `luminosity`/`dark`), keeping
the logo and lifting the navy slightly.

Native verification remains: with Dark style selected, install a build whose
`Assets.car` includes the dark renditions, then post a fresh notification. If
still blank, test once with Default style to separate the appearance pipeline
from Notification Center's identity record.

### Isolation harness

Icon-side changes did not fix the blank tile. `scripts/notif-repro.sh` builds a
minimal accessory app that posts variants A–E with KCDBar's icon assets, to
separate macOS 27 accessory/ad-hoc behaviour from KCDBar's notification content
(attachment, subtitle, thread, reply action) and the old bundle-ID identity.

The script prints the source build and `Assets.car` AppIcon count;
`KCD_REPRO_SOURCE` selects a bundle. `build-app.sh` now surfaces `actool`
errors. Native repro results are pending; issue 011 stays open.

### Diagnostic report and stale-record cleanup

`scripts/diagnose-notification-icon.sh` prints a complete read-only report
(bundle, icon keys, `Assets.car` renditions/appearances, LaunchServices,
usernoted, ncprefs, daemons, icon style, logs). `scripts/clean-stale-kcdbar.sh`
lists and, with confirmation, deregisters only stale KCDBar LaunchServices
paths before re-registering the installed app; no files are deleted.

Manual repro variants A–E and the diagnostic report are the next step.

### In-app diagnostic variant switch

`open -n /Applications/KCDBar.app --args --notif-test <variant>` posts one
notification through the real bundle ID with a controlled shape (`default`,
`plain`, `no-attachment`, `no-thread`, `no-subtitle`, `no-reply`). Diagnostic
only; inert unless the flag is passed.

### Bundle identifier migration

The repro proved the stale identity was the cause. `CFBundleIdentifier` is now
`io.github.bethropolis.kcd.KCDBar.v2` (from `...KCDBar`). Notification
permission is requested again; preferences and launch-at-login reset. The old
usernoted row and old app copies remain but are unused; no database was edited.
Native retest: install, allow, post, confirm the leading tile.

### Resolved — 2026-12-07

Build 56 with `CFBundleIdentifier = io.github.bethropolis.kcd.KCDBar.v2` is
natively verified: the notification's leading identity tile shows the KCDBar
logo. The old bundle-ID notification identity was the cause; issue 011 is
resolved. Diagnostic scripts and the inert `--notif-test` switch remain for
future notification debugging.

### Diagnostic scaffolding removed

The in-app `--notif-test` switch and its diagnostic notification methods were
removed now that issue 011 is verified. `scripts/notif-repro*`,
`diagnose-notification-icon.sh`, and `clean-stale-kcdbar.sh` remain as
developer-only tools outside the app bundle. Normal notification delivery is
unchanged.

## Implemented — bug hunt and smooth media-device paging (2026-12-11)

OpenCode implemented Track A (smooth paging) plus the confirmed bug-hunt
fixes, after the user confirmed the BH-02 model: **active device = selected
media device, falling back to first connected**, used for quick actions,
Send File, the menu-bar drop target, and panel notifications.

- Track A: pure `KCDMediaPagingGesture` (KCDKit) + single-owner
  `MediaPagerScrollView`, stable-identity neighbour rendering, constant
  header height, momentum-filtered volume, cached artwork. Resolves BH-01,
  05, 06, 13, 16, 23. Report:
  [`docs/review/kcdbar-smooth-media-device-paging/IMPLEMENTATION.md`](docs/review/kcdbar-smooth-media-device-paging/IMPLEMENTATION.md).
- Track B: BH-02 active device, BH-03 stuck-transfer recovery (extracted
  `KCDActiveTransferState` + watchdog/interruption fail), BH-04 media queue
  separated from device-action busy, BH-07 panel re-entry guard, BH-08
  disconnect clears media, BH-09 IPC socket-path generation guard, BH-10
  status-item button action (VoiceOver/keyboard), BH-12 silent re-posts for
  unchanged notifications, BH-15 sniffed attachment type, BH-18 unbounded
  watch buffer, BH-19 NDJSON line cap, BH-20 discovery-toggle guard/reset,
  BH-24 playing-state consistency, BH-26 media-watch restart on socket-path
  change, BH-27 banner tap opens panel, BH-28 screenshot permission wording.
  Partial: BH-14 (orphan prune only), BH-17 (24 h temp sweep), BH-21
  (bundle clientVersion only), BH-22 (formatter cache + pager choices).
  Not fixed: BH-25 (snake-case dict keys, harmless today), BH-29 (socket
  path env, needs daemon-side verify). Report:
  [`docs/review/kcdbar-bughunt/IMPLEMENTATION.md`](docs/review/kcdbar-bughunt/IMPLEMENTATION.md).

Checks on this Mac: `swift test -c release` → 89 tests/12 suites pass (67
pre-existing + 22 new); `./scripts/build-app.sh /tmp/KCDBar.app` builds;
`codesign --verify --deep --strict` passes; `git diff --check` passes.
**Not yet done:** the native two-device paging checklist and phone-session
retests for BH-03/04/10/12/27 — issue 004 stays open pending those. Work is
committed and pushed on branch `fix/smooth-media-paging` (tracking
`origin/fix/smooth-media-paging`); see the Git & Remote State section in the
latest `bridge.md` entry.

## Implemented — target-device picker (2026-12-13, uncommitted)

User said "go" on the 2026-12-13 bridge plan. Implemented on
`fix/smooth-media-paging` (uncommitted on top of the pushed paging branch;
nothing staged/committed/pushed):

- KCDKit `targetDevice(in:selectedID:)` (selected paired+connected → it, else
  first connected; media eligibility no longer gates the target);
  `activeDevice` kept as a thin wrapper. New `clipboardPush` result decoding
  tolerant of old daemons (absent data → text).
- Persisted `selectedTargetDeviceID` (preference `targetDeviceID`, never
  cleared on disconnect) owned by the app model; PanelView binds to it and
  keeps no selection state. Picker in the Quick Actions header (hidden with
  ≤1 paired device); all feedback names the captured device; menu-bar drop
  tooltip dynamic. Report:
  [`docs/review/kcdbar-target-device-picker/IMPLEMENTATION.md`](docs/review/kcdbar-target-device-picker/IMPLEMENTATION.md).
- Daemon companion in `../kcd` (branch `dev`, also uncommitted): by-name/
  by-prefix CLI resolution + TTY picker, recipient-named CLI output, additive
  `deviceId`/`deviceName` on `clipboard_push` (text now returns data too).

Checks (primary re-run): Swift 99 tests/13 suites pass; app build +
`codesign --verify --deep --strict` pass; Go `-race` cmd/ipc/client pass,
daemon clipboard tests 4/4, vet/gofmt/golangci-lint clean, `CGO_ENABLED=0`
build ok. **Not done:** the native two-phone checklist in
`docs/MACOS_TESTING.md` — run it with two phones, then commit only on user
confirmation. See the 2026-12-13 entry in `bridge.md`.
