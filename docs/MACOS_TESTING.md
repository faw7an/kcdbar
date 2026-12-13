# KCDBar macOS and Device Testing

The release workflow tests KCDKit and builds signed app bundles on native
Apple Silicon and Intel runners. Those checks do not validate a live menu bar,
macOS notification presentation, permissions, or a physical KDE Connect phone.

Install a compatible `kcd` daemon separately and pair a device before testing.
Keep the daemon and app versions recorded in any report.

## Current native checks

Review the app-specific reports under `review/` and open issue files under
`features/issues/` before testing. Important areas include:

- Menu bar connection/discovery state and daemon reconnect.
- One, two, and three media sessions; switch devices, route controls and seek,
  keep paused sessions visible, and disconnect during playback.
- Notification cards, source actions, inline/native replies, dismissal, source
  images, and Notification Center app identity icon.
- Hidden scrollbar while wheel/trackpad scrolling still works.
- SFTP mount/unmount status updates from the daemon; mount itself is owned by
  `kcd` and its tests remain in the daemon repository.
- Reduce Motion/Transparency, VoiceOver and Login Item behavior.

Record exact steps and observed result in the applicable issue/report. Never
include notification sender, body, or message content in diagnostics.

## KCDBar target-device picker (two phones)

Requires two paired phones and a daemon new enough to report the optional
`clipboard_push` result fields (an older daemon must still work, showing the
generic clipboard message):

1. Connect phone A, then phone B, with neither playing media. Confirm the
   picker in the Quick Actions header shows both phones, and choose B.
