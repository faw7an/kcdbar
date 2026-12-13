# KCDBar and kcd IPC Compatibility

KCDBar is an IPC client of the independent `kcd` daemon. It does not use KDE
Connect transport directly. The daemon implementation, full protocol, and
installation remain in [`bethropolis/kcd`](https://github.com/bethropolis/kcd).

## Transport contract

- macOS Unix-domain socket, by default under `~/Library/Caches/kcd-run/kcd/`;
  KCDBar Settings can supply a different socket path.
- Newline-delimited JSON requests and responses. Long-lived `watch` streams
  deliver an initial `state.snapshot`, followed by typed events.
- Request IDs correlate responses. Socket/watch errors must remain visible as
  daemon connection state; do not fabricate a successful snapshot.
- The daemon owns pairing, device transport, plugins, and all KDE Connect wire
  traffic. KCDBar issues IPC commands and renders actual daemon data.

## App-used command/event families

`KCDKit/IPCClient.swift`, `IPCModels.swift`, and service controllers are the
executable list of commands and payloads used by the current app. They cover:

- Hello/status and watch subscription/state snapshot.
- Device pairing decisions, unpair, and selected-device preferences.
- File/text/URL share, ping, and daemon service start/stop status display.
- `clipboard_push` may return optional response `data` fields `kind`
  (`"text"`, `"image"`, or `"none"` when the local clipboard is empty),
  `file` (for image pushes), `deviceId`, and `deviceName`. All are optional:
  an older daemon that returns no `data` decodes as a plain text push. The
  request shape (`deviceId` only) is unchanged. Device summaries may also
  carry the optional `transport` string (`"tcp"` or `"bluetooth"`) from the
  snapshot, which the app only uses to pick a picker icon.
- Notification dismissal, reply, source actions, and app notification
  attachment data.
- Media state and transport/seek/volume commands.
- Battery, connectivity, pairing, notifications, share progress, MPRIS,
  `sftp.mounted` / `sftp.unmounted`, and daemon/connection state events.

This summary is not a replacement for the authoritative command/event schemas
in upstream [`docs/IPC_PROTOCOL.md`](https://github.com/bethropolis/kcd/blob/main/docs/IPC_PROTOCOL.md).
When code and documentation differ, verify both repositories and update the
daemon spec plus this compatibility summary as part of an additive change.

## Compatibility rules

- Keep changes additive. Existing request names, payload meaning, event names,
  and stable identifiers must keep working.
- Decode optional fields as optional. Unknown event types should be ignored
  without dropping subsequent valid frames.
- Do not invent daemon capabilities. A UI action exists only when the daemon
  exposes the matching real operation.
- Test IPC decoding, state reducers, error handling, and reconnect/watch
  behavior with deterministic fixtures/tests in `Tests/KCDKitTests`.
- A daemon change must be tested in `faw7an/kcd`; app behavior must be tested in
  this repository. Cross-repo changes link each side's implementation report.
