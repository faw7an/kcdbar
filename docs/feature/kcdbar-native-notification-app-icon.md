# Fix KCDBar native notification application icon

Status: OpenCode investigation and implementation task  
Scope: Fix only the missing/blank icon shown by the desktop notification popup.

## Updated direction — supplied KCDBar logo and user's screenshot (2026-12-06)

The user supplied a new screenshot: the left identity square in the native
WhatsApp Business banner is still a generic blank tile, while the notification
shows the user's KCDBar logo elsewhere in the updated app. The approved KCDBar
logo is now packaged as `Resources/AppIcon.icns`, and `Info.plist` names it via
`CFBundleIconFile`; `scripts/build-app.sh` copies it into the app bundle. The
latest `main` push built successfully on arm64 and Intel and published
Homebrew release 0.1.0.15. Therefore, the old hypothesis that the source tree
has no app icon is stale. OpenCode must check the exact app bundle and process
that produced the screenshot, and verify macOS resolves the installed app icon.

Answer to the user's question: macOS owns the leading banner identity slot and
uses the posting app's icon. KCDBar's own logo belongs there and should be
resolvable from its bundle; the screenshot's blank tile is not an inherent
limitation on displaying KCDBar's own icon. Ordinary `UNNotificationContent`
cannot replace that icon per notification with WhatsApp's or another forwarded
app's logo. Source artwork remains a separate `UNNotificationAttachment` and
may appear in notification content/expanded Notification Center according to
macOS presentation.

