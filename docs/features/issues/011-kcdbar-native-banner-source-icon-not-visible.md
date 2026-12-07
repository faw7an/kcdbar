# Issue 011: Native macOS notification banner does not show the source app icon

Status: resolved (2026-12-07)
Priority: medium
Area: KCDBar native Notification Center delivery

## User-observed behavior

The in-app KCDBar notification card displays the WhatsApp Business icon, but
the macOS notification pop-up for the same notification displays a generic
placeholder icon. The screenshots show the source icon in the KCDBar panel and
no source icon in the native banner.

## Existing implementation to verify

Commit `7c479cb` added a validated `UNNotificationAttachment` using the cached
source image and waits briefly for the asynchronous `iconPath` update before
posting the native notification. The app's own bundle icon remains the native
banner's leading application icon. The screenshots show the user-visible
result is still missing the source identity; do not assume the attachment is
visible just because it is assigned in code.

## Investigation and fix plan

1. Confirm the tested KCDBar binary includes the attachment implementation and
   that the source image path read by the card is the same valid image used by
   `NotificationController.post`.
2. Trace a single notification through `postWhenIconReady`, `post`, attachment
   validation/creation, `UNNotificationRequest`, and the delivered notification
   returned by `UNUserNotificationCenter`. Record sanitized fields only; never
   log notification text.
3. On macOS, inspect both the transient banner and the expanded Notification
   Center entry. Determine whether the attachment was accepted and where the
   OS actually renders it. Check supported attachment content types and any
   staging/copy requirements for temporary daemon cache files.
4. Determine whether macOS permits per-notification replacement of the leading
   app icon. Do not assume `UNNotificationAttachment` changes that system-owned
   app icon. If the leading icon cannot be customized, explain the OS boundary
   and make the source image visible through the supported attachment surface
   where the system provides one. Do not alter KCDBar's global app icon to
   imitate each notification's source.
5. Fix a proven delivery/attachment issue if one exists. Keep notification
   content, reply/actions, and the in-app card unchanged. Do not add a guessed
   logo, display-name mapping, or other fallback.
6. Add model coverage for attachment readiness/validation where feasible, update
   the implementation report, and list native macOS checks and any platform
   limitation explicitly.

## Acceptance checks

- The native notification receives the same actual source image shown by the
  KCDBar card, when macOS exposes notification attachments.
- The implementation report distinguishes the system-owned banner app icon
  from the notification's source-image attachment.
- No fabricated logo or unrelated notification/card changes.
- Native banner and expanded Notification Center behavior are tested on macOS.

## Verification boundary

Attachment presentation is controlled by macOS and requires native testing.
Keep this issue open until the attachment behavior is verified and the expected
OS limitation, if any, is documented.

## Attachment diagnostics and shared validation — 2026-12-05

Code inspection confirms the in-panel card and native attachment use the same
daemon image path. Added explicit diagnostics around native attachment creation
and delivery:

- `KCDBar: native notification attachment created`;
- `KCDBar: native notification attachment failed: <reason>`;
- `KCDBar: native notification has no usable source image`;
- `KCDBar: delivered native notification attachments <count>`.

The attachment now specifies the `public.png` type hint so temporary daemon
cache files do not depend on extension/UTI inference. A shared
`KCDNotificationAttachmentPolicy.sourceImageURL` validates the regular file,
non-zero size, and 1 MiB cap for both the card and the native attachment; tests
cover valid, missing, empty, and oversized files.

macOS owns the leading banner icon and it remains KCDBar's app icon. A
per-notification leading-icon replacement is not part of `UNNotificationContent`.
The source image can only be presented through the supported attachment surface
(transient banner if the OS renders it there, otherwise the expanded
Notification Center entry).

Native verification must capture the new attachment logs and inspect both the
banner and the expanded entry. If delivery reports one attachment but the UI
does not show it in either place, that is the documented macOS presentation
boundary rather than a KCDBar fallback.

## User retest report — 2026-12-05

