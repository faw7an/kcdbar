# Feature brief: smooth horizontal paging between media devices

Status: planned (not implemented) · Owner: OpenCode/Codex · Planned 2026-12-11
Related: issue 004, `docs/bughun.md` (BH-01, BH-05, BH-06, BH-13, BH-16, BH-22, BH-23)

## Problem

Scrolling horizontally over the player to switch devices feels janky. Root
causes found by reading the code (not yet profiled):

1. **Discrete, not interactive.** `MediaSwipeScrollMonitorView`
   (`Sources/KCDBar/Views/MediaCardView.swift:562-632`) waits for 12 pt of travel,
   then fires a fixed 0.26 s slide. Nothing follows the fingers.
2. **Gesture state dies with the card.** The monitor lives in every card and each
   page recreates the card (`.id(media.device.id)`, `PanelView.swift:134`), so
   momentum events of the *same* swipe hit a fresh monitor and page again
   (double-skip / A→B→A). The 0.25 s throttle (`PanelView.swift:88`) drops
   legitimate fast follow-ups instead.
3. **Whole-card recreation.** Artwork (`MediaArtwork`), `@State`, `TimelineView`,
   and `AsyncImage` are rebuilt per page, so art flashes the placeholder and
   layout hitches mid-slide. During the slide two cards and two monitors exist.
4. **Animation scoped too wide.** `.animation(..., value: selectedMedia?.device.id)`
   is applied on the card (`PanelView.swift:137`) *and* on the whole panel (`:194`),
   so the device list, quick actions and notifications below also animate/reflow
   when the selection changes. `mediaExpandedHeight` differs per device
   (256 vs 217, `MediaCardView.swift:8-10`), so the header height jumps too.
5. **Possible monitor leak** (BH-06) adds per-event cost over time.
6. **Redundant recomputation.** `mediaChoices` sorts/filters ~6× per body; every
   `mpris.update` re-renders the panel mid-transition.

## Target behaviour

- Trackpad: the card follows the horizontal swipe 1:1 with the neighbouring
  device's card sliding in beside it (rubber-band at the ends is NOT used: the
  carousel wraps). On release it commits to the next/previous device if travel
  > ~35% of card width or release velocity is high, otherwise springs back.
  Exactly one page per physical gesture; inertia never pages again.
- Mouse wheel / discrete horizontal ticks (no phase) and Shift+vertical scroll:
  one animated page per gesture burst, same spring.
- Arrow buttons: same animated page (no drag).
- Vertical scroll over the artwork still adjusts volume; vertical never pages
  without Shift. Horizontal events never adjust volume.
- Stable per-device card identity: artwork stays loaded, no placeholder flash.
- Switching must not move anything outside the player area.
- Reduce Motion: no slide, 0.12 s cross-fade; interaction still pages once.
- Single eligible device: horizontal scroll is ignored and not swallowed.

## Design (steps in order)

### 1. Pure gesture state machine in `KCDKit` (testable, no AppKit)

Create `Sources/KCDKit/MediaPagingGesture.swift`:

- `public struct KCDScrollSample { dx, dy: Double; shift: Bool; phase: KCDScrollPhase; momentum: KCDScrollPhase; hasPreciseDeltas: Bool; timestamp: TimeInterval }`
  with `KCDScrollPhase` mirroring `NSEvent.Phase` (`none, began, changed, ended, cancelled, mayBegin, stationary`).
- `public struct KCDMediaPagingGesture` (value type) with
  `mutating func handle(_ sample, pageWidth:) -> Output` where `Output` has
  `dragOffset: Double` (points, signed), `consumed: Bool`, and an optional
  `commit: Direction?` + `settle` info (`velocity`).
