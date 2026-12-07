# KCDBar native notification application icon — implementation report

Feature brief:
[`docs/feature/kcdbar-native-notification-app-icon.md`](../../feature/kcdbar-native-notification-app-icon.md)

Issue:
[`011-kcdbar-native-banner-source-icon-not-visible.md`](../../features/issues/011-kcdbar-native-banner-source-icon-not-visible.md)

Status: resolved and natively verified on 2026-12-07 (build 56,
`io.github.bethropolis.kcd.KCDBar.v2`). The stale notification identity attached
to the old bundle ID was the cause; see “Verified — 2026-12-07” at the end.
Historical sections are retained for the investigation record.

## Current state — 2026-12-06

Superseded finding: the current checkout **does** contain an app identity icon
and packaging wiring:

- `Resources/AppIcon.icns` is present and was regenerated from the supplied
  artwork.
- `Resources/Info.plist` maps it with `CFBundleIconFile` = `AppIcon.icns`.
- `scripts/build-app.sh` copies it into `Contents/Resources/AppIcon.icns` and
  signs the bundle.

The earlier “no icon exists” observations below described the pre-supplied
checkout and must not be used to diagnose the current build. The remote
source-image attachment path is unchanged. See the feature report:
[`kcdbar-user-supplied-app-icon/IMPLEMENTATION.md`](../kcdbar-user-supplied-app-icon/IMPLEMENTATION.md).

## Artifact inspection and identity-cache fix — 2026-12-06

Inspected the published `main-latest` arm64 ZIP built from `4d8d9fc` (the
commit that introduced the transparent icon). The packaged app contains:

- `Contents/Info.plist` with
  `CFBundleIdentifier=io.github.bethropolis.kcd.KCDBar`,
  `CFBundleIconFile=AppIcon.icns`, `CFBundleShortVersionString=0.1.0`, and
  `CFBundleVersion=1`;
- `Contents/Resources/AppIcon.icns`, 1,033,613 bytes, SHA-256
  `33128d956c38c03cba066aec020a2bfaeed342b7d3b6fdc40f0b0249ab4b0bb6`;
- a signed executable and `_CodeSignature`.

So the tested artifact is not missing the icon resource. The remaining likely
cause is macOS resolving a previously cached identity for the same bundle
version. Every release previously shipped `CFBundleVersion=1`, even though the
Homebrew cask version changed.

Changes:

- `scripts/build-app.sh` now accepts `KCDBAR_VERSION` and `KCDBAR_BUILD` and
  injects them into the copied `Info.plist`. When no build number is supplied,
  it uses the git commit count (or a timestamp outside git), so local rebuilds
  also get a distinct bundle version for LaunchServices/Notification Center to
  resolve.
- The release workflow sets the short version (`0.1.0` on main, the tag version
  on tags) and the build number to the workflow run, then validates the
  resulting plist values.
- Added `Resources/Assets.xcassets/AppIcon.appiconset` with 16–1024 px images.
  `build-app.sh` compiles it with `actool`, writes `Assets.car`, and adds
  `CFBundleIconName=AppIcon`. macOS 26 resolves the modern icon through that
  catalog; the legacy `AppIcon.icns`/`CFBundleIconFile` path remains for older
  systems.
- The release workflow requires both `Assets.car` and `CFBundleIconName`, and
  runs `iconutil -c iconset` on the built `AppIcon.icns` with the 1024 px
  representation, so an invalid icon fails CI instead of shipping silently.
- `install-app.sh` re-registers the installed bundle with LaunchServices after
  replacement, so Finder, Dock, and the notification identity re-read the new
  icon instead of a cached previous copy.
- The launch diagnostic now reports the running bundle version/build and
  whether the icon resource decodes, in addition to its path and identifier.

Checks run here:

- Inspected the published ZIP and parsed the packaged `Info.plist`/ICNS.
- Parsed every ICNS chunk and decoded all PNG payloads; dimensions are
  16/32/64/128/256/512/1024 as expected.
- Validated both asset-catalog `Contents.json` files and every appiconset PNG
  dimension.
- `bash -n scripts/build-app.sh` passed.
- `git diff --check` passed.
- No Swift toolchain or macOS runtime is available, so the app and workflow
  were not executed here. `actool`/`Assets.car` generation needs the macOS
  runner or a local Xcode install.