The user reports the desktop popup still does not show the source application's
logo. Keep this issue open and resume it alongside issue 012 under the focused
brief [`kcdbar-scrollbar-and-native-notification-icons.md`](../../feature/kcdbar-scrollbar-and-native-notification-icons.md).
The prior attachment diagnostics and successful in-panel icon are not proof
that the visible native popup surface displays the source icon. Trace the
current build through delivered attachment and the exact visible popup surface.
The user requests a nonblank fallback only when the authentic source image is
actually missing or unusable; a generic fallback does not satisfy authentic
icon delivery. Do not claim the OS-owned leading app identity slot can be
changed without confirming a supported API. Record any platform boundary and
leave that acceptance point pending if the native surface cannot expose the
source artwork there.

## Follow-up implementation — attachment ownership, fallback, OS boundary

The user still reports a blank/generic native popup while the card shows the
source image. The native attachment path was hardened:

- The validated source file is copied into an app-owned temporary PNG before
  attachment creation, so daemon cache cleanup cannot invalidate the OS
  attachment input.
- Attachment creation uses an explicit `public.png` type hint.
- If the source is genuinely absent/unreadable or the source attachment cannot
  be prepared, a deterministic 96×96 monogram tile is generated and attached.
  This fallback is logged with `fallback=true` and is not reported as authentic
  source-icon delivery.
- Sanitized diagnostics report attachment creation, failure, fallback use, and
  the delivered notification's attachment count.

macOS owns the notification banner's leading application-identity icon; that
slot remains KCDBar's app icon and cannot be replaced per notification. A
`UNNotificationAttachment` is a separate surface that macOS may show in the
banner or only in the expanded Notification Center entry. The issue stays open
until the current build's logs and both surfaces are tested on macOS.

## Presentation-path clarification — 2026-12-05

Current source inspection confirms remote notification popups are posted by
`NotificationController` through `UNUserNotificationCenter`; they are not a
custom KCDBar popup window. The in-panel card is a separate SwiftUI view. The
native leading icon is KCDBar's posting-app identity; remote app artwork can
only be attached as notification content where macOS renders it.

The source `Resources/Info.plist` declares bundle identifier
`io.github.bethropolis.kcd.KCDBar` but no `CFBundleIconFile` or
`CFBundleIconName`, and the source Resources directory has no visible `.icns`
or AppIcon asset catalog. `build-app.sh` copies that plist into the bundle.
Treat this as a likely reason for the blank native application identity icon,
but verify the exact built/installed app and running process before concluding.
No approved KCDBar icon asset was found in the source tree during this
inspection; do not fabricate one.

Focused implementation brief:
[`kcdbar-native-notification-app-icon.md`](../../feature/kcdbar-native-notification-app-icon.md).
Issue 012 scrollbar behavior is explicitly outside that brief and remains open.

## Snapchat source-image evidence — 2026-12-05

The user supplied a notification event for `appName=Snapchat`,
`iconUpdate=true`, `payloadHash=eab7b4abdf74e9fa316635954f65657a`; its
notification ID contains Android package `com.snapchat.android`. Codex
inspected the resolved 76×76 RGBA PNG on the user's Mac. It is a generic green
person silhouette, not the Snapchat launcher icon. The file lived in a Mac
temporary directory and is not accessible from OpenCode's Linux container.

This means attachment delivery alone does not establish that the source-app
logo was delivered. Trace the Android-side icon selection and determine whether
the current KDE Connect notification protocol sends the launcher icon
separately from the notification's large/small icon. The Android package name
is not a macOS bundle identifier. Do not use it with `NSWorkspace`, hardcode a
Snapchat logo, or claim this silhouette is the correct app icon. If no
phone-provided launcher icon is available in the current protocol, document the
required sender/protocol change. Detailed task is in
[`kcdbar-native-notification-app-icon.md`](../../feature/kcdbar-native-notification-app-icon.md).

## Bundle icon root cause — 2026-12-05

The blank native popup identity square is explained by the KCDBar bundle, not by
the source-image attachment:

