# Implementation: KCDBar target-device picker

Implemented from `docs/feature/kcdbar-target-device-picker.md` steps 1–6 and 8.
Step 7 (Option-click per-action override) was skipped as instructed.

## What changed

- **KCDKit resolver** (`Sources/KCDKit/DeviceStore.swift`): added
  `DeviceStoreReducer.targetDevice(in:selectedID:)` — the selected device wins
  when it is paired and connected (media eligibility no longer gates it);
  otherwise the first connected device; nil when none is connected.
  `activeDevice(in:selectedMediaDeviceID:)` is now a thin wrapper delegating
  to it (doc comment updated). `KCDMediaSelection` and paging are untouched.
- **Transport**: `KCDDeviceSummary` now decodes the optional `transport`
  string the daemon snapshot already sends (`"tcp"`/`"bluetooth"`), used only
  for the picker icon.
- **Clipboard result** (`IPCModels.swift`, `IPCClient.swift`):
  `KCDClipboardPushResult {kind, file, deviceID, deviceName}` with
  `KCDClipboardPushKind` (`text`/`image`/`none`); unknown or absent data
  decodes as a plain text push, so an older daemon keeps working.
  `IPCClient.clipboardPush(deviceID:)` issues the same request as before and
  interprets the optional response data. Request shape is unchanged.
- **Persistence** (`KCDBarPreferences.swift`): `targetDeviceID` (UserDefaults
  key `targetDeviceID`), mirroring the existing `String` preference pattern.
  It is never cleared on disconnect; resolution falls back instead.
- **App model** (`KCDBarApp.swift`): removed `selectedMediaDeviceID`;
  `selectedTargetDeviceID` is `@Published`, initialized from preferences and
  written back on change. `dropTargetDevice` uses `targetDevice`. The drop
  view tooltip and accessibility label now name the current target
  ("Drop files to send to X"), refreshed in `updateStatusButton` on every
  model/store change, with the old generic text as the nil fallback.
  Dropped files pass the captured device name to the send path.
- **Panel** (`PanelView.swift`): the panel has no `@EnvironmentObject`; the
  root view passes plain values plus callbacks down (existing pattern).
  PanelView now receives `selectedTargetDeviceID` and
  `onTargetDeviceSelected` from `KCDBarModel` and keeps no selection state of
  its own. Paging the carousel writes the shared selection through the
  callback (gestures, animations, and `MediaPagerScrollView` untouched); the
  old media-id write-back that clobbered a non-media selection was removed —
  the carousel resolves its display selection from the shared target without
  mutating it. A picker `Menu` sits in the Quick Actions header left of the
  chevron: phone icon, target name, chevron; hidden when at most one paired
  device exists; items follow `orderedPairedDevices` with checkmark on the
  resolved target, transport icon (bluetooth/wifi when reported), battery %
  when present, and offline devices disabled with "Offline". Accessibility
  label is "Send to, <name>"; the header row keeps a constant 28pt height.
  Quick-action buttons pass the captured device name; Ring reports
  "Ringing X" and Ping "Pinging X" (generic fallbacks retained). Button
  `.help` now reads "Send <action> to <device>". Recent Activity rows show
  the device name (looked up from current devices by the row's device ID)
  only when more than one phone is paired.
- **Quick actions controller** (`QuickActionsController.swift`):
  `perform` gained a `deviceName` parameter; `clipboard_push` routes through
  `clipboardPush` and maps the result — text "Clipboard sent to X", image
  "Image sent to X", none "Clipboard is empty" — with name precedence
  daemon-reported > captured-at-action-time > generic old message.
  `sendFiles` seeds "Sending N file(s) to X" (1 file singular) and per-file
  progress/completion messages name the captured device. `toggleSFTP` and
  `captureScreenshot` gained `deviceName` and name the device in their
  messages. No notification/clipboard content or media titles are logged.

## Tests

Baseline was 89 tests / 12 suites. Added 10 tests (99 / 13 suites, all passing):

- `DeviceStoreTests`: selected connected device with no eligible media (the
  reported bug), selected offline → fallback, unpaired/unknown ID →
  fallback, no devices / nothing connected → nil, no selection → first
  connected. The pre-existing BH-02 `activeDevice` test was kept and
  annotated: its three expectations still hold because the selected device
  is paired+connected, so it now passes under target semantics instead of
  media-eligibility semantics. `KCDMediaSelection` and paging tests are
  unchanged and green.
- `IPCClientTests` (`ClipboardPushResultTests`): text/image/none fixture
  decoding, absent data and empty object → text, unknown kind → text, and
  decoding through a `JSONValue` response payload.

## Verification actually run

```sh
CLANG_MODULE_CACHE_PATH=/private/var/folders/wr/11z9rgx12cb1nc486bpmqwmw0000gn/T/opencode/kcdbar-swift-module-cache SWIFTPM_MODULECACHE_OVERRIDE=/private/var/folders/wr/11z9rgx12cb1nc486bpmqwmw0000gn/T/opencode/kcdbar-swift-module-cache swift test -c release --cache-path /private/var/folders/wr/11z9rgx12cb1nc486bpmqwmw0000gn/T/opencode/kcdbar-swiftpm-cache
# → "Test run with 99 tests in 13 suites passed"

./scripts/build-app.sh /private/var/folders/wr/11z9rgx12cb1nc486bpmqwmw0000gn/T/opencode/KCDBar.app && codesign --verify --deep --strict /private/var/folders/wr/11z9rgx12cb1nc486bpmqwmw0000gn/T/opencode/KCDBar.app
# → Build complete!; codesign verified (exit 0). Warnings shown are pre-existing
#   (IPCClient await marker, NotificationController/NotificationCardView Sendable).

git diff --check
# → clean (exit 0)
```

The primary agent re-ran the same swift test, build-app, codesign, and
`git diff --check` commands after integration on 2026-12-13 with identical
results (99 tests / 13 suites passed; build complete; signature verified).

No sandbox_apply errors occurred. Native two-phone checks (picker with two
physical phones, clipboard image push against the updated daemon, menu-bar
drop, relaunch persistence) are **blocked for automation** and were not run;
the checklist is in `docs/MACOS_TESTING.md`.

## Constraints honored

No bundle-identifier, IPC-request, or release-script changes; no new
dependencies; `bridge.md`/`handoff.md` untouched (the pre-existing dirty
`bridge.md` entry and untracked plan file were preserved); no commit/push.