Native verification remains: install the next release, confirm the bundle has
`Assets.car` and `CFBundleIconName=AppIcon`, confirm the logged version/build
changed and `bundle icon decoded` appears, then trigger a fresh notification
and inspect the leading identity tile.

## Root cause: macOS 26 “squircle jail” — 2026-12-06

After the v48 rebuild, a read-only inspection of the installed bundle found the
icon resources, signature, running process, and LaunchServices registration
correct, yet the native notification's leading identity tile was still blank.
The installed icon was still the free-form laptop/phone logo on a transparent
canvas.

macOS 26 forces app icons into the system squircle. An icon whose artwork does
not fill that squircle is shrunk and composited onto a gray rounded tile —
“squircle jail” — which at notification-identity size reads as a blank/generic
tile. The supplied artwork originally had a full-bleed dark rounded card, which
was the Tahoe-compliant background; removing it for transparency is what
triggered the jail.

A LaunchServices dump for the bundle ID also showed five stale v1 registrations
(mounted `/Volumes/KCDBar`, AppTranslocation, `~`, and another copy), one with
no icon keys, alongside the correct v48 `~/Applications` registration.
`osascript`, `mdfind`, and the running process all resolved to the correct app,
so the squircle jail, not the default registration, is the primary cause.

Fix: regenerate the artwork with the supplied logo centered on a full-bleed
dark-navy gradient instead of transparency.

- `Resources/Assets.xcassets/AppIcon.appiconset/*.png` are now full-bleed,
  fully opaque 16–1024 px images. macOS 26 masks that square to its squircle,
  so the icon no longer enters the gray tile.
- `Resources/AppIcon.icns` keeps a full-canvas rounded card (radius 230) so the
  legacy/fallback icon still reads as an app icon.
- Background: navy gradient `#222C46` → `#05070E` with a subtle center glow; the
  supplied logo composition and proportions are preserved (logo ≈76% width).

Checks run here:

- All ten appiconset PNGs have the expected square dimensions; the 1024 px
  image is fully opaque (minimum alpha 255).
- The rebuilt ICNS has all eleven chunks (`icp4`…`ic14`) with the correct
  dimensions; the 1024 px payload has transparent corners and an opaque
  center, and its total length matches the container header.
- Both asset-catalog `Contents.json` files parse; `bash -n` and
  `git diff --check` pass.
- No macOS runtime is available here, so the jail behavior itself was not
  visually verified; it is based on the macOS 26 icon requirements.

Native verification: install the next build (the commit count bumps the bundle
version), confirm Finder/Quick Look show the navy icon, then trigger a fresh
notification and check that the leading identity tile shows the logo. If it is
still blank, the next step is deregistering the stale v1 LaunchServices records
and refreshing Notification Center, not changing the asset again.

## Historical root cause (pre-supplied icon)

The native notification popup is posted by `NotificationController` through
`UNUserNotificationCenter`; there is no custom KCDBar popup window. The leading
square in that popup is the posting application's identity icon owned by macOS,
and macOS resolves it from the KCDBar bundle. The checked-in bundle has no app
icon at all:

- `macos/KCDBar/Resources/Info.plist` has no `CFBundleIconFile` and no
  `CFBundleIconName`.
- `macos/KCDBar/Resources/` contains only `Info.plist`; there is no `.icns`,
  `.xcassets`, or `AppIcon.appiconset`.
- `macos/KCDBar/scripts/build-app.sh` copies only the executable and
  `Info.plist` into the bundle; it never creates `Contents/Resources` or copies
  icon data.
- The generated `dist/KCDBar.app/Contents/` in this checkout contains only
  `MacOS/KCDBar`, `Info.plist`, and `_CodeSignature` — no `Resources`.
- A case-insensitive search of the working tree, and of every path ever recorded
  in git history, found no `.icns`, `.png`, `.svg`, `.jpg`, or `.jpeg` file.

With no icon metadata or resource, macOS has nothing to draw in the leading
identity slot, which is consistent with the reported blank placeholder. The
bundle identifier (`io.github.bethropolis.kcd.KCDBar`) is present and stable, so
this is not a bundle-identity mismatch.

The remote source image is a separate surface: `NotificationController` still
validates the phone-provided image, copies it to an app-owned temporary PNG, and
attaches it with `UNNotificationAttachment`. macOS may render that attachment in
the transient banner or only in the expanded Notification Center entry; it does
not and cannot replace the leading app-identity icon. The blank leading square
is therefore the missing KCDBar identity icon, not a failure of the source-image
attachment path.