- `Resources/Info.plist` has no `CFBundleIconFile` or `CFBundleIconName`.
- `Resources/` contains only `Info.plist`; there is no `.icns`, `.xcassets`, or
  `AppIcon.appiconset`.
- `scripts/build-app.sh` copies only the executable and plist, so the built
  `dist/KCDBar.app/Contents/` has no `Resources` directory.
- No icon image exists anywhere in the working tree or git history.

macOS owns the leading notification identity icon and resolves it from the
posting bundle, so an icon-less KCDBar shows a blank/generic square even when
the phone image attachment is delivered. The remote image remains an
attachment-only surface.

No approved KCDBar artwork exists, and the brief forbids fabricating or scraping
a logo. The fix is blocked on a project-owned `1024×1024` icon master (or full
`.icns`/asset catalog). Once supplied, it should live at
`macos/KCDBar/Resources/AppIcon.icns`, be copied into `Contents/Resources/` by
`build-app.sh`, and be referenced by `CFBundleIconFile`.

A sanitized launch log now reports the running bundle path, identifier, icon
keys, and resolved icon resource to confirm the installed bundle on macOS.
This issue stays open until an approved icon is wired in and the native popup
is verified.

Report:
[`docs/review/kcdbar-native-notification-app-icon/IMPLEMENTATION.md`](../../review/kcdbar-native-notification-app-icon/IMPLEMENTATION.md).

### User direction and OS constraint — 2026-12-05

The user asked for the notification's own image to be used in the popup. That is
already what `UNNotificationAttachment` does, but the attachment is a separate
content surface. macOS chooses the leading application-identity icon from the
posting bundle and exposes no per-notification override, so the source image
cannot occupy that square without replacing the native notification with a
custom window, which the brief forbids.

The leading blank square is therefore fixed only by supplying a KCDBar bundle
icon, not by the notification image. The source-image attachment remains the
supported surface for the remote app artwork. Native logs now also report the
decoded attachment pixel dimensions to distinguish a bad source image from an
OS presentation choice.

### Communication Notifications research — 2026-12-05

macOS supports a native sender-image treatment through an `INSendMessageIntent`
applied with `UNNotificationContent.updating(from:)`. The sender image replaces
the leading app icon and is badged with a small app icon.

It is gated by the restricted
`com.apple.developer.usernotifications.communication` entitlement and a
provisioning profile, plus `NSUserActivityTypes` for `INSendMessageIntent`.
KCDBar is currently ad-hoc signed (`codesign --sign -`) with no provisioning
profile, so this path would silently fall back to an ordinary notification.
Enabling it requires a Developer ID, an App ID with Communication Notifications
enabled, and a matching profile.

Even then the popup cannot be completely app-artifact-free: macOS badges the
sender image with a small app icon. The feature is also message/call-oriented
and changes conversation grouping, so it should not be applied to every
forwarded notification.

No code was changed for this research. See
[`docs/review/kcdbar-native-notification-app-icon/IMPLEMENTATION.md`](../../review/kcdbar-native-notification-app-icon/IMPLEMENTATION.md).

### Supplied KCDBar icon implemented — 2026-12-06

The user supplied KCDBar artwork. `Resources/AppIcon.icns` was regenerated from
`assets/kcd logo 1.png` after removing the baked checkerboard canvas. The final
asset keeps only the blue logo on a transparent background; the dark card was
removed at the user's request so the icon is not visually confined.

The current bundle wiring is real, not missing:

- `Resources/Info.plist` has `CFBundleIconFile` = `AppIcon.icns`;
- `scripts/build-app.sh` copies it to `Contents/Resources/AppIcon.icns`.

The earlier “no app icon exists” findings in this issue and in
`docs/review/kcdbar-native-notification-app-icon/IMPLEMENTATION.md` are stale
for this checkout.

This issue remains open for the native retest: rebuild/install, confirm
Finder/Dock and the native notification leading identity show the new icon, and
verify the source-image attachment behavior is unchanged. The remote image
still cannot replace the system-owned app-identity slot.

