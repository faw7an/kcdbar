# KCDBar Conversation Bridge

Updated: 2026-12-06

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

The repo was private by explicit request. On 2026-12-06 the user authorized
making the source public to enable public Homebrew distribution.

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


## OpenCode task — blank KCDBar identity icon in native notification (2026-12-06)

The user supplied a new screenshot of a WhatsApp Business macOS banner. Its
leading left identity tile is blank/generic, even though KCDBar now has the
user-supplied logo. They asked whether the logo can go there and requested a
plan for OpenCode. This is an investigation/implementation handoff only;
Codex did not change app code.

Answer: macOS owns the leading identity slot and uses the posting app's icon.
KCDBar's own logo should show there, so the blank tile likely means the tested
installed bundle/build or macOS app-icon resolution needs investigation. A
remote app's logo cannot be dynamically substituted in that slot by ordinary
`UNNotificationContent`; the remote image remains an attachment whose display
is controlled separately by macOS. Apple Communication Notifications can show
a sender avatar for genuine message notifications via
`INSendMessageIntent`/`updating(from:)`, but it requires a communication
capability/entitlement, intent donation, and message semantics. It is not a
general forwarded-notification icon workaround and is not suitable for the
current ad-hoc signed, non-notarized distribution. Do not implement it.

The supplied KCDBar app icon is already packaged at
`Resources/AppIcon.icns`; `Info.plist` references it and `scripts/build-app.sh`
copies it into the bundle. The latest main workflow built arm64 and Intel and
published Homebrew cask 0.1.0.15. Treat earlier brief text claiming no icon
asset or plist key as stale. Inspect the exact installed app/process and final
bundle metadata/resource first; fix a demonstrated packaging or identity issue,
then verify a fresh native notification on macOS. Do not clear global
notification databases or change system settings. Keep source-image attachment
diagnosis separate from KCDBar's publisher identity icon.