Apple documents Communication Notifications using `INSendMessageIntent` and
`UNNotificationContent.updating(from:)`, which can present a sender avatar for
real messaging interactions. This is not a general forwarded-notification
icon API: it requires the Communications Notifications capability/entitlement,
intent donation, and message-oriented semantics. KCDBar is an ad-hoc signed,
non-notarized utility and has no provisioned capability. Do not implement this
path, pretend arbitrary notifications are conversations, or promise it works
with the current free-account distribution. Reference:
[Apple: Implementing Communication Notifications](https://developer.apple.com/documentation/usernotifications/implementing-communication-notifications).

### OpenCode implementation plan

1. Inspect the exact installed app path and running KCDBar process associated
   with the user's screenshot. Check for duplicate app copies and stale
   processes; do not infer the tested bundle from the repository build.
2. Verify the installed bundle's `CFBundleIdentifier`, `CFBundleIconFile`,
   `Contents/Resources/AppIcon.icns`, executable, and signature. Compare these
   with the current source build and Homebrew-installed app. Confirm Finder/Dock
   resolves the same app icon.
3. If metadata/resource packaging is missing or incorrect, fix only the
   responsible bundle/build/install path, rebuild, install, and verify the
   final bundle. Do not change notification content or use a custom popup.
4. If the installed bundle is correct but only Notification Center remains
   blank, investigate macOS app-icon/notification identity caching and test a
   fresh notification after relaunch/reinstall as appropriate. Do not clear
   global notification databases or alter system settings.
5. On native macOS, capture a new banner and expanded Notification Center
   entry. Confirm the left slot shows KCDBar's own logo; separately record
   whether the remote source image appears as an attachment. Never describe
   KCDBar's icon as the WhatsApp/source-app logo.
6. Keep issue 011 open until this exact installed build is visually verified.
   Update its history and the implementation report with bundle paths,
   sanitized diagnostics, commands, and any remaining macOS presentation limit.

Codex has not implemented app code here; this brief and `bridge.md` are the
handoff for OpenCode.

### Follow-up evidence from the user's macOS rebuild (2026-12-06)

The user rebuilt the app and reports the banner still shows a blank tile. A
read-only inspection of that installed app found:

- Path: `~/Applications/KCDBar.app`; `CFBundleVersion=48`; the running process
  is `/Users/faw7an/Applications/KCDBar.app/Contents/MacOS/KCDBar` (PID 58022
  at inspection time).
- `CFBundleIconFile=AppIcon.icns` and `CFBundleIconName=AppIcon` are present.
- `Contents/Resources/AppIcon.icns` and a 1,049,480-byte `Assets.car` are
  present. `assetutil --info` lists the `AppIcon` rendition at 16, 32, 64, 128,
  256, 512, and 1024 px (including 2x sizes).
- `codesign --verify --deep --strict ~/Applications/KCDBar.app` passed.
- LaunchServices has a current registration for this exact path and version 48,
  with `supports-asset-catalog`, `iconName: AppIcon`, and the expected ICNS
  path. `NSWorkspace.shared.icon(forFile:)` also returned a rendered icon for
  this app.
- LaunchServices additionally lists same-bundle-ID copies under `~/.Trash`,
  AppTranslocation paths, and a mounted `/Volumes/KCDBar/KCDBar.app`. These
  registrations are evidence of competing app identities, not yet proof of
  the notification's selected icon source.

The icon is therefore present in the running bundle and LaunchServices can
resolve an icon for that path. The remaining discrepancy is specific to what
Notification Center displays. OpenCode should next inspect whether its icon
association is bound to a stale/duplicate registration or to a cached
notification identity, and test with the exact installed app after isolating
the active copy. Avoid deleting unrelated app copies, clearing system-wide
LaunchServices/Notification Center databases, or restarting system services
without a targeted diagnosis. Record the banner and expanded Notification
Center behavior separately; no visual retest was performed by Codex in this
follow-up.

### Root cause found — macOS 26 squircle jail (2026-12-06)

The v48 bundle already had `AppIcon.icns`, `Assets.car`,
`CFBundleIconName=AppIcon`, a valid signature, and a correct LaunchServices
registration, but the notification identity tile was still blank. The shipped
icon was the free-form laptop/phone logo on a transparent canvas.

macOS 26 forces app icons into the system squircle. Free-form/transparent
artwork is shrunk and composited onto a gray rounded tile (“squircle jail”);
in the tiny notification identity slot that reads as a blank/generic tile. The
supplied artwork originally had a full-bleed dark rounded card — the compliant
background — and removing it for transparency is what triggered the jail.

A LaunchServices dump also showed five stale `CFBundleVersion=1` registrations
(mounted DMG, AppTranslocation, `~`, another copy), one with no icon keys, in
addition to the correct v48 record. Default resolution still pointed at the
correct app, so the jail is the primary cause; the stale records are a
secondary cleanup target if the new build still shows the old tile.

The fix regenerates the icon with the logo on a full-bleed dark-navy gradient.
The appiconset PNGs are fully opaque squares so macOS 26 masks them to its
squircle; the ICNS keeps a full-canvas rounded card for the legacy path. Native
verification is still required on the exact installed build.

## Confirmed presentation architecture

The current remote notification popup is delivered through
`UNUserNotificationCenter` by `NotificationController`; it is not a custom
SwiftUI notification window or KCDBar `NSPanel`. KCDBar's in-panel
`NotificationCardView` is a separate SwiftUI rendering path and already reads
the phone-provided `appIconPath`.

Native macOS owns the leading notification application identity icon. It
represents the app that posted the notification (KCDBar), not WhatsApp,
Snapchat, or another remote source app. `UNNotificationAttachment` is the
supported content attachment path for source artwork; it does not override the
system-owned app identity icon.

Earlier investigation evidence (recheck against current checkout and built app):

- `NotificationController.post(_:)` creates a `UNMutableNotificationContent`
  and attaches an image made from the notification's source `appIconPath`.
- Attachment input is staged by `copiedAttachmentURL(from:)`; the code logs
  attachment creation/delivery and creates a monogram attachment only if the
  real source image is missing/unusable.
- Earlier versions lacked icon metadata/resource. The current checkout instead
  has `Resources/AppIcon.icns`, `CFBundleIconFile=AppIcon.icns`, and a
  `scripts/build-app.sh` copy step. Verify these and the final installed bundle;
  do not repeat the obsolete missing-source-icon diagnosis.

The user reports the in-app card has its source app image, but the desktop popup
shows a blank placeholder. Identify whether the blank square is the native
KCDBar application identity icon or the source-image attachment area. Do not
assume these are the same surface.

## Concrete Snapchat event supplied by the user

The user supplied a notification event with `appName: "Snapchat"`,
`iconUpdate: true`, and `payloadHash:
eab7b4abdf74e9fa316635954f65657a`. The notification ID contains the Android
package `com.snapchat.android`. Its resolved path on the user's Mac was
`/var/folders/wr/11z9rgx12cb1nc486bpmqwmw0000gn/T/kcd-notif-icons-2297955330/eab7b4abdf74e9fa316635954f65657a.png`.
Codex inspected that file: it is a valid 76×76 RGBA PNG showing a generic green
person silhouette, not the Snapchat launcher/application logo. The path is in
the user's Mac temp directory and is not expected to be accessible in OpenCode's
Linux container; use the recorded observation rather than assuming the file is
present there.

Trace how this image was selected on the phone and fetched/cached by the daemon.
Determine whether the existing KDE Connect notification protocol provides the
source application's launcher icon separately from the notification image.
The visible in-panel icon and native attachment can be faithfully displaying
the provided bytes and still not be the app logo the user requested. Do not
label this case successful source-app icon delivery. The package name is
available in this sample's notification ID but is Android identity, not a
macOS bundle identifier; do not pass it to `NSWorkspace` as if it identified a
Mac application. If the phone protocol does not provide the launcher icon,
report the exact sender/protocol change needed rather than mapping app names to
invented logos or claiming the existing generic silhouette is correct.

## Read first

Read `AGENTS.md`, `handoff.md`, `bridge.md`, issue
[`011-kcdbar-native-banner-source-icon-not-visible.md`](../features/issues/011-kcdbar-native-banner-source-icon-not-visible.md),
and the icon implementation report
[`kcdbar-authentic-notification-icons/IMPLEMENTATION.md`](../review/kcdbar-authentic-notification-icons/IMPLEMENTATION.md).
The prior combined scrollbar/icon task is superseded for this work: scrollbar
behavior is explicitly out of scope here and remains tracked separately as
issue 012.

## Investigation

1. Reconfirm the popup source in the running build: trace remote notification
   events through `NotificationController.handle`, `postWhenIconReady`,
   `notificationAttachment`, and `post`; identify whether any other code path
   posts these popups. Do not implement a custom popup.
2. Inspect the built and installed `.app` bundle, not just source files:
   `Info.plist`, icon resource/catalog, code signature, bundle identifier,
   executable path, and the process currently delivering notifications.
   Confirm that the opened app bundle is the one being tested and that stale
   KCDBar processes or duplicate app copies are not responsible.
3. Determine what the screenshot's blank square represents. Record separately:
   - the system-owned KCDBar application identity icon;
   - the remote source application's attached image shown in notification
     content, when macOS chooses to render it.
4. Trace actual source data from card to native notification. Log only
   sanitized diagnostics: source app name, source bundle identifier if the
   event actually provides one, resolved application URL if lookup is used,
   source image path validity, image dimensions, attachment copy/creation
   result, delivered attachment count, and which actual image surface the OS
   displays. Never log notification title/body, sender, or reply content.
5. Inspect existing app identity artwork before adding configuration. Do not
   invent, scrape, or silently substitute a brand icon. If no approved KCDBar
   icon asset exists, record this as a missing project asset and request/propose
   a concrete asset requirement instead of fabricating one.

## Implementation requirements

- Do not build a custom popup and do not use `NSWorkspace`/running-app icon
  lookup for the native leading icon. The system chooses that icon from the
  posting app bundle; use the remote source image only as supported notification
  content attachment.
- If the actual built bundle lacks valid app icon metadata/resources, wire the
  existing approved KCDBar app icon into the asset catalog/bundle and build
  configuration. Ensure install/build scripts copy/compile it into the final
  `.app`, and verify the installed bundle's icon metadata/resource and code
  signature. If no approved artwork exists, do not create a placeholder logo;
  document the blocker clearly.
- Keep source app image attachment using the actual notification-provided image
  already used by the in-panel card. Do not map app names to hardcoded logos or
  scrape the network. Preserve staging/copy ownership so posting cannot move or
  delete the daemon's cache image.
- Keep any requested fallback limited to genuinely missing/unusable remote
  image data. Identify it as a fallback in diagnostics; never count it as
  authentic source icon delivery. Do not claim that fallback changes the
  system-owned KCDBar identity icon.
- Do not change notification card styling, reply controls, mark-as-read,
  actions, scrollbar behavior, media, volume, Quick Actions, devices, Settings,
  or any other application layout.

## Acceptance and verification

Linux container work: inspect and update build resources/scripts, run all
relevant Linux-capable checks, and report actual results. Native notification
appearance and app bundle icon resolution must be verified on macOS; do not
claim those passed in Linux.

On macOS, with the exact installed bundle/process under test:

1. Inspect the app's effective icon in Finder/Dock and the bundle's
   `Info.plist`/resource contents. Confirm native notifications identify KCDBar
   with its configured app icon rather than a blank placeholder.
2. Trigger WhatsApp Business and Snapchat notifications. Confirm the native
   popup identifies KCDBar as the posting app and inspect both transient banner
   and expanded Notification Center for the source-image attachment. Compare
   with the matching in-panel card.
3. Verify source icon path, decode dimensions, staged-copy success, and delivered
   attachment count using sanitized logs; never include message text.
4. Repeat notifications and test missing/unusable source image. Confirm no
   blank attachment tile where fallback is explicitly used, no duplicate
   banner/sound, and no loss of cached icon for the in-panel card.
5. If macOS does not expose attachments in the transient banner, record the
   actual system boundary and whether expanded Notification Center exposes it.
   Do not call the OS-owned leading icon a remote-source icon.

Before review, update issue 011 and create
`docs/review/kcdbar-native-notification-app-icon/IMPLEMENTATION.md` with the
actual root cause, bundle inspection evidence, files changed, checks run, and
native verification still pending. Keep issue 011 open until the user confirms
the installed app and popup behavior. Do not push or merge.

## Latest release retest — 0.1.0.17 still blank (2026-12-06)

The user installed Homebrew 0.1.0.17 and reports no change. On the user's Mac,
`/Applications/KCDBar.app` build 17 is running; codesign verification passes,
`Assets.car` contains ten AppIcon renditions, the full-bleed ICNS is installed,
LaunchServices records `iconName=AppIcon`, and
`NSWorkspace.urlForApplication(withBundleIdentifier:)` selects
`/Applications/KCDBar.app`. `NSWorkspace.icon(forFile:)` renders the KCDBar
logo. The macOS version is 27.2.1 (26B131). The usernoted app table includes
the expected KCDBar bundle identifier.

These checks confirm the app asset and normal LaunchServices lookup; they do
not confirm which icon Notification Center paints. The prior “squircle jail”
theory was not sufficient: the full-bleed release still has a blank banner
tile. Do not call that theory the root cause. OpenCode should focus on
macOS 27.2.1's app-specific notification identity/permission record and test a
reversible KCDBar-only notification refresh. Avoid resetting shared databases
or changing global system services. A code workaround needs a minimal native
repro first. Keep issue 011 open.

## Dark icon style found (2026-12-06)

The retest Mac runs with `Appearance → Icon & widget style` set to **Dark**. The
appiconset had only default images, so macOS auto-segmented the flat navy bitmap
to synthesize the dark appearance; for this artwork that reads as a blank tile.
Finder, `NSWorkspace`, LaunchServices, and the Notifications settings row all
resolve the app, so the appearance-derived glyph is the missing piece.

Explicit dark-appearance images now exist in `AppIcon.appiconset` for every
macOS size (16–1024) using `"appearance": "luminosity", "value": "dark"`. Native
verification: install a build whose `Assets.car` contains them with Dark style
selected, then post a fresh notification. If it still fails, repeat once with
Default style to separate the appearance pipeline from Notification Center's
identity record.

## Bundle identifier migration (2026-12-07)

The repro showed the icon for every content variant under a fresh bundle ID, so
the blank tile was the old bundle-ID notification identity. With explicit user
approval, the identifier moved to
`io.github.bethropolis.kcd.KCDBar.v2`. Notification permission is requested
again; preferences and launch-at-login reset. The old identity remains unused
and no notification database was edited.