Feature report:
[`docs/review/kcdbar-user-supplied-app-icon/IMPLEMENTATION.md`](../../review/kcdbar-user-supplied-app-icon/IMPLEMENTATION.md).

### Packaged artifact inspection and version refresh — 2026-12-06

Inspected the published `main-latest` arm64 ZIP built from `4d8d9fc`. The app
bundle contains `CFBundleIconFile=AppIcon.icns`,
`Contents/Resources/AppIcon.icns` (SHA-256
`33128d956c38c03cba066aec020a2bfaeed342b7d3b6fdc40f0b0249ab4b0bb6`), and the
expected bundle identifier and signature. The blank leading tile is therefore
not a missing icon resource in the tested artifact.

The bundle build was static (`CFBundleShortVersionString=0.1.0`,
`CFBundleVersion=1`) across releases, which can leave LaunchServices and
Notification Center resolving a previously cached identity. Release builds now
inject a distinct `CFBundleVersion` (and the tag short version where
applicable); CI also validates the built icon with `iconutil` and requires the
1024 px representation. The launch diagnostic now logs the running version/build and
whether the icon decodes.

Remaining native retest: install the next release, confirm the log shows the
new version/build and `bundle icon decoded`, then verify a fresh native
notification's leading identity tile. Keep this issue open until that exact
installed build is visually confirmed.

### macOS 26 asset-catalog icon path — 2026-12-06

The blank tile persisted after a local rebuild that already contained the
correct `AppIcon.icns`, so the legacy `CFBundleIconFile` path alone is not
enough on the affected macOS version. Added an `AppIcon.appiconset` under
`Resources/Assets.xcassets` and made `build-app.sh` compile it with `actool`,
write `Assets.car`, and set `CFBundleIconName=AppIcon`. The legacy ICNS remains
for older systems.

The release workflow now requires `Assets.car` and `CFBundleIconName`, and
`install-app.sh` re-registers the replaced bundle with LaunchServices so the
system re-reads its icon. Native verification remains: rebuild/install with
Xcode's `actool` available, confirm `Assets.car`/`CFBundleIconName`, then test a
fresh notification. If `actool` is unavailable locally, the build falls back to
the ICNS path and the macOS 26 blank tile may persist.

### Squircle-jail root cause and full-bleed icon — 2026-12-06

The installed v48 bundle had `AppIcon.icns`, `Assets.car`,
`CFBundleIconName=AppIcon`, a valid signature, and a correct LaunchServices
registration, but the notification identity tile was still blank. The icon at
that point was the free-form laptop/phone logo on a transparent canvas.

macOS 26 forces app icons into the system squircle; free-form/transparent
artwork is shrunk onto a gray rounded tile (“squircle jail”), which reads as a
blank/generic notification identity tile. The supplied artwork's original
full-bleed dark card was the compliant background; removing it for transparency
triggered the jail.

The same inspection showed five stale `CFBundleVersion=1` registrations for the
bundle ID (mounted DMG, AppTranslocation, `~`, and another copy), one with no
icon keys, in addition to the correct v48 `~/Applications` record. Default
resolution still pointed at the correct app, so the jail is the primary cause;
the stale records are a secondary cleanup target.

Fix: regenerated the icon with the logo on a full-bleed dark-navy gradient.
The appiconset PNGs are now fully opaque squares (macOS 26 masks them to its
squircle), and the ICNS keeps a full-canvas rounded card for the legacy path.

Remaining native retest: rebuild/install, confirm Finder/Quick Look show the
navy icon, then verify a fresh notification's leading tile. If it remains
blank, deregister the stale v1 records and refresh Notification Center. Keep
this issue open until the installed build is visually confirmed.

### Retest supersedes the squircle-jail diagnosis — 2026-12-06

The user installed Homebrew release 0.1.0.17 and confirmed that the native
banner's leading tile is still blank. Their Mac is on macOS 27.2.1 (26B131),
not macOS 26. Read-only checks confirm `/Applications/KCDBar.app` build 17 is
running, the signature verifies, `Assets.car` has ten AppIcon renditions, and
the full-bleed ICNS/catalog icon is present. LaunchServices and
`NSWorkspace.urlForApplication(withBundleIdentifier:)` resolve the bundle ID to
that exact `/Applications` app, and `NSWorkspace.icon(forFile:)` returns the
KCDBar logo. The usernoted `app` table contains the expected lowercased bundle
identifier. No notification body or content data was inspected.

