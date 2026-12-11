# KCDBar Bug Hunt

Date: 2026-12-11 · Branch: `main` @ `55bb468` · Method: static read of every
file in `Sources/` plus build/release scripts. **Nothing was executed**: no
build, no tests, no native/device runs. Confidence labels say how sure the
reading is; anything marked *verify* needs a native macOS check before a fix is
claimed. Line numbers refer to this commit.

Severity: **H** user-visible breakage or stuck state · **M** wrong/surprising
behaviour or leak · **L** polish, perf, hygiene.
Confidence: **confirmed** (follows directly from the code) · **likely** (depends
on AppKit/SwiftUI behaviour) · **verify** (needs a device/native check).

Fix rule for implementers: one finding per commit where practical, add a
regression test in `Tests/KCDKitTests` whenever the logic can live in `KCDKit`
(move it there if it cannot), and record results in
`docs/review/kcdbar-bughunt/IMPLEMENTATION.md`. Do not touch the notification
identity work (issue 011 is resolved).

## Summary

| ID | Sev | Area | One line |
|----|-----|------|----------|
| BH-01 | H | Carousel | One swipe can page 2+ devices (gesture state dies with each recreated card) |
| BH-02 | H | Panel | Quick actions / Send File target the first connected device, not the device shown |
| BH-03 | H | Quick actions | A missed `share.complete` leaves every action disabled until relaunch |
| BH-04 | H | Media | Seek/transport silently dropped while any other action runs, so the bar "reverts" |
| BH-05 | H | Media | Dragging the seek bar also pages to the next device |
| BH-06 | M | Carousel | Scroll monitor re-installs on view removal and can leak |
| BH-07 | M | App | `showPanel()` re-entry leaks click monitors |
| BH-08 | M | Store | Stale media shown after a device reconnects |
| BH-09 | M | IPC | `updateSocketPath` races an in-flight `hello()` |
| BH-10 | M | A11y | Status item has no action; VoiceOver/keyboard cannot open the panel |
| BH-11 | M | Panel | Notifications of non-selected devices are invisible |
| BH-12 | M | Notifications | Native banner re-alerts on every update of the same notification |
| BH-13 | M | Media | Volume keeps changing after the fingers lift (momentum not filtered) |
| BH-14 | M | Store | Snapshot replaces devices but not notifications/transfers *(verify)* |
| BH-15 | M | Notifications | Attachment type hint is hard-coded to PNG |
| BH-16 | L | Media | Previous album art shown while the next file loads |
| BH-17 | L | Notifications | Copied icon temp files may never be removed *(verify)* |
| BH-18 | L | IPC | Watch stream drops the newest events when the consumer lags |
| BH-19 | L | IPC | NDJSON decoder buffer is unbounded |
| BH-20 | L | Pairing | Discovery toggle is unguarded and its state goes stale |
| BH-21 | L | Release | Version strings hard-coded; local vs CI build numbers differ |
| BH-22 | L | Perf | Repeated sorts/encodes/formatter allocations on hot paths |
| BH-23 | L | Media | Dead `onChange(of: deviceID)` in `MediaCardView` |
| BH-24 | L | Status item | 20 Hz timer + image allocation; "playing" differs between icon and bars |
| BH-25 | L | IPC | `convertFromSnakeCase` also rewrites dictionary keys |
| BH-26 | L | App | Media watch not restarted after socket path change with panel open |
| BH-27 | L | Notifications | Tapping a forwarded banner does nothing |
| BH-28 | L | Actions | Screenshot without Screen Recording permission reports "cancelled" *(verify)* |
| BH-29 | L | IPC | Default socket path depends on env the GUI app may not have *(verify)* |

---

## High

### BH-01 — One swipe can page more than one device (confirmed)
`Views/MediaCardView.swift:62` installs a `MediaSwipeScrollMonitor` **inside each
card**, and `Views/PanelView.swift:134` gives each card `.id(device.id)`, so every
page destroys the card and creates a new one. The per-gesture state
(`pagingTravel`, `didPageInGesture`, `resetTask`, `MediaCardView.swift:565-567`)
lives in the monitor view and is lost on every page. Trackpad inertia
(`momentumPhase`) keeps delivering events for the same gesture; the *new* card's
monitor starts with `didPageInGesture == false`, sees no `.began` phase, and
accumulates 12 pt again, so it pages a second time. With two devices this
ping-pongs A→B→A. The 0.25 s throttle in `PanelView.pageMedia` (`:88`) only masks
it for fast flicks. During the 0.26 s transition both the old and new card exist,
so two monitors are active at once.
**Fix:** one gesture owner above the cards (see
`docs/feature/kcdbar-smooth-media-device-paging.md`); ignore `momentumPhase` for
paging decisions; one page per physical gesture keyed on `NSEvent.phase`.