## Blocker: no approved artwork

The brief forbids inventing, scraping, or substituting brand artwork. No KCDBar
icon asset exists in source, packaging, docs, or history, so there is nothing
legitimate to wire in. The required asset is:

- a project-owned, appropriately licensed `1024×1024` PNG master (recommended),
  converted to `AppIcon.icns` with the standard 16–1024 px slots, or a compiled
  `AppIcon` asset catalog;
- installed at `macos/KCDBar/Resources/AppIcon.icns` (or an equivalent asset
  catalog), copied by `build-app.sh` into `Contents/Resources/`, with
  `CFBundleIconFile` set to `AppIcon` in `Info.plist`, then re-signed.

Until that artwork is supplied or explicitly approved, adding a metadata key
that points at a nonexistent file would not improve the result, and generating a
placeholder logo would violate the brief.

## Source change made

`KCDBarApp.swift` now logs sanitized bundle identity at launch:

```
KCDBar: bundle identity path=… id=… iconFile=… iconName=… iconResource=…
```

This confirms which installed bundle/process is actually posting notifications
and whether its icon metadata/resource resolves. It never logs notification
content.

## Checks run

- Static inspection of `NotificationController`, `Info.plist`, `build-app.sh`,
  `install-app.sh`, `dist/KCDBar.app`, the working tree, and git history.
- No Swift toolchain, macOS runtime, `plutil`, `mdls`, or `codesign` is
  available in this Linux container, so KCDBar was not compiled or run and the
  bundle metadata was compared as text only.
- The Xcode/Swift test suite and `scripts/build-app.sh` were not executed.

## Native verification pending

1. Run the installed bundle and read the new `bundle identity` log; confirm the
   path, identifier, and icon fields of the process actually posting.
2. After an approved icon is wired in: verify Finder/Dock icon, `plutil -p` and
   `ls Contents/Resources`, and that native notifications show KCDBar's identity
   icon instead of a blank square.
3. Trigger WhatsApp Business and Snapchat notifications; check the transient
   banner and expanded Notification Center for the source-image attachment, and
   compare with the in-panel card.
4. Confirm the leading icon is KCDBar's identity, not the remote app logo; the
   remote logo remains attachment-only.
5. Test a notification with a missing/unusable source image and confirm the
   logged fallback, no blank attachment tile, and no duplicate banner/sound.

## User direction: use the notification's own image

The user asked to use the image delivered with the notification. That is
already the attachment path: the phone-provided icon is validated, staged to an
app-owned file, and attached to the native notification. It cannot fill the
leading application-identity square. macOS resolves that square from the
posting bundle and provides no per-notification override; putting the source
image there would require a custom popup, which the brief excludes and which
would no longer be a native notification.

So the blank leading square cannot be fixed with the notification image. It is
fixed only by giving the KCDBar bundle an identity icon, which does not exist in
the project. The attachment remains the supported way to show the source image,
typically in the expanded Notification Center entry when macOS chooses not to
show it in the banner.

Added decode diagnostics for the attachment source:

```
KCDBar: native source image pixels WxH
KCDBar: native source image failed to decode
```

These distinguish an invalid phone image from a valid attachment that macOS
does not render on a particular surface. They log dimensions only, never the
path or notification text.

## Communication Notifications research

macOS does have a supported native path that can put a supplied image in the
leading notification position: a **communication notification** built from an
`INSendMessageIntent` and applied with
`UNNotificationContent.updating(from:)`. Apple's design guidance says the
system shows the sender's contact image badged with a small version of the app
icon; independent macOS implementations report the same sender-avatar-in-place-
of-app-icon behavior.

Requirements:

- import `Intents` and build an `INSendMessageIntent` with an `INPerson` whose
  image is the notification image (`INImage`);
- donate an incoming `INInteraction` (`INSendMessageIntent`, direction
  `.incoming`);
- update the notification content from the intent before posting;
- add `NSUserActivityTypes` containing `INSendMessageIntent` to `Info.plist`;
- sign with the restricted
  `com.apple.developer.usernotifications.communication` entitlement supplied by
  a provisioning profile. This is not an ad-hoc entitlement.