The full-bleed icon change therefore did not fix the blank notification tile.
The “squircle jail” explanation is an unconfirmed theory, not the established
root cause; duplicate older LaunchServices records also remain unproven as the
cause. OpenCode should investigate Notification Center's app-specific identity
record on macOS 27.2.1 and whether KCDBar's notification permission entry has a
stale icon. Consider only a reversible KCDBar-specific notification refresh.
Do not clear notification databases or restart system services. Keep this
issue open until a fresh banner visibly shows the KCDBar icon.

### Dark icon style and dark appearance variants — 2026-12-06

The retest Mac uses **Icon & widget style: Dark**. With only default app-icon
images compiled, macOS auto-segments the flat navy bitmap to synthesize the dark
variant; for this artwork the result reads as a blank tile. That matches the
blank notification identity tile while Finder, NSWorkspace, LaunchServices, and
the Notifications settings row all resolve the app.

Added explicit dark-appearance images to the appiconset for every macOS size
(16–1024) using `"appearance": "luminosity", "value": "dark"`. The dark variant
preserves the supplied logo and lifts the navy background/logo slightly for
contrast, so macOS no longer has to derive the foreground itself.

Native retest: with Dark style, install a build whose `Assets.car` includes the
dark renditions and post a fresh notification. If it remains blank, retest once
with Default style to isolate the appearance pipeline from Notification Center's
identity record. Issue 011 stays open.

### Isolation harness added — 2026-12-07

Icon-side changes (transparent logo, full-bleed navy, dark appearance variants)
did not move the blank tile, so `scripts/notif-repro.sh` now builds a minimal
accessory app that posts variants A–E (plain, attachment, KCDBar-shaped content,
fresh bundle ID, and message shape without attachment) using the installed
KCDBar icon assets. This isolates macOS 27 accessory/ad-hoc behaviour from
KCDBar's notification content.

The script prints the icon source build and `Assets.car` AppIcon count so a
release without the dark renditions cannot be mistaken for the new build.
`build-app.sh` now prints `actool` output on failure instead of silently falling
back to the ICNS. Issue 011 remains open pending the repro results.

### Diagnostic report and stale-record cleanup — 2026-12-07

Added `scripts/diagnose-notification-icon.sh` (read-only bundle, icon, catalog,
LaunchServices, usernoted, ncprefs, daemon, and log report) and
`scripts/clean-stale-kcdbar.sh` (lists and, with confirmation, deregisters only
stale KCDBar LaunchServices paths, then re-registers the installed app; deletes
no files). These support the repro matrix without touching global databases or
unrelated app copies.

### Bundle identifier migration — 2026-12-07

The repro result was conclusive: an accessory app with a fresh bundle ID showed
the KCDBar icon for every variant A–E, while the real app stayed blank. The
blank tile is therefore the old bundle-ID notification identity, not the icon,
content shape, or signing class.

With explicit user approval, `CFBundleIdentifier` moved from
`io.github.bethropolis.kcd.KCDBar` to `io.github.bethropolis.kcd.KCDBar.v2`.
Notification permission will be requested again for the new ID; app preferences
and launch-at-login reset. The old notification row and old app copies remain
but are unused; no database was edited.

Remaining native retest: install the new build, allow notifications, post one,
and confirm the leading tile shows KCDBar's icon. Keep issue 011 open until that
is visually confirmed.

### Resolved — 2026-12-07

After migrating `CFBundleIdentifier` to
`io.github.bethropolis.kcd.KCDBar.v2` (build 56, macOS 27.2.1), the user
confirmed the native notification's leading identity tile now shows the KCDBar
logo. The cause was the stale notification identity attached to the old bundle
ID, not the icon asset or notification content. Issue closed.