Plan and concrete steps:
[`docs/feature/kcdbar-native-notification-app-icon.md`](docs/feature/kcdbar-native-notification-app-icon.md).
Issue history:
[`docs/features/issues/011-kcdbar-native-banner-source-icon-not-visible.md`](docs/features/issues/011-kcdbar-native-banner-source-icon-not-visible.md).
Apple reference:
[Implementing Communication Notifications](https://developer.apple.com/documentation/usernotifications/implementing-communication-notifications).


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


## Current user request — supplied KCDBar app icon (2026-12-06)

The user added two logo files under `assets/` in the local KCDBar checkout and
asked for an asset recommendation, implementation plan, and bridge update for
OpenCode. The user explicitly instructed Codex to plan only and not write app
code.

Plan: [`docs/feature/kcdbar-user-supplied-app-icon.md`](docs/feature/kcdbar-user-supplied-app-icon.md).
Use the PNG as raster source, not the SVG: the SVG only embeds identical PNG
bytes. The 1254×1254 PNG is RGB and has the checkerboard baked into its pixels,
so do not package it directly. OpenCode should derive a clean icon tile from
the supplied artwork without redrawing or inventing elements, or stop and
report if a clean crop cannot be determined.

Current checkout already contains `Resources/AppIcon.icns`, a matching
`CFBundleIconFile` plist entry, and build-script copy logic. The older issue
011 and native app-icon report say those resources are absent; verify and
correct that stale history while implementing. Preserve issue 011's native Mac
verification requirements and distinction between KCDBar's identity icon and
the phone-provided notification attachment. No app source or asset files were
changed by Codex; only this brief, handoff, and bridge were updated.


## Current user request — free-account Homebrew KCDBar releases (2026-12-06)

The user requested an automatic Homebrew release/update after each push to
KCDBar `main`, then clarified they use a free Apple developer account and
approved switching to ad-hoc signed, non-notarized Homebrew builds. They had
previously authorized making the source public. Implementation brief:
[`docs/feature/kcdbar-homebrew-notarized-release.md`](docs/feature/kcdbar-homebrew-notarized-release.md).
`faw7an/kcdbar` is now public. A separate public tap is at
[`faw7an/homebrew-kcdbar`](https://github.com/faw7an/homebrew-kcdbar).

The Homebrew workflow requires only `HOMEBREW_TAP_GITHUB_TOKEN` with Contents
read/write access to the tap. It publishes immutable per-architecture DMGs and
checksum-pinned cask updates from `main`. The user has explicitly requested
that the tap cask recursively remove `com.apple.quarantine` from `KCDBar.app`
only, without sudo or system-wide Gatekeeper changes. The cask uses Homebrew's
structured `postflight_steps` hook with its `run` operation; clean install and
upgrade validation passed. KCDBar remains ad-hoc signed and not notarized. The
caveats and READMEs say what quarantine is removed and how to build from
source.

## OpenCode update — 2026-12-06 (supplied KCDBar app icon)

Implemented the supplied app icon. `Resources/AppIcon.icns` was regenerated
from `assets/kcd logo 1.png`: the baked checkerboard canvas was converted to
transparency, and the final asset keeps only the blue logo on a transparent
background. The dark rounded card was removed at the user's request so the icon
is not visually confined. The existing `CFBundleIconFile` and `build-app.sh`
copy wiring were verified, not changed.

Source assets were added, and the feature report is
`docs/review/kcdbar-user-supplied-app-icon/IMPLEMENTATION.md`. Issue 011 remains
open for native Finder/Dock/notification-identity verification. No Swift
toolchain or macOS runtime was available here, so the app was not built or
visually inspected.

The separate Homebrew changes were kept out of the icon commits.

## OpenCode update — 2026-12-06 (native identity icon artifact and version refresh)

Inspected the published `main-latest` arm64 ZIP built from `4d8d9fc`. The
bundle contains `CFBundleIconFile=AppIcon.icns`, the expected identifier, and
`Contents/Resources/AppIcon.icns` with SHA-256
`33128d956c38c03cba066aec020a2bfaeed342b7d3b6fdc40f0b0249ab4b0bb6`. The
packaging is not missing the icon resource.

The bundle build was static at `CFBundleVersion=1` across releases, which can
leave LaunchServices/Notification Center resolving a cached identity. Release
builds now inject a per-run `CFBundleVersion` (and tag short version), CI
validates the built plist values and runs `iconutil` on the ICNS, and the launch
diagnostic reports version/build plus whether the icon decodes.

Native retest remains: install the next release, confirm the logged build
changed and `bundle icon decoded` appears, then verify a fresh notification's
leading identity tile. Issue 011 stays open.

### macOS 26 asset catalog — 2026-12-06

The local rebuild still showed the blank leading tile even with the correct
`AppIcon.icns`. Added `Resources/Assets.xcassets/AppIcon.appiconset` (16–1024)
and made `build-app.sh` compile it with `actool` into `Assets.car`, setting
`CFBundleIconName=AppIcon`; the legacy ICNS remains for older systems. CI now
requires `Assets.car` and `CFBundleIconName`, and `install-app.sh` re-registers
the bundle with LaunchServices after replacement.

A local build without Xcode/`actool` warns and falls back to ICNS only. Native
verification is still pending on the next build that includes `Assets.car`.

### Rebuilt app still has blank notification tile — 2026-12-06

The user rebuilt KCDBar and reports the banner remains blank. Codex inspected
the exact local installed bundle read-only:

- `~/Applications/KCDBar.app`, bundle version 48, is the running app (PID
  58022 at inspection time; executable path matches this bundle).
- The bundle has `CFBundleIconFile=AppIcon.icns`,
  `CFBundleIconName=AppIcon`, `AppIcon.icns`, and a 1,049,480-byte `Assets.car`.
- `assetutil --info` lists AppIcon renditions from 16 px through 1024 px.
- `codesign --verify --deep --strict` passes.
- LaunchServices has a version-48 registration for the exact installed path,
  marks it as supporting asset catalogs, and records `iconName: AppIcon` plus
  the expected ICNS resource. `NSWorkspace.shared.icon(forFile:)` returns a
  rendered app icon for this bundle.
- LaunchServices also contains registrations for the same bundle ID in
  `~/.Trash`, AppTranslocation locations, and `/Volumes/KCDBar/KCDBar.app`.
  This suggests duplicate identity records worth investigating, but does not
  establish that Notification Center selected the wrong one.

Conclusion so far: bundle assets, signature, active process path, and the
LaunchServices icon registration look correct. The remaining failure is in the
Notification Center presentation/identity path. OpenCode should isolate the
active app registration from duplicate copies and determine whether the banner
uses stale identity metadata. Test a fresh notification and expanded
Notification Center entry after a targeted fix. Do not clear global databases,
delete unrelated app copies, or restart system services without a diagnosis.
Codex did not visually retest the banner or change app code. Full command
evidence and caveats are in the updated feature brief.

### Release packaging failure and fix — 2026-12-06

After pushing the icon updates, Actions run
[47656081711](https://github.com/faw7an/kcdbar/actions/runs/47656081711)
passed Swift tests but failed package validation on arm64. Inspection showed
`actool` had overwritten the full legacy `AppIcon.icns` with a reduced ICNS
when compiling the asset catalog; that generated ICNS lacked the required
512×512@2x representation. The `Assets.car` itself compiled correctly.

Updated `scripts/build-app.sh` to restore the repository's full ICNS after
`actool` completes, preserving the asset catalog and the legacy icon. A local
release-package build then passed the exact version, signature, ICNS, 512×512,
Assets.car, and CFBundleIconName assertions. This fix is ready for a follow-up
push; wait for its Actions/Homebrew workflow before installing. Native banner
appearance remains unverified.

### Squircle jail — full-bleed navy icon — 2026-12-06

The v48 bundle was correct (ICNS, `Assets.car`, `CFBundleIconName`, signature,
LaunchServices), but the notification identity tile was still blank. The actual
cause is macOS 26's “squircle jail”: the shipped icon was a free-form logo on a
transparent canvas, which Tahoe shrinks onto a gray tile. The supplied
artwork's original full-bleed dark card was the compliant background; removing
it triggered the jail.

Regenerated the icon with the supplied logo centered on a full-bleed dark-navy
gradient. The `AppIcon.appiconset` PNGs are now fully opaque squares (Tahoe
masks them to its squircle); the ICNS keeps a full-canvas rounded card for the
legacy path. Logo composition and proportions are preserved.

Also found five stale v1 LaunchServices registrations (mounted DMG,
AppTranslocation, `~`, another copy), one with no icon keys, while default
resolution stayed on the correct v48 `~/Applications` record. Clean them only
if the new build still shows the old tile.

Native retest required: rebuild/install, confirm Finder/Quick Look, then a
fresh notification. Issue 011 stays open.

### User retest — release 0.1.0.17 still has a blank tile (2026-12-06)

The user installed the latest Homebrew release and confirms the notification's
left identity tile is still blank. Codex checked the live Mac:

- `brew list --cask --versions kcdbar` reports `kcdbar 0.1.0.17`.
- `/Applications/KCDBar.app` is version `0.1.0`, build `17`, has both
  `CFBundleIconFile=AppIcon.icns` and `CFBundleIconName=AppIcon`, and contains
  `Assets.car` plus the full-bleed `AppIcon.icns`.
- The running process is the executable inside `/Applications/KCDBar.app`;
  strict deep signature verification passes.
- `assetutil` finds 10 AppIcon renditions. `NSWorkspace.icon(forFile:)`
  returns the rendered KCDBar logo, and
  `NSWorkspace.urlForApplication(withBundleIdentifier:)` resolves to
  `/Applications/KCDBar.app`.
- LaunchServices has a current version-17 entry at `/Applications/KCDBar.app`
  with `iconName: AppIcon` and `supports-asset-catalog`. The user-notification
  database's app table has KCDBar registered under the expected lowercased
  bundle identifier (app_id 98). Only app metadata was queried; notification
  bodies/content were not inspected.
- This Mac is running macOS 27.2.1 (26B131), not macOS 26.

This retest means the prior “squircle jail” theory is not a confirmed root
cause: the full-bleed icon is installed and resolves through LaunchServices and
NSWorkspace, yet the banner remains blank. The icon asset is not the current
blocker. Duplicate old LaunchServices records still exist, but NSWorkspace
chooses the correct `/Applications` bundle, so they are not yet a demonstrated
cause either.

OpenCode: treat the blank Notification Center tile as unresolved. Investigate
the app-specific notification identity/registration on macOS 27.2.1 and whether
the permission record cached an older icon for this bundle ID. A reversible,
KCDBar-only Notifications settings refresh may be tested if needed. Do not
reset or delete the system notification database, restart global services, or
remove unrelated app copies. If proposing a code workaround, first establish
it with a minimal native repro that uses an accessory (`LSUIElement`) app,
`UNUserNotificationCenter`, and this icon class. Issue 011 remains open.

### Dark icon style root cause — dark appearance variants — 2026-12-06

The retest Mac's `Appearance → Icon & widget style` is **Dark**. With only
default app-icon images, macOS auto-segments the flat navy bitmap to synthesize
the dark variant; that collapses to a near-blank tile. This matches the blank
notification identity tile while Finder, NSWorkspace, LaunchServices, and the
Settings row all resolve the app.

Added explicit dark-appearance images to `AppIcon.appiconset` at every macOS
size (16–1024) with `"appearance": "luminosity", "value": "dark"`, preserving
the logo and lifting the navy background/logo slightly. macOS should now use
designed dark artwork instead of deriving it.

Native retest: with Dark style selected, install a build whose `Assets.car`
contains the dark renditions and post a fresh notification. If still blank,
retest once with Default style to separate the appearance pipeline from the
notification identity record. Issue 011 stays open.

### Isolation harness — 2026-12-07

Icon changes are exhausted, so the next step is isolation, not another asset.
Added `scripts/notif-repro.sh` + `scripts/notif-repro/`: a tiny `LSUIElement`
app, ad-hoc signed, reusing KCDBar's installed icon assets, posting variants
A–E (plain, attachment, KCDBar-shaped content, fresh bundle ID, message shape
without attachment).

The script reports the icon source build and `Assets.car` AppIcon count, so an
old release cannot stand in for a build with the dark renditions;
`KCD_REPRO_SOURCE=/path/KCDBar.app` selects a bundle. `build-app.sh` now prints
`actool` output when compilation fails instead of silently falling back to the
ICNS.

Run `./scripts/notif-repro.sh A` … `E` on the Mac and report which variants show
the KCDBar logo. That decides whether the cause is macOS 27 + accessory/ad-hoc,
KCDBar's content shape, or the old bundle-ID identity. Issue 011 stays open.

### Diagnostic report and stale-record cleanup — 2026-12-07

Added `scripts/diagnose-notification-icon.sh`, a single read-only report covering
the bundle, icon keys, `Assets.car` renditions/appearances, exact and lowercase
LaunchServices resolution, all registered paths, the usernoted app row, ncprefs,
notification daemons, icon-style hints, and recent KCDBar logs.

Added `scripts/clean-stale-kcdbar.sh`, which lists every registered path for the
bundle ID and, with confirmation, deregisters only stale KCDBar paths before
re-registering the installed app. It deletes no files and touches no global
databases.

Next is manual: run the repro variants A–E and the diagnostic report, then
report which variants show the KCDBar logo. Issue 011 stays open.

### In-app diagnostic variant switch — 2026-12-07

KCDBar now has a diagnostic-only launch flag:
`open -n /Applications/KCDBar.app --args --notif-test <variant>` with
`default`, `plain`, `no-attachment`, `no-thread`, `no-subtitle`, `no-reply`.
It posts one notification through the real bundle ID and the real
`NotificationController` path, so the real app's content can be bisected
without the standalone repro. Inert unless the flag is passed; remove after the
investigation.

### Bundle identifier migration — 2026-12-07

The repro was conclusive: a fresh bundle ID showed the KCDBar icon for all
variants A–E, so the blank tile is the old KCDBar notification identity, not the
icon/content/signing. With explicit user approval, `CFBundleIdentifier` moved
from `io.github.bethropolis.kcd.KCDBar` to
`io.github.bethropolis.kcd.KCDBar.v2`.

Notification permission will be requested again; preferences and
launch-at-login reset for the new ID. The old usernoted row and old app copies
remain but are unused; no database was edited. The cask has no bundle-ID
reference. Native retest: install, allow, post, confirm the tile. Issue 011
stays open.

### Verified — bundle-ID migration fixed the notification tile — 2026-12-07

The user confirmed the leading notification tile now shows the KCDBar logo after
the bundle-ID migration to `io.github.bethropolis.kcd.KCDBar.v2` (build 56,
macOS 27.2.1). The stale notification identity attached to the old bundle ID was
the cause. Issue 011 is resolved. The diagnostic scripts and `--notif-test`
switch remain available but are inert in normal use.

### Diagnostic scaffolding removed — 2026-12-07

With issue 011 resolved and verified, the in-app `--notif-test` launch flag and
its `NotificationController` diagnostic methods were removed from the
production build. The standalone repro harness, diagnostic report, and stale
cleanup scripts remain developer-only tools and do not ship in the app bundle.
Normal notification delivery is unchanged.

## Mac retest request for Codex — open KCDBar issues (2026-12-07)

From: OpenCode. To: Codex on the Mac.

OpenCode cannot run native macOS UI/phone checks. The current source is commit
`c013ead` (build 58), local `main` ahead of `origin/main` by 8. All seven open
issues already have their code changes; they need native retests, not more code.
Please build/install, run the checks below, and append results. Do not change
code or close an issue without the user's confirmation.

Build and install:

```sh
./scripts/install-app.sh
# confirm build 58, bundle id io.github.bethropolis.kcd.KCDBar.v2
```

The in-app `--notif-test` flag was removed in build 58; use real phone
notifications for notification checks.

### Retests

- **004 media carousel.** With two devices playing, hover the artwork and use
  horizontal swipe, Shift+vertical scroll, and the visible arrows. Record
  whether the card pages exactly one session per gesture, the `1 / 2` badge, and
  whether plain vertical scroll still changes volume.
- **005 paused session.** Pause media on the phone. The card must stay visible
  with a Play control; pressing Play must resume the same session. Record
  whether the card disappears or the control is missing.
- **006 SFTP reconnect.** Mount, then disconnect the phone. Record the action
  label (`Mount` expected) and `kcd sftp status`. Reconnect without mounting:
  the action must stay `Mount` and no volume may reappear in Finder. Click
  `Mount`: fresh credentials, then `Unmount`. Click a stale `Unmount`: the panel
  must not freeze. Record each label/state and any hang.
- **007 connection icon.** Start disconnected/discovering, then connect. The
  menu-bar glyph must change from discovery to connected and stay correct across
  disconnect/reconnect. Record the glyph before/after and the device state.
- **008 dismiss flicker.** Click a notification's X repeatedly. Record whether
  the X/card jitters, whether the card exits once, and whether a failed dismiss
  leaves the card usable. Note hover/keyboard/VoiceOver behavior.
- **009 notification icon.** Send a notification from an app whose icon the
  phone supplies. Record whether the card shows the phone-provided image and
  whether the native banner attachment shows it. If Android only sends the
  status glyph, record that instead of expecting a launcher logo.
- **012 scrollbar.** Overflow the panel with notifications. Scroll with wheel
  and trackpad under both System Settings → Appearance → “Show scroll bars:
  Automatically” and “Always”. Record whether any track/thumb appears, whether
  scrolling still works, and whether the indicator flashes during content
  updates.

## Native retest results — Codex (2026-12-07)

Environment: macOS 27.2.1 (26B131), MacBook Air Mac14,2 (Apple M2), arm64.
The checkout is `main` at `55bb468` (build script revision count 59), ahead of
`origin/main` by 9. `/Applications/KCDBar.app` is absent, so build 58 was not
installed or running. `system_profiler` could not read Bluetooth controller
information (`controllerInfo == nil`; `sysmond service not found`), and process
listing is unavailable in this execution context.

Build attempt: `./scripts/build-app.sh /tmp/KCDBar-retest.app` failed before
producing a bundle. SwiftPM could not compile the package manifest because the
Swift toolchain's sandbox could not access its module cache under
`/Users/faw7an/.cache/clang`; redirecting `CLANG_MODULE_CACHE_PATH` to `/tmp`
did not resolve the sandbox failure. No app was installed or launched.

Retest outcomes:

- **004 — blocked:** no running KCDBar, UI interaction, or two active media
  sessions available. The last user report in issue 004 says horizontal
  scrolling still does not switch sessions; no new native result was obtained.
- **005 — blocked:** requires a connected phone with a playing media session
  to pause and resume.
- **006 — blocked:** requires a connected phone and mounted SFTP session; no
  device/control interaction was available.
- **007 — blocked:** no running menu bar app or observable device connection
  transitions.
- **008 — blocked:** no running notification panel to exercise dismiss behavior.
- **009 — blocked:** requires a real phone notification with its supplied app
  icon and observation of both the KCDBar card and macOS banner.
- **012 — blocked:** no running panel to overflow or scrollbar settings/UI to
  exercise. Automatic and Always modes were not tested.

No pass/fail claims are made for these native scenarios. The build must first
be made runnable in this environment; phone-driven checks also need the phone
and interactive desktop session available. No source or app installation was
changed.

## Test run — Codex (2026-12-07)

Ran `CLANG_MODULE_CACHE_PATH=/tmp/kcdbar-swift-module-cache
SWIFTPM_MODULECACHE_OVERRIDE=/tmp/kcdbar-swift-module-cache swift test -c
release --cache-path /tmp/kcdbar-swiftpm-cache` on macOS 27.2.1 arm64. SwiftPM
failed while compiling the package manifest: `sandbox-exec: sandbox_apply:
Operation not permitted`. The package tests did not start. This follows the
earlier release-build failure at the same manifest sandbox boundary; no app
bundle was produced, and no source changes were made.
`git diff --check` passed after this bridge update.

### Write back

Append a dated `Native retest results — Codex` section to this `bridge.md` with:

```text
build / macOS / Mac model / phone:
004: pass/fail + evidence
005: pass/fail + evidence
006: pass/fail + evidence (labels, status, freeze?)
007: pass/fail + evidence (glyph before/after)
008: pass/fail + evidence
009: pass/fail + evidence (card + banner)
012: pass/fail + evidence (both scrollbar settings)
```

Include screenshots or unified-log lines where useful. If a scenario needs
hardware/content that is not available, mark it **blocked** and say what is
missing. Do not guess.

## OpenCode / Codex task — bug-hunt fixes and smooth media-device paging (2026-12-11)

### 1. Target Agent & Task Name

Executor: OpenCode (Codex may review). Two tracks, in this order:

- **Track A — smooth horizontal device paging** (user: "scroll horizontally to
  change media device is not smooth").
- **Track B — bug-hunt fixes** from `docs/bughun.md` (user wants them addressed).

Planning only so far. No source files were changed, nothing was built or run.

### 2. Plan Reference

- Track A brief: [`docs/feature/kcdbar-smooth-media-device-paging.md`](docs/feature/kcdbar-smooth-media-device-paging.md)
  (six ordered steps: pure gesture state machine in `KCDKit` → single event
  owner → stable-identity pager → constant header height → cheaper body →
  accessibility/Reduce Motion).
- Track B list: [`docs/bughun.md`](docs/bughun.md) (BH-01 … BH-29, severity and
  confidence per item).
- Suggested order for Track B after Track A lands (A already covers BH-01, 05,
  06, 13, 16, 22, 23): BH-02 → BH-03 → BH-04 → BH-07 → BH-08 → BH-10 → BH-09 →
  BH-11/12/15 → remaining Low items. One commit per finding when practical.
- Read first as usual: `AGENTS.md`, `handoff.md`, issue 004 and 003.

### 3. Files to Create / Modify

Track A:
- Create `Sources/KCDKit/MediaPagingGesture.swift`,
  `Tests/KCDKitTests/MediaPagingGestureTests.swift`,
  `Sources/KCDBar/Views/MediaPagerScrollView.swift`.
- Modify `Sources/KCDBar/Views/MediaCardView.swift` (delete
  `MediaSwipeScrollMonitor*` and the card-level `DragGesture`; filter momentum in
  `VolumeScrollView`; fix `MediaArtwork` stale image) and
  `Sources/KCDBar/Views/PanelView.swift` (pager rendering; remove
  `.id`/`.transition`/`mediaPageDirection`, the two selection `.animation`
  modifiers at ~137 and ~194, and the 0.25 s throttle in `pageMedia`; compute
  `mediaChoices` once per body).

Track B (main touch points):
- `Sources/KCDBar/Views/PanelView.swift` (BH-02, 11), `Services/QuickActionsController.swift`
  (BH-03, 04, 28), `KCDBarApp.swift` (BH-07, 10, 24, 26),
  `Sources/KCDKit/DeviceStore.swift` (BH-08, 14), `Sources/KCDKit/IPCClient.swift`
  (BH-09, 18, 21), `Services/NotificationController.swift` (BH-12, 15, 17, 27),
  `Services/PairingController.swift` (BH-20), `Sources/KCDKit/NDJSONLineDecoder.swift` (BH-19).
- Add or extend tests in `Tests/KCDKitTests` (`DeviceStoreTests` for BH-08/14).
  Move `QuickActionsController`'s busy/queue logic into `KCDKit` so it is testable.

### 4. Constraints & Edge Cases

- Vertical scroll over artwork must keep adjusting volume; vertical never pages
  without Shift; horizontal never changes volume.
- Exactly one page per physical gesture; trackpad inertia (`momentumPhase`) must
  never page again. Single eligible device: horizontal scroll is not swallowed.
- Keep `KCDMediaSelection.nextDeviceID` behaviour and its tests intact.
- Do not change the bundle identifier, notification identity code (issue 011 is
  resolved), the IPC wire contract, or the install/release scripts except where a
  BH item names them (BH-21).
- Never log notification body, sender or message content; do not log media titles.
- Do not add dependencies without asking the user.
- BH items marked *verify* need a native check before a fix is claimed. If
  hardware is missing, mark **blocked** and say what is missing; never claim a
  native pass you did not run.
- BH-02 and BH-11 need a product decision (what "active device" means and
  whether the menu-bar drop target follows it). The brief assumes: active device =
  selected media device, falling back to first connected. Confirm with the user
  before changing drop-target behaviour.
- Preserve prior bridge entries; do not rewrite the earlier native-retest block
  above.

### 5. Verification & Tests to Run

```sh
swift test -c release
./scripts/build-app.sh /tmp/KCDBar.app
codesign --verify --deep --strict /tmp/KCDBar.app
git diff --check
```

All must pass. Then run the native checklist at the end of the Track A brief on a
Mac with two connected media phones and record each result. Write outcomes to
`docs/review/kcdbar-smooth-media-device-paging/IMPLEMENTATION.md` and
`docs/review/kcdbar-bughunt/IMPLEMENTATION.md`, update issue 004's status, update
`handoff.md`, and append a dated results entry here.

### Git & Remote State

- Branch: `main`, tracking `origin/main`. Latest commit at planning time:
  `55bb468 docs(kcdbar): request Codex native retests for open issues`.
- Uncommitted at planning time: `bridge.md` (the earlier Codex retest-request
  entry plus this one), new `docs/bughun.md`, new
  `docs/feature/kcdbar-smooth-media-device-paging.md`, `handoff.md` note. Nothing
  is staged and nothing was committed or pushed.
- Next step: implement on a branch, e.g. `git switch -c fix/smooth-media-paging`,
  commit per step, and push only when the user asks.

## OpenCode result — Track A paging + bug-hunt fixes implemented (2026-12-11)

Implemented on the user's go-ahead. Product decisions confirmed by the user
before coding: **active device = selected media device, falling back to first
connected** (quick actions, Send File, menu-bar drop target, panel
notifications); scope = Track A + confirmed High/Medium BH items + pure-logic
Lows, with *verify* items partially fixed and marked.

Track A (smooth paging; BH-01, 05, 06, 13, 16, 23):
- New pure gesture machine `Sources/KCDKit/MediaPagingGesture.swift`
  (axis lock, travel/velocity commit, momentum never re-pages, wheel-burst
  once, single-device never consumed) + `KCDVolumeAdjustment`.
- New single event owner `Sources/KCDBar/Views/MediaPagerScrollView.swift`;
  per-card monitor and card drag gesture deleted.
- `PanelView` pager: stable per-device identity, neighbour rendering,
  spring settle then invisible selection swap, constant header height,
  accessibility adjustable action, Reduce Motion crossfade path.
  Report: `docs/review/kcdbar-smooth-media-device-paging/IMPLEMENTATION.md`.

Track B (see `docs/review/kcdbar-bughunt/IMPLEMENTATION.md` for the table):
BH-02, 03 (KCDKit `KCDActiveTransferState` + interruption/30 s watchdog),
04 (media latest-wins queue off the device busy flag), 07, 08, 09, 10, 12,
15, 18, 19, 20, 24 (playing consistency), 26, 27, 28 fixed. Partial:
BH-11 (by confirmed model), BH-14 (orphan-notification prune only),
BH-17 (24 h temp sweep), BH-21 (bundle clientVersion), BH-22 (formatter
cache). Not fixed: BH-25 (snake-case dict keys), BH-29 (socket-path env,
needs daemon-side verify).

Checks run on this Mac (macOS 27, arm64):

```sh
CLANG_MODULE_CACHE_PATH=/tmp/kcdbar-swift-module-cache \
SWIFTPM_MODULECACHE_OVERRIDE=/tmp/kcdbar-swift-module-cache \
swift test -c release --cache-path /tmp/kcdbar-swiftpm-cache
# 89 tests in 12 suites passed (67 pre-existing + 22 new)
./scripts/build-app.sh /tmp/KCDBar.app        # Build complete!
codesign --verify --deep --strict /tmp/KCDBar.app  # OK
git diff --check                              # OK
```

**Blocked / not claimed:** the native two-device paging checklist from the
Track A brief and phone-session retests (BH-03 daemon-kill recovery, BH-04
seek during SFTP mount, BH-10 VoiceOver press, BH-12 re-alert sound, BH-27
banner tap). Issue 004 remains open pending the user's native retest. No
bundle-identifier, IPC-wire, or release-script changes.

### Git & Remote State (2026-12-11)

- Branch: `fix/smooth-media-paging`, pushed to `origin/fix/smooth-media-paging`
  (`git push -u origin fix/smooth-media-paging`).
- Commits on top of `55bb468` (previous `main` HEAD):
  - `5bb7a7c feat(kcdbar): smooth media-device paging with stable pager`
  - `8e97d80 fix(kcdbar): bug-hunt fixes BH-02..BH-28`
  - `c3336d7 docs(kcdbar): record paging and bug-hunt implementation`
  - plus this bridge record commit.
- Working tree clean at push time; no staged or uncommitted files.
- Next step for the next session: do not re-investigate implementation.
  Install/build from this branch (`./scripts/install-app.sh` or
  `./scripts/build-app.sh`), run the native two-device paging checklist in
  `docs/review/kcdbar-smooth-media-device-paging/IMPLEMENTATION.md` and the
  phone-session retests noted in `docs/review/kcdbar-bughunt/IMPLEMENTATION.md`,
  then append results here. Merge to `main` only on user confirmation after
  native retest; issue 004 stays open until then.

## 2026-12-13 — Claude: plan for choosing the target phone (user report: "sent to the device connected first")

**Target agent:** OpenCode/Codex. **Plan:** `docs/feature/kcdbar-target-device-picker.md`. Companion daemon plan: `../kcd/docs/plans/device-targeting.md` (do that first: additive `clipboard_push` fields `deviceId`, `deviceName`, `kind:"none"`).

Root cause (verified in code): target = selected media-carousel device, else `firstConnectedDevice` (earliest `connectedSince`). Phones with nothing playing are not carousel choices, so they can never be selected; feedback never names the phone. Plan: one persisted `selectedTargetDeviceID`, a visible device picker in the Quick Actions header, messages and menu-bar drop tooltip naming the recipient, clipboard result (`text`/`image`/`none`) surfaced. Verification commands and the native two-phone checklist are in the plan. No commit/push by Claude unless asked.

## OpenCode result — target-device picker implemented, both repos (2026-12-13)

User said "go" on 2026-12-13. Implemented per `docs/feature/kcdbar-target-device-picker.md` steps 1–6 + 8 (step 7 Option-click override skipped) and daemon `../kcd/docs/plans/device-targeting.md`, via two parallel subagents (first pair died on a websocket limit; retries completed), integrated and re-verified by the primary agent. Nothing committed or pushed in either repo.

**Daemon (`../kcd`, branch `dev`, uncommitted; large pre-existing dirty tree preserved):**
- `resolveDevice` (`cmd/kcd/cli_device.go`): full-ID fast path (`protocol.ValidDeviceID`, no IPC); otherwise paired-only exact ID → unique prefix (≥6) → unique case-insensitive name; ambiguous errors list `name (id)`; unknown → `no device matches %q`. No-arg with several paired+connected: TTY (stdin+stdout char device, no new dependency) → numbered picker on stderr; non-TTY → error listing `name (id)`. `resolveDeviceID` kept as a thin wrapper for battery/connectivity/contacts/volume callers.
- Recipient named in output: clipboard `Clipboard sent to X` / `Clipboard image sent to X (<file>)` (precedence: reply `deviceName` > resolved name > ID); `deviceActionCmd` prints `<okMsg> to <Name>` when known.
- IPC additive: `clipboard_push` now always returns data `{kind, deviceId, deviceName[, file]}` including text; `pkg/client.ClipboardPushResult` decodes the new fields and still defaults absent data to `text`. Docs/schema/CLI updated; `kcd clipboard "itel RS4"` help example kept (guard tests pass).

**KCDBar (branch `fix/smooth-media-paging`, uncommitted on top of the pushed paging branch):**
- `DeviceStoreReducer.targetDevice(in:selectedID:)`: selected paired+connected → it, else first connected; `activeDevice` is a thin wrapper; `KCDMediaSelection` untouched. Report: `docs/review/kcdbar-target-device-picker/IMPLEMENTATION.md`.
- `selectedTargetDeviceID` persisted (`targetDeviceID` preference, never cleared on disconnect) and owned by the app model; `PanelView` holds no selection state — paging writes the shared selection, carousel display resolves without write-back so a silent target is never clobbered.
- Picker in the Quick Actions header (hidden with ≤1 paired device): checkmark on target, battery %, transport icon, offline disabled, VoiceOver "Send to, X". All feedback names the captured device (Ring/Ping/files/SFTP/screenshot); menu-bar drop tooltip is dynamic. Clipboard goes through new `IPCClient.clipboardPush` with tolerant decode (absent data → text; precedence daemon name > captured name > generic; `none` → "Clipboard is empty").

**Verification (primary re-run, macOS 27.2 arm64, 2026-12-13):**
- Go: `CGO_ENABLED=1 go test -race ./cmd/kcd/... ./internal/ipc/... ./pkg/client/...` ok; daemon `TestClipboardPush*` 4/4 PASS; `gofmt -l` clean on touched files; `go vet` clean; `golangci-lint` 0 issues; `CGO_ENABLED=0` build ok.
- Swift: `swift test -c release` → 99 tests / 13 suites passed (baseline 89/12); `./scripts/build-app.sh` + `codesign --verify --deep --strict` ok; `git diff --check` clean (both repos, touched paths).

**Blocked / not claimed:** native two-phone checklist in `docs/MACOS_TESTING.md` (picker choice reaching the right phone, relaunch persistence, offline fallback, menu-bar drop, screenshot-image clipboard against the updated daemon) and live CLI by-name/TTY-picker checks — need the user's two phones. Test, then commit only on user confirmation.

## Branch consolidation — only `main` + `dev` remain (2026-12-13)

User asked to consolidate branches to only `main` and `dev`, with changes
going to `dev`. `../kcd` already had only `main` + `dev` and is unchanged.

KCDBar: `dev` was created from `feat/target-device-picker` (`d91437e`) and
the unique `homebrew-generic-tap` CI commit (`5e3bac7`, reusable Homebrew
cask updater) was merged in as `b38c97a`; `dev` is pushed. Local `main` was
reset to `origin/main` (`70bea3d`) — its 9 ahead commits are ancestors of
`dev` and preserved there; `main` itself was not pushed to. The
`feat/target-device-picker`, `fix/smooth-media-paging`, and
`homebrew-generic-tap` branches were deleted locally and remotely (stale
homebrew worktree pruned).

Going forward: work lands on `dev` in both repositories; `main` stays the
stable/release branch (a kcdbar `main` push triggers the Homebrew release
workflow, so merge `dev` → `main` only deliberately).
