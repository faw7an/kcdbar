# Implementation: smooth horizontal media-device paging

Date: 2026-12-11 · Executor: OpenCode · Brief:
[`docs/feature/kcdbar-smooth-media-device-paging.md`](../../feature/kcdbar-smooth-media-device-paging.md)

Implements Track A of the 2026-12-11 bridge handoff; also resolves BH-01,
BH-05, BH-06, BH-13, BH-16, BH-23 and the pager part of BH-22 from
[`docs/bughun.md`](../../bughun.md).

## What changed

1. **Pure gesture state machine** — `Sources/KCDKit/MediaPagingGesture.swift`
   (`KCDScrollSample`, `KCDScrollPhase`, `KCDMediaPagingGesture`): axis lock on
   first meaningful delta (horizontal, or Shift+vertical), commit on release by
   travel (>35% of page width) or flick velocity, exactly one commit per
   physical gesture, every `momentumPhase != .none` sample ignored for paging
   (swallowed only while a just-committed gesture settles), wheel bursts commit
   once per burst (0.15 s idle gap starts a new burst), single device never
   consumed. `KCDVolumeAdjustment` holds the bounded volume step + momentum
   filter rules. Covered by `Tests/KCDKitTests/MediaPagingGestureTests.swift`
   (11 tests: spring-back, past-threshold, flick, cancelled, vertical-only,
   Shift+vertical, wheel burst, single-device, direction, volume step).
2. **One event owner** — `Sources/KCDBar/Views/MediaPagerScrollView.swift`:
   `MediaPagerModel` (`@Observable`, owns the gesture, publishes drag offset,
   `onCommit`/`onSpringBack`) plus a single local monitor installed only while
   `window != nil`, hit-tested against the pager frame, removed in
   `viewWillMove(toWindow: nil)` and `dismantleNSView`. The per-card
   `MediaSwipeScrollMonitor*` and the card-level `DragGesture` are deleted
   (`MediaCardView`), which also removes the seek-bar drag conflict (BH-05)
   and the dead `onChange(of: deviceID)` (BH-23). Volume catcher now ignores
   momentum and Shift+vertical (BH-13) and steps through
   `KCDVolumeAdjustment` (max 8/event).
3. **Stable-identity carousel** — `PanelView.selectedMediaCard` renders the
   selected card plus immediate neighbours keyed by `device.id`, offset by
   `relative * pageWidth + dragOffset`, clipped to the player rect. Commit
   animates the offset to ±page width with
   `.interpolatingSpring(stiffness: 260, damping: 26)`, then swaps the
   selection and resets the offset inside a nil-animation transaction.
   Neighbours are non-interactive; with two devices the single neighbour is
   rendered on the drag-direction side only (never the same id twice). The
   `.id()`/`.transition` card, `mediaPageDirection`, the 0.25 s throttle, and
   both selection-keyed `.animation` modifiers are gone, so nothing outside
   the player moves when paging. Arrow buttons run the same animated page;
   the pager adds `.accessibilityAdjustableAction`. Reduce Motion skips
   drag-follow and crosses instantly (no slide).
4. **Constant header height** — `mediaExpandedHeight` is the max over eligible
   devices (error line is global, so it cannot differ per page); paging no
   longer changes the header height.
5. **Cheaper evaluation / artwork** — the pager path computes `choices` once
   and derives index/selection from it; `MediaArtwork` clears `localImage`
   when `source` changes and caches decoded images by URL in an `NSCache`
   (BH-16), so already-seen neighbours show art immediately.

Unchanged by design: `KCDMediaSelection.nextDeviceID` behaviour and tests,
vertical-scroll volume, bundle identity, IPC contract.

## Verification

Automated (this Mac, macOS 27 arm64):

```sh
CLANG_MODULE_CACHE_PATH=/tmp/kcdbar-swift-module-cache \
SWIFTPM_MODULECACHE_OVERRIDE=/tmp/kcdbar-swift-module-cache \
swift test -c release --cache-path /tmp/kcdbar-swiftpm-cache
# → 89 tests in 12 suites passed (67 pre-existing + 22 new)

./scripts/build-app.sh /tmp/KCDBar.app        # Build complete!
codesign --verify --deep --strict /tmp/KCDBar.app   # OK
git diff --check                              # OK
```

Native checklist from the brief (two phones playing, trackpad/wheel/Reduce
Motion/VoiceOver, 10-minute leak soak): **blocked** — not run in this session;
no two-device media session was exercised against the built app. Issue 004
stays open pending that retest; do not treat the unit tests as native proof.
