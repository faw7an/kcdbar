import AppKit
import Foundation
import Observation
import SwiftUI
import KCDKit

/// Owns the paging gesture for the whole media area. One instance lives above
/// the carousel cards (never per card), so gesture state survives page changes
/// and momentum from a committed swipe cannot page a second time (BH-01).
@MainActor
@Observable
final class MediaPagerModel {
    /// Signed drag travel in points while a precise gesture tracks.
    var dragOffset: Double = 0
    /// Eligible device count; paging is not consumed below 2.
    var pageCount: Int = 0
    /// Reduce Motion disables drag-follow; commits still page once.
    var reduceMotion = false
    /// Invoked once per physical gesture/wheel burst with +1 (next) / -1 (prev).
    /// `dragOffset` already holds the gesture's final travel when this fires.
    var onCommit: ((Int) -> Void)?
    /// Invoked when a tracked drag ended without committing; PanelView
    /// springs the card back from the current `dragOffset`.
    var onSpringBack: (() -> Void)?

    private var gesture = KCDMediaPagingGesture()

    func handle(_ sample: KCDScrollSample, pageWidth: Double) -> Bool {
        gesture.pageCount = pageCount
        let output = gesture.handle(sample, pageWidth: pageWidth)
        if output.consumed, !reduceMotion {
            dragOffset = output.dragOffset
        }
        if let commit = output.commit {
            onCommit?(commit)
        } else if output.finished {
            onSpringBack?()
        }
        return output.consumed
    }

    /// Clears any in-progress drag without committing (device set changed).
    func cancelDrag() {
        gesture.reset()
        dragOffset = 0
    }

    func resetDrag() {
        dragOffset = 0
    }
}

/// A single local scroll monitor installed only while the view is in a
/// window, hit-tested against the pager frame (fixes the per-card monitor
/// leak of BH-06: never installed from `viewDidMoveToSuperview`, removed on
/// window exit and dismantle).
struct MediaPagerScrollView: NSViewRepresentable {
    let model: MediaPagerModel
    let pageWidth: CGFloat

    func makeNSView(context: Context) -> MediaPagerView {
        let view = MediaPagerView()
        view.onSample = { [weak model] sample in
            guard let model else { return false }
            return MainActor.assumeIsolated {
                model.handle(sample, pageWidth: pageWidth)
            }
        }
        return view
    }

    func updateNSView(_ view: MediaPagerView, context: Context) {
        let width = pageWidth
        view.onSample = { [weak model] sample in
            guard let model else { return false }
            return MainActor.assumeIsolated {
                model.handle(sample, pageWidth: width)
            }
        }
    }

    static func dismantleNSView(_ view: MediaPagerView, coordinator: ()) {
        view.removeMonitor()
    }
}

final class MediaPagerView: NSView {
    var onSample: ((KCDScrollSample) -> Bool)?
    private var eventMonitor: Any?

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window != nil {
            installMonitor()
        } else {
            removeMonitor()
        }
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        if newWindow == nil { removeMonitor() }
        super.viewWillMove(toWindow: newWindow)
    }

    func removeMonitor() {
        if let eventMonitor {
            NSEvent.removeMonitor(eventMonitor)
            self.eventMonitor = nil
        }
    }

    private func installMonitor() {
        guard eventMonitor == nil else { return }
        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
            guard let self, let window = self.window, event.window === window else { return event }
            let point = self.convert(event.locationInWindow, from: nil)
            guard self.bounds.contains(point) else { return event }
            let sample = KCDScrollSample(
                dx: Double(event.scrollingDeltaX),
                dy: Double(event.scrollingDeltaY),
                shift: event.modifierFlags.contains(.shift),
                phase: KCDScrollPhase.fromAppKitPhase(event.phase.rawValue),
                momentumPhase: KCDScrollPhase.fromAppKitPhase(event.momentumPhase.rawValue),
                hasPreciseDeltas: event.hasPreciseScrollingDeltas,
                timestamp: event.timestamp
            )
            return self.onSample?(sample) == true ? nil : event
        }
    }
}
