# KCDBar macOS and Device Testing

The release workflow tests KCDKit and builds signed app bundles on native
Apple Silicon and Intel runners. Those checks do not validate a live menu bar,
macOS notification presentation, permissions, or a physical KDE Connect phone.

Install a compatible `kcd` daemon separately and pair a device before testing.
Keep the daemon and app versions recorded in any report.

## Current native checks

Review the app-specific reports under `docs/review/` and open issue files under
`docs/features/issues/` before testing. Important areas include:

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