### BH-02 — Quick actions target the wrong device (confirmed)
`PanelView.swift:422` uses `firstConnectedDevice` for Ring, Clipboard, Ping,
Mount Files, Screenshot, and `:215` for the Send File importer, while the media
card and the notification list follow `selectedMedia` (`:65`, `:80`). Page to
device B's player and tap Ring: device A rings. Send File can send a file to the
phone the user is not looking at.
**Fix:** define one "active device" (selected media device, falling back to first
connected), use it for the quick actions, importer, drop target decision, and
notifications; pure helper + test in `KCDKit`. Product call to confirm in the
brief: should the menu-bar drop target follow it too (`KCDBarApp.swift:63`)?

### BH-03 — Stuck transfer disables every action (confirmed)
`QuickActionsController.activeTransfer` (`Services/QuickActionsController.swift:11`)
is only cleared by a matching `share.complete` (`:147-166`) or a failed
`shareFile` call (`:184-191`). If the daemon restarts, the connection drops, the
event is evicted from the replay window, or the file name in the event differs,
`activeTransfer` stays non-nil forever. `isBusy` (`:21`) then disables all quick
actions and `performMediaRequest` (`:197`) refuses media controls until KCDBar is
relaunched. Security-scoped access and the screenshot temp file are also never
released.
**Fix:** clear/fail the active transfer on watch `.connection(.reconnecting)`,
on `device.disconnected` for its device, and after an inactivity timeout (no
`share.progress` for N seconds); add a reducer-level test.

### BH-04 — Seek and transport silently dropped (confirmed)
`performMediaRequest` returns `false` and does nothing when
`isPerformingAction` or `activeTransfer != nil` (`QuickActionsController.swift:196-198`).
`isPerformingAction` is shared by *all* actions and is also set by each transport
tap, Ping, Ring, a 60 s SFTP mount, etc. A seek released during any of those
returns `false` → `beginPendingSeek` is skipped (`MediaCardView.swift:427`) and the
bar snaps back to the old position. This is a likely remaining cause of issue 003
symptoms and makes transport buttons flicker disabled on every tap
(`MediaCardView.swift:193`).
**Fix:** media actions must not share the exclusive busy flag with SFTP/ping/file
send; give media its own in-flight tracking (latest-wins like `setMediaVolume`)
and surface a failure instead of returning silently.

### BH-05 — Dragging the seek bar also pages devices (likely)
`MediaCardView.swift:66-70` attaches `.simultaneousGesture(DragGesture(minimumDistance: 20))`
to the whole card; the seek bar's own `highPriorityGesture` (`:415`) does not
cancel a parent's *simultaneous* gesture. A horizontal mouse drag of >20 pt along
the seek bar can therefore both seek and call `onMediaPage`, replacing the card
mid-drag. *Verify natively with two devices.*
**Fix:** drop the card-level drag-to-page (the new pager owns paging) or exclude
the seek-bar region.

## Medium

### BH-06 — Scroll monitor can re-install and leak (likely)
`MediaSwipeScrollMonitorView` calls `installMonitor()` from both
`viewDidMoveToSuperview` and `viewDidMoveToWindow` (`MediaCardView.swift:569-577`)
without checking that the view actually has a window/superview. When the view is
removed, `viewWillMove(toWindow: nil)` removes the monitor and then
`viewDidMoveToWindow`/`viewDidMoveToSuperview` run with a nil window/superview and
install a new one. The block only holds `self` weakly, so it stays registered
(returning `event`) after the card is gone: one leaked local monitor per page.
Each adds cost to every scroll event, so paging gets slower the longer the app
runs. *Verify with a counter or Instruments.*
**Fix:** install only when `window != nil`; remove in `viewWillMove(toWindow:)`
and `dismantleNSView`; never install from `viewDidMoveToSuperview`.

