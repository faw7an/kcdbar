# KCDBar: choose which phone quick actions target

Daemon-side companion: `../kcd/docs/plans/device-targeting.md` (adds optional `deviceId`/`deviceName` and `kind:"none"` to the `clipboard_push` response; additive).

## Problem (user report 2026-12-13)
With two phones connected, Quick Actions (Ring, Clipboard, Send File, Ping, Mount, Screenshot), the menu-bar drop target and the notification list all act on the **first connected** phone, and the user cannot choose another.

## Root cause (code)
- `Sources/KCDKit/DeviceStore.swift` `DeviceStoreReducer.activeDevice(in:selectedMediaDeviceID:)`: target = the selected **media-carousel** device if it is still an eligible media choice, else `firstConnectedDevice`.
- `orderedPairedDevices` sorts connected devices by `connectedSince` ascending, so "first" = the phone that connected earliest.
- The only way to change the target is paging the media carousel (`PanelView.pageMedia`), and `mediaChoices` only contains devices with eligible media (title + player). A phone with nothing playing is not in the carousel, so it can never be selected.
- Feedback strings (`"Clipboard sent"`, `"Ping sent"`, `"Phone is ringing"`) never name the phone; buttons show it only as a tooltip (`.help`).
- Same resolver feeds `KCDBarApp.dropTargetDevice` (menu-bar drop), `PanelView.activeDevice`, `selectedDeviceNotifications`, and the drop tooltip text "Drop files to send to the connected phone".

## Design
One explicit **target device** concept, visible and user-controlled, replacing the implicit media-selection coupling.

1. **State**: `selectedTargetDeviceID: String?` owned by the app model (`KCDBarApp.swift` `KCDBarModel`), persisted in `KCDBarPreferences` (UserDefaults key `targetDeviceID`; `Services/KCDBarPreferences.swift`). Replaces the `@State selectedMediaDeviceID` in `PanelView` as the single source of truth; the media carousel reads and writes it (paging selects that phone as target, preserving current behavior).
2. **Resolution rule** (`KCDKit`, pure, unit-tested): `DeviceStoreReducer.targetDevice(in:selectedID:)`:
   - selectedID is a paired **connected** device → it;
   - else most recently *used* connected device if stored (`lastUsedTargetID`)… keep simpler: else the first connected device (existing ordering);
   - none → nil (actions disabled, label "No connected phone").
   Never silently retarget while a transfer is in flight (`QuickActionTransferState` pins the device id for the whole transfer).
3. **Picker UI** (`PanelView.quickActionsSection` header): a compact menu control left of the existing chevron: `[phone icon] itel RS4 ▾`. Menu lists every paired device (name, battery %, transport icon Wi-Fi/Bluetooth), connected ones selectable with a checkmark on the current target, offline ones disabled with "Offline". Hidden entirely when only one paired device exists (no clutter). Keyboard accessible, VoiceOver label "Send to, itel RS4".
4. **Always say who**: success messages become `"Clipboard sent to itel RS4"`, `"Image sent to itel RS4"`, `"Pinging itel RS4"`, `"Ringing itel RS4"`, file sends "Sending 2 files to itel RS4"; the Recent Activity rows show the device name when more than one phone is paired. Use the name captured at action time (not looked up after the fact).
5. **Menu-bar drop target**: tooltip and accessibility label become dynamic, `Drop files to send to itel RS4` (`KCDBarApp.swift` ~L207/L211); update when the target changes.
6. **Clipboard result handling**: `IPCClient.deviceAction("clipboard_push")` currently discards data. Add `IPCClient.clipboardPush(deviceID:) -> KCDClipboardPushResult {kind, file, deviceName}` (`IPCClient.swift`, `IPCModels.swift`, decode tolerant of absent data = text). Map `kind` → message: text "Clipboard sent to X", image "Image sent to X", none "Clipboard is empty". Falls back to the current message against an older daemon (no data).
7. **Per-action override (stretch, optional)**: Option-click on a quick action opens the same device menu for that single action. Skip unless the user wants it.
8. **Settings**: none needed. Preference is remembered but never overrides a disconnected target.

## Files to change
- `Sources/KCDKit/DeviceStore.swift`: add `targetDevice(in:selectedID:)`; keep `activeDevice` as a thin wrapper (callers/tests) or migrate callers; `Tests/KCDKitTests/…` new cases: selected connected, selected offline → fallback, no devices, media choice absent but target selected (the reported bug), ordering unchanged.
- `Sources/KCDKit/IPCClient.swift`, `IPCModels.swift`: `clipboardPush` result + tests with fixture JSON for text (no data), image, none.
- `Sources/KCDBar/Services/KCDBarPreferences.swift`: persisted `targetDeviceID`.
- `Sources/KCDBar/KCDBarApp.swift`: hold the selection, `dropTargetDevice` uses `targetDevice`, dynamic tooltips.
- `Sources/KCDBar/Views/PanelView.swift`: picker control, remove `selectedMediaDeviceID` as target source (carousel binds to the shared selection), messages with device name, `actionButton` hint shows the device.
- `Sources/KCDBar/Services/QuickActionsController.swift`: `perform(... deviceName:)`, messages with name; clipboard path uses the new result.
- Docs: `docs/KCD_IPC_COMPATIBILITY.md` (new optional fields), `README.md` feature line, `docs/MACOS_TESTING.md` two-phone checklist.

## Constraints / do not
- No daemon "default device"; the app always sends an explicit `deviceId`.
- Never log notification/clipboard content or message bodies; device names are fine in UI only.
- Keep bundle identifier, IPC wire behavior, and existing paging gestures (smooth-paging work stays intact: selection is now shared, animations unchanged).
- No fake state: if the daemon is older and returns no data, show the old generic message, do not invent a name from elsewhere.

## Verification
```sh
swift test -c release --cache-path /tmp/kcdbar-swiftpm-cache
./scripts/build-app.sh /tmp/KCDBar.app && codesign --verify --deep --strict /tmp/KCDBar.app
git diff --check
```
Native two-phone checklist (user): connect phone A then B, none playing media → picker shows both, choose B → Clipboard/Ping/Ring/Send File/Screenshot all reach B and messages name B; relaunch → B remembered; disconnect B → target falls back to A and the picker shows B as Offline; drop a file on the menu-bar icon → goes to the chosen phone; copy a screenshot → Clipboard action → "Image sent to B".