The last point is the blocker for the current distribution. `build-app.sh`
signs KCDBar with `codesign --force --sign -`, and there is no provisioning
profile or Developer ID configuration. Independent macOS implementations state
that unsigned, ad-hoc, or profile-less builds fall back to an ordinary
notification without the sender-avatar treatment. KCDBar would therefore need a
Developer ID identity, an App ID with **Communication Notifications** enabled,
and a matching provisioning profile before this path could produce a visible
change.

Limits even when enabled:

- the leading square becomes the notification image, but the system still badges
  it with a small KCDBar app icon; the app artifact cannot be removed entirely;
- communication notifications are intended for messages/calls and change
  grouping/conversation presentation, so they are not appropriate for every
  forwarded notification type;
- the image is still the phone-provided `iconPath`, which may be a notification
  image or generic silhouette rather than the source app's launcher logo;
- the existing `UNNotificationAttachment` remains the fallback for missing
  entitlement, missing image, or intent failure.

No source code was changed for this research. Implementing the intent path
without a provisioned entitlement would silently leave the current popup
unchanged.

## Latest release retest — unresolved (2026-12-06)

The user installed Homebrew 0.1.0.17 and reports that the native banner's left
identity tile is still blank. The tested Mac runs macOS 27.2.1 (26B131). The
installed `/Applications/KCDBar.app` is build 17 and is the running process;
its strict deep signature check passes. It contains `AppIcon.icns` and
`Assets.car`, whose catalog reports ten AppIcon renditions. LaunchServices
records `iconName=AppIcon` and an asset-catalog-capable entry for this path;
`NSWorkspace.urlForApplication(withBundleIdentifier:)` resolves to this app,
and `NSWorkspace.icon(forFile:)` renders the KCDBar logo. The notification
database's app table contains the expected bundle identifier. No notification
body or content was inspected.

The full-bleed icon release did not fix the notification tile. The previous
“squircle jail” explanation is not a confirmed root cause; the icon assets and
ordinary LaunchServices lookup now appear correct. The remaining behavior is
specific to Notification Center's app identity/permission record or its
macOS 27.2.1 presentation. Do not clear shared databases or restart global
services. A reversible KCDBar-only notification registration refresh and a
minimal accessory-app repro are the next diagnostic steps. Keep issue 011 open
until a fresh native banner visibly shows the icon.

## Dark icon style and explicit dark variants — 2026-12-06

The retest Mac's Appearance setting is **Icon & widget style: Dark**. The
appiconset contained only default images, so macOS auto-segments the flat navy
bitmap to synthesize a dark variant. For this artwork that segmenting collapses
to a near-blank dark tile — matching the blank notification identity tile even
though Finder, `NSWorkspace`, LaunchServices, and the Settings row all resolve
the app.

Fix: add explicit dark-appearance images to
`Resources/Assets.xcassets/AppIcon.appiconset` at all macOS sizes (16–1024 px),
using `"appearances": [ { "appearance": "luminosity", "value": "dark" } ]`.
macOS now uses designed dark artwork instead of deriving it from the flat
bitmap. The dark variant keeps the supplied logo composition and lifts the
logo and deep-navy background slightly for contrast under Dark style.

Checks run here: both `Contents.json` files parse; all 20 entries resolve to
same-size PNGs (16–1024); ten are the dark appearance; `bash -n` and
`git diff --check` pass. `actool` compilation and the Dark-style notification
tile still need the macOS build.

Native verification: with Dark style selected, install a build whose
`Assets.car` contains the dark renditions and post a fresh notification. If it
still fails, repeat once with Default style to separate the appearance pipeline
from Notification Center's identity record.

## Isolation harness — 2026-12-07

Repeated icon changes did not move the notification tile, so the next step is
to isolate macOS 27 notification behaviour from KCDBar itself. Added
`scripts/notif-repro.sh` plus `scripts/notif-repro/`: a tiny accessory
(`LSUIElement`) app, ad-hoc signed, that reuses the installed KCDBar icon
assets and posts one notification with a controlled shape.

Variants:

- **A** plain title/body.
- **B** A + attachment.
- **C** A + attachment + subtitle + `threadIdentifier` + reply text-input
  action (the KCDBar notification shape).
- **D** C with a fresh bundle identifier.
- **E** subtitle + `threadIdentifier` + reply action, no attachment.