2. Run Clipboard, Ping, Ring, Send File, Mount/Screenshot against B: each
   reaches B only, and each success message names B (for example "Clipboard
   sent to B", "Pinging B", "Sending 2 files to B").
3. Copy a screenshot into the clipboard and run Clipboard: confirms "Image
   sent to B" with the new daemon; with an empty clipboard, "Clipboard is
   empty".
4. Relaunch KCDBar: B is still the target and the picker shows it checked.
5. Disconnect B: the target falls back to A for actions, the persisted
   choice is not forgotten, and the picker lists B disabled as "Offline".
   Reconnect B: it becomes selectable again without re-picking (the
   remembered choice resumes).
6. Drop a file on the menu-bar icon: it goes to the current target, and the
   drop tooltip/accessibility label names that phone.
7. With only one paired phone (disconnect/unpair the other), confirm the
   picker is hidden entirely and the header height is unchanged.
8. Page the media carousel between two playing phones and confirm the
   target follows the shown device, as before.


## Detailed verification from the implementation history

## KCDBar media, notifications, and volume UI

The media card pages across eligible connected players, with hover arrows plus
horizontal gesture navigation. The media-only watch hydrates each device's
media from its initial snapshot. Notification cards support inline reply with
sending/sent/failed state and retained drafts. Volume feedback uses the original
horizontal lines beside artwork; the floating pill was rolled back at the user's
request. KCDKit tests cover media eligibility, two-device snapshot hydration,
pending-seek reconciliation, reply-state transitions, timestamp parsing, and
snapshot/event behavior; the daemon has a paused-update metadata regression
test. Verify on macOS:

- one/two/three players, always-visible arrows, horizontal paging, Shift+vertical
  paging, plain vertical volume, per-device transport/seek routing, and
  disconnect fallback;
- pausing a controllable session keeps the card and metadata visible even when
  the phone omits `playbackStatus`; Play resumes it. Closing/resetting,
  disconnecting, or unpairing removes it;
- forward/backward seeks move the bar timeline without flickering back to the
  pre-seek position; a phone-originated seek also updates the selected player
  without changing another device;
- notifications with and without reply support, actions, failure retention,
  keyboard send, cancellation, and native Notification Center reply (requires
  notification permission);
- volume up/down, 0/100, horizontal line indicator, rapid scrolling, unsupported
  volume, device switching, and auto-dismissal;
- Reduce Motion/Transparency and the untouched panel areas.

See `review/kcdbar-premium-media-notifications-volume/IMPLEMENTATION.md`
for exact setup and expected results.

## Follow-up implementation verification

The MPRIS remote-state deduplicator now publishes position-only updates when a
phone reports a seek that exceeds normal playback extrapolation drift. This
allows the KCDBar timeline to redraw after seeking without streaming every
ordinary position sample. `CGO_ENABLED=0 go test -p 1 ./...`, Linux amd64 and
Darwin amd64/arm64 `go vet ./...`, and static builds for Linux amd64 and Darwin
amd64/arm64 passed after the change. `git diff --check` passed.
`golangci-lint run` passed with no issues, and
`CGO_ENABLED=0 go test -tags integration -p 1 -count=1 ./internal/integration/...`
passed after stopping the foreground daemon that owns the protocol port. The
KCDBar Swift package tests passed (20 tests); the app and daemon were rebuilt
and relaunched afterward. A fake-backend regression test now covers Music.app
being started after connection: the call event refreshes native player discovery
before deciding which players to pause. Linux behavior remains on the existing
D-Bus/player watcher path.

The SFTP read-only default is platform-specific: macOS defaults to read-only
until writes pass phone testing, while Linux keeps its previous writable
default. Config golden snapshots are split by target OS. The platform-default
table test, full Darwin test suite, Linux/Darwin vet, and static builds passed;
the Linux test binary itself was not run because the local Docker/OrbStack
daemon is unavailable.

At this verification, the daemon reports three connected but unpaired desktop
or phone peers; the previously paired iTel RS4 is offline. The mounted volume
was detached by the prior daemon restart, and a fresh SFTP credential request
timed out. Writable mount behavior, Music.app Automation, and phone-level seek
refresh therefore remain unverified on a live paired device. The SFTP lifecycle
and host-key pinning work above is covered by package tests; live macOS/phone
verification of disconnect cleanup, restart recovery, key rotation, large
transfers, and writes is still pending.

## KCDBar notification center redesign

The notification card now uses real app icons when the daemon has a bounded icon
cache entry, a monogram/system fallback otherwise, a de-duplicated
sender/title/body hierarchy, More/Less for long messages, up to two inline source
actions plus an overflow menu, and an in-flight dismiss state. The daemon
publishes an additive `iconPath`/`iconUpdate` follow-up event so the first card
is not delayed by icon transfer; native Notification Center delivery ignores the
icon-only follow-up.

Pending on macOS with real phone notifications (notification permission
required):

1. Receive notifications from several apps with icon payloads; confirm the icon
   matches the source. Test no-icon/unknown-app fallback, cached re-posts, and a
   changed payload hash refreshing the icon.
2. Test sender/title/body variants, long/multiline text, More/Less, and compact
   truncation.
3. Test reply-capable and non-reply notifications: focus, Return/Escape, empty
   and duplicate prevention, sending, IPC success, failure with retained draft.
4. Test source actions including “Mark as read”; confirm exact action strings
   reach the phone and no read state is invented.
5. Dismiss and remote cancellation; confirm the progress/final states and no
   duplicate native banner or sound from an icon update.
6. Reduce Motion/Transparency, VoiceOver, keyboard order, and unchanged
   non-notification panel areas.

See `review/kcdbar-notification-center-redesign/IMPLEMENTATION.md`.

## KCDBar connection icon (issue 007)

On the rebuilt app, start with the phone disconnected/offline and confirm the
menu-bar glyph, then connect the paired phone. The icon must change to the
connected phone presentation (and battery text when enabled) without opening the
panel first. Disconnect and reconnect again; repeat with a pending incoming or
outgoing pair request present to confirm it no longer masks a connected paired
device. Pair-wise status and the in-panel request controls must both remain
accurate. See
[issue 007](features/issues/007-kcdbar-connection-icon-stays-in-discovery-state.md).

## KCDBar incoming pairing request notifications

Use the rebuilt app, notification permission, and a phone that is not yet paired.

1. Send an incoming pairing request. Confirm one notification titled **Pairing
   request** shows the device name and the phone's verification code exactly,
   with **Accept** and **Deny** actions.
2. Compare the code with the phone and choose Accept from Notification Center.
   Confirm real pairing and that the notification disappears.
3. Send another request and choose Deny. Confirm the phone remains unpaired and
   no success is shown.
4. Tap the notification body. Confirm KCDBar opens the existing in-panel pairing
   controls with the same code.
5. Accept/deny/let a request expire or replace its code, then tap the old
   notification. Confirm the old action cannot accept/reject a newer request.
6. Send requests from two devices. Confirm separate notifications with the
   correct per-device name, code, and actions.
7. Deny notification permission and confirm in-panel pairing still works with no
   repeated permission prompt.
8. Confirm the connected/discovery menu-bar icon updates after pairing and that
   unrelated panel areas are unchanged.

See `review/kcdbar-pairing-request-notifications/IMPLEMENTATION.md`.

### Notification dismiss-button retest (issue 008)

Click a card's X repeatedly: the control must not flicker, change into a
spinner, or reappear before the card exits. The card should dim smoothly once
and leave after the cancellation/removal result; a failed dismiss must leave it
visible and usable with feedback. Recheck hover, keyboard access, VoiceOver, and
the other notification actions. See
[issue 008](features/issues/008-kcdbar-notification-dismiss-button-flickers.md).

## KCDBar authentic notification icons (issue 009)

With the installed app and a paired Android phone:

1. Receive a Snapchat notification that carries an icon. Confirm the actual
   Snapchat icon appears, not the **S** monogram.
2. Let Snapchat update the same notification. Confirm the icon remains, and a
   changed payload/hash refreshes it.
3. Test a notification with no usable icon; confirm the monogram/system fallback
   without any invented logo.
4. Repeat with another icon-capable app; confirm cached reuse on re-posts and no
   duplicate native banner or card age/order reset.
5. If the icon is still missing, capture the Android KDE Connect version,
   Snapchat's per-app image permission, sanitized daemon debug lines
   (`has_payload_hash`, `payload_size`, fetch error), and the KCDBar icon
   path/decode log. Never include message text.

See `review/kcdbar-authentic-notification-icons/IMPLEMENTATION.md` and
[issue 009](features/issues/009-kcdbar-app-notification-icon-falls-back-to-monogram.md).

## KCDBar stale connected state (issue 010)

Start KCDBar while the paired phone is connecting, and repeat with a phone
disconnect/reconnect while KCDBar's watch reconnects. The menu-bar icon and the
panel must both show connected without restarting KCDBar. Ring the Mac from the
phone as an independent proof of the daemon connection, then compare with
`kcd devices`. Confirm notification banners are not duplicated by watch replay.
See [issue 010](features/issues/010-kcdbar-connected-state-stale-watch-race.md).

## Native banner source image (issue 011)

Rebuild KCDBar and capture:

```bash
log stream --level debug --predicate 'process == "KCDBar" AND eventMessage CONTAINS "native notification attachment"'
```

Trigger a notification whose card shows the source icon. Confirm:

1. `native notification attachment created` appears;
2. `delivered native notification attachments 1` appears;
3. the expanded Notification Center entry shows the source image;
4. the transient banner shows the image where macOS supports attachments;
5. the leading app icon remains KCDBar's icon — macOS owns it and it cannot be
   replaced per notification.

If creation fails, report the logged reason. If delivery reports one attachment
but neither banner nor expanded entry shows it, record that as the macOS
presentation limitation. Do not replace KCDBar's global app icon or fabricate a
source logo. See
[issue 011](features/issues/011-kcdbar-native-banner-source-icon-not-visible.md).

## KCDBar hidden panel scrollbar (issue 012)

With short content and with enough notifications to overflow:

1. Confirm no vertical or horizontal scrollbar/indicator is visible.
2. Scroll through the whole panel with mouse wheel and trackpad; content must
   move normally and the indicator must not flash into view.
3. Test with macOS System Settings → Appearance → “Show scroll bars” set to
   both **Automatically** and **Always**.
4. Confirm media paging, buttons, and VoiceOver scrolling still work and no
   unrelated layout changed.

See [issue 012](features/issues/012-kcdbar-scrollbar-visible-on-overflow.md).

## KCDBar notification app-identity icon (issue 011)

The leading icon in a native notification is the posting app identity, resolved
from the KCDBar bundle; the phone image can only be an attachment. The bundle
icon is present. The bundle identifier was migrated once (from
`io.github.bethropolis.kcd.KCDBar` to `io.github.bethropolis.kcd.KCDBar.v2`)
because the old notification identity kept a blank glyph that survived icon and
version changes.

Rebuild and install, then:

1. Launch KCDBar and read the startup log:

   ```bash
   log stream --level debug --predicate 'process == "KCDBar" AND eventMessage CONTAINS "bundle identity"'
   ```

   Confirm `path` is the installed bundle you are testing, `id` is
   `io.github.bethropolis.kcd.KCDBar.v2`, and `iconFile`/`iconResource` are not
   `nil`.
2. Inspect the installed bundle:

   ```bash
   plutil -p ~/Applications/KCDBar.app/Contents/Info.plist
   ls -l ~/Applications/KCDBar.app/Contents/Resources
   codesign --verify --deep --strict ~/Applications/KCDBar.app
   ```

3. Confirm Finder and the Dock show the same KCDBar icon.
4. Trigger a WhatsApp Business and a Snapchat notification. The native popup's
   leading square must show KCDBar's icon, not a blank placeholder and not the
   remote app logo.
5. Expand Notification Center and confirm the source-image attachment is
   visible there or in the banner where macOS supports it. Compare with the
   in-panel card; the card logo is not proof of the native identity icon.
6. Repeat with a notification whose source image is missing/unusable and
   confirm the logged fallback and no blank attachment tile.

See
[`review/kcdbar-native-notification-app-icon/IMPLEMENTATION.md`](review/kcdbar-native-notification-app-icon/IMPLEMENTATION.md).