### BH-07 — Opening the panel while it is open leaks click monitors (confirmed)
`KCDBarApp.swift:258-272`: `showPanel()` has no `isPanelOpen` guard and calls
`installClickMonitors()` again, overwriting `localClickMonitor`/`globalClickMonitor`
without removing the old ones. `model.notifications.onOpenPanel` (`:148`) calls
`showPanel()` directly, so tapping a pairing banner while the panel is open does
it. `closePanel` then removes only the newest pair.
**Fix:** guard, or call `removeClickMonitors()` first.

### BH-08 — Stale media after reconnect (confirmed)
`DeviceStore.swift:129-137` (`device.disconnected`) clears `connected`,
`connectedSince`, `sftp` but not `media`. On `device.connected` the old
`KCDMediaState` (possibly `isPlaying == true` with an old `posAnchorMs`) becomes
eligible again immediately, so the carousel shows a playing session with a
free-running position until the next `mpris.update` (which may never come for a
closed player).
**Fix:** clear `media` on disconnect (also `connectivity` fields if added), test
in `DeviceStoreTests`.

### BH-09 — `updateSocketPath` races an in-flight `hello()` (likely)
`IPCClient.swift:20-35` cancels `commandSetup` but `establishCommandSession`
(`:179-207`) ignores cancellation and unconditionally does
`commandConnection = connection`. A setup that was already past `openConnection`
completes against the **old** socket, sets `commandConnection`/`helloResponse`,
and later commands go to the old path. `hello()` (`:60-62`) also writes
`helloResponse` after the await even if the path changed.
**Fix:** capture a generation counter at start; discard the result if it changed.

### BH-10 — Status item not operable by VoiceOver/keyboard (confirmed)
`KCDBarApp.swift:170-186` adds a `KCDStatusDropView` over the button that handles
`mouseDown` only; `button.action`/`target` are never set (grep confirms). An
accessibility press (VoiceOver, Full Keyboard Access, Voice Control) on the
status item does nothing, and right-click/ctrl-click is ignored.
**Fix:** set `button.target/action` to `togglePanel` (keep the overlay for drops
only, or `hitTest` it away for clicks).

### BH-11 — Other devices' notifications are invisible (confirmed)
`PanelView.swift:80-83` filters notifications by the *selected media device* (or
the first connected one). A device without an eligible media session is never
selectable, so its notifications never appear in the panel while another device
is shown. Only native banners show them.
**Fix:** decide the intended model (all devices grouped, or active device with a
visible switcher) and document it in the brief; part of BH-02's "active device".

### BH-12 — Same notification re-alerts every update (likely)
`NotificationController.swift:437-469` posts with a stable identifier and
`content.sound = .default` for every non-silent `notification` event. Android
re-posts ongoing/updated notifications (progress, messaging bundles) with the
same id; each re-post replaces the banner and plays the sound again.
**Fix:** after the first delivery use `UNNotificationInterruptionLevel.passive`
or a silent replacement unless title/text changed; compare `payloadHash`/body.

### BH-13 — Volume overshoot from scroll momentum (likely)
`VolumeScrollView.scrollWheel` forwards `event.deltaY` for every event including
`momentumPhase` ones (`MediaCardView.swift:537-542`), and `adjustVolume` scales
`abs(delta) * 2` per event (`:295`). A trackpad flick keeps changing volume after
the fingers lift and can slam to 0/100.
**Fix:** ignore momentum events (or cap total travel per gesture) and clamp step
size; test the pure step function.

### BH-14 — Snapshot does not reset notifications/transfers (verify)
`DeviceStore.swift:113-115` replaces `devices` on `state.snapshot` but leaves
`notifications` and `transfers` untouched. If a notification is canceled while
the watch is down (or `since` falls out of the replay window → `stream.gap`),
the card stays in the panel and is never removed. Confirm with the daemon whether
snapshots/handles replay current notifications; if so, replace them too.

### BH-15 — Attachment type hint always PNG (confirmed)
`NotificationController.swift:375-386` passes `public.png` and names the copy
`.png` (`:391`) regardless of the real image type. `KCDNotificationAttachmentPolicy`
(≤1 MB, regular file) does not check the format, so a JPEG/WebP icon fails
attachment validation and falls back to the grey monogram while the in-panel card
(NSImage) renders it fine. Sniff the type (ImageIO) and set the hint/extension.

## Low

- **BH-16 — Stale artwork** (`MediaCardView.swift:637,652-659`): `localImage` is not
  cleared when `source` changes, so the previous track's art stays visible until
  the new file finishes loading. Clear first, or key the view on `source`.
