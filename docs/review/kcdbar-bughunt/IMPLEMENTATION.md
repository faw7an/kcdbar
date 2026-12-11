# Implementation: bug-hunt fixes (BH-01 … BH-29)

Date: 2026-12-11 · Executor: OpenCode · List: [`docs/bughun.md`](../../bughun.md)
Scope confirmed with the user: Track A + confirmed High/Medium items and
pure-logic Lows; *verify* items get safe partial fixes and stay marked.
"Active device" (user-confirmed): the selected media device, falling back to
the first connected device — used for quick actions, Send File, the menu-bar
drop target, and the panel notification list (BH-02/BH-11).

Track A items (BH-01, 05, 06, 13, 16, 23, pager part of 22) are covered in
[`../kcdbar-smooth-media-device-paging/IMPLEMENTATION.md`](../kcdbar-smooth-media-device-paging/IMPLEMENTATION.md).

## Fixed

| ID | Fix | Where |
|----|-----|-------|
| BH-02 | `DeviceStoreReducer.activeDevice(in:selectedMediaDeviceID:)`; quick actions, Send File importer, panel notifications, and the menu-bar drop target (via `KCDBarModel.selectedMediaDeviceID`, reported by PanelView) all follow the shown device | `DeviceStore.swift`, `PanelView.swift`, `KCDBarApp.swift`; test in `DeviceStoreTests` |
| BH-03 | Transfer lifecycle extracted to `KCDActiveTransferState` (KCDKit): clears on matching complete, on watch interruption / device disconnect for its device, or after 30 s without progress (watchdog in controller). File/security-scope released on every fail path | `QuickActionTransferState.swift`, `QuickActionsController.swift`, `DeviceStore.onWatchInterrupted`; tests in `QuickActionTransferStateTests` |
| BH-04 | Media transport/seek/volume run on their own latest-wins queue (`mediaTarget`/`mediaTask`), never refused by device-action busy or an active send; failures set `error`. Transport buttons no longer disabled by `isPerformingAction` | `QuickActionsController.swift`, `MediaCardView.swift` |
| BH-07 | `showPanel()` returns early (re-fronts) when already open; `installClickMonitors()` removes existing monitors first | `KCDBarApp.swift` |
| BH-08 | `device.disconnected` clears `media` (plus existing sftp/connectedSince clearing); reconnect shows no ghost session | `DeviceStore.swift`; test |
| BH-09 | `connectionGeneration` bumped in `updateSocketPath`; in-flight `establishCommandSession`/`hello()` discard results from a stale generation instead of installing the old-socket connection | `IPCClient.swift` |
| BH-10 | Status button gets `target`/`action` (`togglePanelFromStatusItem`) so VoiceOver/Keyboard/Voice Control can open the panel; drop overlay still handles mouse clicks/drops | `KCDBarApp.swift` |
| BH-12 | Delivered-banner signatures tracked per identifier (`payloadHash`, else title/subtitle/body); unchanged re-posts are `.passive` and silent, changed payloads re-alert; signatures cleared on cancel/dismiss | `NotificationController.swift` |
| BH-15 | Attachment type hint and copied-file extension sniffed from magic bytes (`KCDNotificationAttachmentPolicy.imageType`): PNG/JPEG/GIF/WebP/BMP | `NotificationController.swift`, `NotificationAttachmentPolicy.swift`; test |
| BH-18 | Watch stream buffering `.bufferingNewest(512)` → `.unbounded` so a snapshot/connection item can never be silently dropped | `IPCClient.swift` |
| BH-19 | `NDJSONLineDecoder` caps line length (1 MiB default), discards the oversized line up to the next newline and resumes | `NDJSONLineDecoder.swift`; test |
| BH-20 | Discovery toggle guarded against rapid double-clicks (`isTogglingDiscovery`); `handleConnectionInterrupted()` resets cached discovery state on watch interruption | `PairingController.swift`, `KCDBarApp.swift` wiring |
| BH-26 | `applySocketPath()` restarts the panel-only media watch when the panel is open | `KCDBarApp.swift` |
| BH-27 | Default tap on a forwarded banner opens the panel (`onOpenPanel`) | `NotificationController.swift` |
| BH-28 | Empty screenshot now reports the possible Screen Recording permission cause instead of a bare "cancelled" | `QuickActionsController.swift` |

## Partial / by-design

| ID | State |
|----|-------|
| BH-11 | Resolved by the confirmed active-device model: the panel notification list follows the shown device. A device with no eligible media session still surfaces its notifications only via native banners — accepted product behaviour per the user's selection, not changed. |
| BH-14 | Partial: `state.snapshot` now prunes notifications whose device is absent from the snapshot (orphaned cards). Whether surviving devices' notifications/transfers should also be replaced depends on daemon replay semantics — **still verify natively** against `faw7an/kcd` before claiming full resolution. |
| BH-17 | Launch sweep implemented (`cleanupStaleAttachmentCopies`, >24 h, detached). Whether the system copies attachments (making copies deletable earlier) remains a native check; the sweep bounds accumulation either way. |
| BH-21 | Partial: `clientVersion` now reads `CFBundleShortVersionString` instead of the `"0.1.0"` literal. Local (`git rev-list --count`) vs CI (`GITHUB_RUN_NUMBER`) build numbers intentionally unchanged — CI run numbers drive the Homebrew patch version (`0.1.0.<run>`); unifying risks release versioning and was left alone. |
| BH-22 | Partial: pager path computes `mediaChoices` once per body (Track A); `KCDEventTimestamp` formatters are now shared statics. `decodePayload` still re-encodes JSONValue (bounded, per-event, not hot in practice). |
| BH-24 | Partial: `presentation.isPlaying` now agrees with the bars (any eligible playing session). The 20 Hz timer/image allocation while playing is unchanged — it is the animation mechanism. |
| BH-25 | Not fixed: `.convertFromSnakeCase` still rewrites dictionary keys. Harmless for current daemon keys (no `_` in plugin/signal keys); a correct fix needs per-model key handling and was judged out of proportion for a Low. Revisit if the daemon adds underscore keys. |
| BH-29 | Not fixed (verify): default socket path still derives from the GUI process environment. Needs confirmation of the daemon's LaunchAgent environment; blocked on daemon-side check. Settings socket-path override remains the workaround. |

## Verification

```sh
swift test -c release   # (with the module-cache env used in CI runs)
# → 89 tests in 12 suites passed (67 pre-existing + 22 new covering
#   MediaPagingGesture, QuickActionTransferState, BH-02 active device,
#   BH-08 disconnect, BH-14 prune, BH-24 playing, BH-15 sniffing, BH-19 cap)
./scripts/build-app.sh /tmp/KCDBar.app && codesign --verify --deep --strict /tmp/KCDBar.app  # OK
git diff --check  # OK
```

Native-only behaviour (BH-10 VoiceOver press, BH-12 banner re-alert sound,
BH-27 tap-to-open, BH-28 permission wording, seek/transport during a 60 s
SFTP mount for BH-04, stuck-send recovery against a killed daemon for BH-03)
was **not** exercised on a physical phone session in this pass — record
results in the issue/native-retest flow before claiming those verified.
Pre-existing compiler warnings (unnecessary `await`, async-alternative hint
in `NotificationController`) are untouched.