The script prints the icon source's build and `Assets.car` AppIcon mention count
so an old release cannot silently stand in for a build with the dark variants.
`KCD_REPRO_SOURCE=/path/to/KCDBar.app` selects a specific bundle.

Also changed `scripts/build-app.sh` to capture `actool` output and print it when
compilation fails. Previously the failure was silent apart from a one-line
warning, so an asset-catalog fallback could masquerade as a tested icon change.

No KCDBar notification code changed. Native execution of the repro still needs
macOS; it was syntax-checked here (`bash -n`, plist text) but not compiled.

## Diagnostic report and stale-record cleanup — 2026-12-07

Added two non-destructive helpers:

- `scripts/diagnose-notification-icon.sh` prints one read-only report: macOS
  version, bundle path/version/build/icon keys/signature, running process,
  `Assets.car` AppIcon count and appearance lines, exact and lowercase
  LaunchServices resolution, all registered paths, the usernoted app row,
  ncprefs state, notification daemons, icon-style hints, and recent KCDBar log
  lines.
- `scripts/clean-stale-kcdbar.sh` lists every LaunchServices path for the
  bundle ID, marks the installed app, and (after confirmation or `--yes`)
  deregisters only the stale paths and re-registers the installed app. It
  deletes no files.

Both were syntax-checked and the LaunchServices block parser was exercised
against sample records. Native execution still needs macOS.

## In-app diagnostic variant switch — 2026-12-07

KCDBar now accepts a diagnostic-only launch flag:

```sh
pkill -x KCDBar
open -n /Applications/KCDBar.app --args --notif-test default
```

It posts one notification with a controlled shape using the real bundle ID and
the real `NotificationController` path. Variants: `default`, `plain`,
`no-attachment`, `no-thread`, `no-subtitle`, `no-reply`. The flag is inert
unless passed and should be removed once the identity issue is resolved.

This complements the standalone repro: the repro isolates macOS 27 +
accessory/ad-hoc behaviour, while the in-app switch bisects the real app's
content properties.

## Bundle identifier migration — 2026-12-07

The repro proved the blank tile is tied to the old bundle-ID notification
identity: an accessory app with a fresh bundle ID showed the KCDBar icon for
all variants A–E, while the real app stayed blank. The old identity survived
icon changes, version bumps, LaunchServices re-registration, and the Dark icon
style.

With explicit user approval, migrated `CFBundleIdentifier` from
`io.github.bethropolis.kcd.KCDBar` to `io.github.bethropolis.kcd.KCDBar.v2`.
A fresh ID forces a new notification registration and icon lookup.

Effects:

- macOS asks for notification permission again for the new ID; allow it.
- `UserDefaults` (menu-bar visibility, launch-at-login) reset for the new ID;
  re-enable them in Settings.
- The old `usernoted` row and old app copies remain but are unused. No
  notification database was edited or deleted.
- The Homebrew cask does not reference the bundle ID, so no cask change.

Updated `Resources/Info.plist`, the diagnostic and cleanup scripts, the macOS
testing guide, and the release workflow's bundle-ID assertion. Native
verification: install the new build, allow notifications, post one, and confirm
the leading tile.

## Verified — 2026-12-07

The user installed build 56 with `CFBundleIdentifier =
io.github.bethropolis.kcd.KCDBar.v2` and confirmed that the native
notification's leading identity tile now shows the KCDBar logo on macOS 27.2.1.

Root cause: the old bundle ID carried a stale Notification Center identity that
survived icon changes, version bumps, LaunchServices re-registration, and the
Dark icon style. The isolation repro proved it: a fresh bundle ID showed the
icon for every content variant, while the old ID stayed blank. The migration
gave the app a fresh notification identity. Issue 011 is resolved.

## Diagnostic scaffolding removed — 2026-12-07

Issue 011 is resolved and natively verified, so the in-app diagnostic launch
flag was removed from the production build:

- deleted `--notif-test` parsing from `KCDBarApp`;
- deleted `postDiagnosticNotification`/`postDiagnostic` from
  `NotificationController`;
- dropped the real-app variant instructions from `scripts/notif-repro/README.md`.

The standalone repro harness (`scripts/notif-repro*`), the read-only
`diagnose-notification-icon.sh`, and `clean-stale-kcdbar.sh` remain as
developer-only tools; they do not ship inside the app bundle. Normal
notification behavior is unchanged.