- **BH-17 — Temp icon files** (`NotificationController.swift:390-399,426-434`): every
  notification writes a copy under `temporaryDirectory`. If
  `UNNotificationAttachment` copies rather than moves, these accumulate. *Verify*
  by counting `kcd-native-icon-*` after a day; add cleanup on launch.
- **BH-18 — Dropped events** (`IPCClient.swift:173`): `.bufferingNewest(512)` silently
  drops *newest* items when the consumer lags, which can lose a `state.snapshot`
  or `.connection` item and leave the UI stale with no resync. Prefer unbounded or
  force a resync when the buffer overflows.
- **BH-19 — Unbounded line buffer** (`KCDKit/NDJSONLineDecoder.swift`): no maximum
  line length; a peer that never sends `\n` grows memory without bound. Cap and
  reset/reconnect.
- **BH-20 — Discovery toggle** (`PairingController.swift:20-33`): not guarded
  against rapid double-clicks (two in-flight toggles race), and `isDiscovering`
  is never reset on daemon restart/reconnect, so the button label can be wrong.
- **BH-21 — Versions** (`IPCClient.swift:187`, `release.yml`, `build-app.sh`):
  `clientVersion` is a literal `"0.1.0"`; main-branch builds always report
  `0.1.0`; local builds use `git rev-list --count` for `CFBundleVersion` while CI
  uses `GITHUB_RUN_NUMBER`, so a local build can look *newer* than a release.
  Read version from the bundle; pick one monotonic source.
- **BH-22 — Hot-path cost**: `PanelView` recomputes `mediaChoices` (sort + filter)
  ~6× per body (`:61-78,132,182,194`); `KCDEventTimestamp.date` allocates two
  `ISO8601DateFormatter`s per call (`IPCModels.swift:104-112`);
  `decodePayload` re-encodes the whole `JSONValue` and decodes it for each
  attempt (`:95-98`, up to 3× for `device.connected`). Compute once per body,
  cache formatters, decode payloads from raw bytes.
- **BH-23 — Dead code** (`MediaCardView.swift:86-93`): `onChange(of: deviceID)`
  never fires because the card is recreated by `.id(device.id)`; the reset logic
  it carries is implicit. Remove or make identity explicit when the pager lands.
- **BH-24 — Status item** (`KCDBarApp.swift:477-494`, `DeviceStore.swift:296`): the
  20 Hz timer allocates a new `NSImage` each tick plus a `Task` hop, for as long
  as anything plays (even with the panel closed); the icon/`presentation.isPlaying`
  use only the *first* device's media while the bars use *any* playing device.
- **BH-25 — Snake-case strategy** (`IPCModels.swift:442-447`): `.convertFromSnakeCase`
  also rewrites dictionary keys (e.g. `JSONValue.object`, `signalStrengths`,
  `plugins`), so a key containing `_` is mangled. Harmless today; breaks silently
  if the daemon adds such keys.
- **BH-26 — Panel open + path change** (`KCDBarApp.swift:76-81`): `restart` calls
  `stopMediaWatch()` and nothing restarts it while the panel is open, so media
  stops updating until the panel is reopened.
- **BH-27 — Banner tap** (`NotificationController.swift:191-227`): the default action
  on a forwarded banner is ignored; consider `onOpenPanel`.
- **BH-28 — Screenshot** (`QuickActionsController.swift:88-95`): without Screen
  Recording permission `screencapture` can exit 0 with an empty file, reported as
  "Screenshot cancelled". *Verify* and word the message accordingly.
- **BH-29 — Socket path** (`IPCClient.swift:37-51`): `XDG_RUNTIME_DIR`/`KCD_INSTANCE`
  are read from the GUI process environment, which differs from the LaunchAgent's.
  If the daemon was configured with either, KCDBar looks at the wrong socket.
  Confirm the daemon's own default derivation and document the Settings override.

## Test gaps worth closing

- `QuickActionsController` has no tests (BH-02/03/04); extract its queue/busy
  state machine into `KCDKit`.
- No test covers disconnect-clears-media (BH-08), snapshot vs notifications
  (BH-14), or momentum/phase handling (BH-01/13). Model the scroll-gesture state
  machine as a pure type fed with `(delta, phase, momentumPhase, timestamp)`.
- Native-only checks stay in `docs/MACOS_TESTING.md`; do not mark them passed
  without a device.