- Rules: axis lock at first meaningful delta (horizontal if |dx| > |dy|, or Shift
  held with vertical); once locked, consume until `phase == .ended/.cancelled`;
  **ignore every `momentumPhase != .none` sample** for paging (consume them while
  a gesture just committed so they don't leak to volume); decide commit on
  `.ended` by travel/velocity; non-precise (wheel) input accumulates with a
  threshold and commits once per burst (idle gap ≥ 0.15 s starts a new burst).
  Natural-scrolling direction: use the sign of the event's already-adjusted
  `scrollingDeltaX` (do not re-invert).
- Tests in `Tests/KCDKitTests/MediaPagingGestureTests.swift`: slow drag below
  threshold → springs back; drag past threshold → one commit; fast flick → commit;
  momentum samples after commit → no second commit; vertical-only → not consumed;
  Shift+vertical → paged; wheel burst → one commit; cancelled → no commit;
  single device → not consumed.

### 2. One event owner above the cards

- New `MediaPagerScrollView` (`NSViewRepresentable`) in
  `Sources/KCDBar/Views/MediaPagerScrollView.swift`, installed **once** around the
  media area in `CollapsingMediaScrollContainer` (`PanelView.swift:661`), not per
  card. Use `scrollWheel(with:)` on an NSView that sits over the player (return
  `false`/forward to `super` when not consumed so the panel's vertical
  `ScrollView` and the volume catcher keep working). Prefer overriding the view's
  `scrollWheel` over `NSEvent.addLocalMonitorForEvents`; if a monitor is
  unavoidable, install only while `window != nil`, hit-test the pointer against
  the player frame, and remove in `viewWillMove(toWindow:)` **and**
  `dismantleNSView` (fixes BH-06; never install from `viewDidMoveToSuperview`).
- It feeds `KCDScrollSample`s to the state machine and publishes
  `dragOffset`/commit to a small `@Observable @MainActor MediaPagerModel`
  (`dragOffset`, `isSettling`, `direction`).
- Delete `MediaSwipeScrollMonitor*` and the card-level `DragGesture` in
  `MediaCardView` (also fixes BH-05); keep `VolumeScrollCatcher` but make it
  ignore `momentumPhase` samples and horizontal-dominant events (BH-13).
- Remove the 0.25 s throttle in `pageMedia`; throttling is now the state
  machine's job.

### 3. Stable-identity carousel rendering

In `PanelView.selectedMediaCard` replace the single `.id(...)` +
`.transition` card with a pager that renders the **current** card plus the
neighbour in the drag direction (and previous+next while idle is optional;
render at most 3):

- `ForEach` over the visible slice keyed by `device.id`, each card positioned
  with `.offset(x: (relativeIndex * pageWidth) + dragOffset)`; clip the group to
  the player rect. Page width = card width (panel 320 − 28 padding).
- On commit, animate `dragOffset` to `±pageWidth` with
  `.interpolatingSpring(stiffness: 260, damping: 26)` (tune natively; ≤ 0.3 s),
  then in the completion set `selectedMediaDeviceID` and reset `dragOffset = 0`
  **without animation** so identities swap invisibly (`withTransaction(Transaction(animation: nil))`).
  Wrap-around with 2 devices: previous and next are the same device; render it on
  the side matching the drag sign.
- Remove `.transition(mediaTransition)`, `mediaPageDirection`, and the two
  `.animation(... selectedMedia?.device.id)` modifiers (`PanelView.swift:137,194`).
- Only the pager animates; do not wrap the panel in an animation keyed to the
  selection.
- Neighbour cards are non-interactive while dragging
  (`allowsHitTesting(false)`), only the settled card takes input.

### 4. Remove layout jumps during paging

- Make the player header height constant while a device set is shown: use the
  max `expandedHeight` over eligible devices (`MediaCardView.expandedHeight`),
  or animate height with the same spring as the pager. Prefer constant; compute
  once in `PanelView` from `mediaChoices`. Keep the error-line extra only for the
  selected device and animate it separately.
- `collapseProgress` must not reset when switching devices.

### 5. Cheaper body evaluation

- Compute `let choices = mediaChoices` once per body and pass it down; derive
  index/selected from it (BH-22). `selectedMediaIndex` and `selectedMedia` take
  the array.
- Do not re-render the pager every `mpris.update`: pass `media` as `let` into
  cards (already the case) but avoid reading `quickActions.error` in the pager
  container; hoist `fullHeight` out of `featuredPlayer` for neighbours.
- `MediaArtwork`: clear `localImage` when `source` changes, key the task on the
  source (BH-16), and keep a small in-memory `NSCache` keyed by URL so neighbour
  cards show art immediately.

### 6. Accessibility and Reduce Motion

- Arrow buttons and the `n / total` badge stay; add
  `.accessibilityAdjustableAction` (increment/decrement) on the pager to page.
- Update the hover `.help` text. With Reduce Motion, replace the slide with a
  0.12 s opacity cross-fade and no drag-follow.

## Files to create / modify

Create: `Sources/KCDKit/MediaPagingGesture.swift`,
`Tests/KCDKitTests/MediaPagingGestureTests.swift`,
`Sources/KCDBar/Views/MediaPagerScrollView.swift`.
Modify: `Sources/KCDBar/Views/MediaCardView.swift` (remove monitor + drag gesture,
volume catcher momentum filter, artwork loading), `Sources/KCDBar/Views/PanelView.swift`
(pager rendering, remove transition/animations/throttle, single `choices`),
`Sources/KCDKit/MediaSelection.swift` only if helpers for neighbour indices are
needed (add tests to `MediaSelectionTests.swift`).
Do not touch: IPC, `DeviceStore`, notification code, bundle identifier, scripts.

## Constraints and edge cases

- Keep the existing public behaviour of `KCDMediaSelection.nextDeviceID`.
- A device disappearing or a new session arriving mid-drag: cancel the drag and
  snap to the resolved selection without animation.
- Two eligible devices only: neighbours resolve to the same device; never render
  the same `device.id` twice in one `ForEach` (use `"\(id)#prev"`/`#next` view
  ids or render one neighbour).
- The panel is a non-activating borderless `NSPanel`; scroll events reach the
  view under the pointer without activation. Verify, do not assume.
- `PanelView` previews must still compile (`#Preview` at the bottom).
- No new dependencies. Don't log notification or media titles/content.

## Verification

Automated (run and pass before finishing):

```sh
swift test -c release
./scripts/build-app.sh /tmp/KCDBar.app
codesign --verify --deep --strict /tmp/KCDBar.app
```

Native, on a Mac with two connected phones playing media (record each result;
mark **blocked** if hardware is missing, do not claim a pass):

1. Slow trackpad drag < 30% and release → card springs back, selection unchanged.
2. Drag > 40% and release → exactly one page; hold the swipe's inertia for 1 s →
   no second page.
3. Quick flick → one page; 5 quick flicks → 5 pages, none skipped or doubled.
4. Mouse wheel horizontal tick (or Shift+vertical wheel) → one animated page.
5. Vertical scroll on artwork → volume changes, stops when fingers lift (no
   momentum overshoot); never pages.
6. Arrow buttons page with the same animation; badge shows `n / total`.
7. Artwork never flashes the placeholder between already-seen devices; the device
   list/quick actions below do not move during paging.
8. Reduce Motion on → cross-fade only. VoiceOver adjustable action pages.
9. Leave the app running 10 minutes, page 100 times: no slowdown (check Activity
   Monitor / Instruments for leaked event monitors).
10. Seek-bar drag does not page (BH-05).

Write results to `docs/review/kcdbar-smooth-media-device-paging/IMPLEMENTATION.md`,
update issue 004's status line, and append the outcome to `bridge.md`.
