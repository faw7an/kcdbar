import Foundation

/// Mirrors the parts of `NSEvent.Phase`/`momentumPhase` the pager needs,
/// without depending on AppKit so the gesture rules stay unit-testable.
public enum KCDScrollPhase: String, Equatable, Sendable {
    case none, began, changed, ended, cancelled, mayBegin, stationary

    public static func fromAppKitPhase(_ rawValue: UInt) -> KCDScrollPhase {
        // NSEvent.Phase raw values: none=0, began=1, changed=2, ended=4,
        // cancelled=8, stationary=16, mayBegin=32<<16 on recent SDKs.
        switch rawValue {
        case 1: return .began
        case 2: return .changed
        case 4: return .ended
        case 8: return .cancelled
        case 16: return .stationary
        case 32 << 16: return .mayBegin
        default: return .none
        }
    }
}

public struct KCDScrollSample: Equatable, Sendable {
    public var dx: Double
    public var dy: Double
    public var shift: Bool
    public var phase: KCDScrollPhase
    public var momentumPhase: KCDScrollPhase
    public var hasPreciseDeltas: Bool
    public var timestamp: TimeInterval

    public init(dx: Double, dy: Double, shift: Bool = false,
                phase: KCDScrollPhase = .none, momentumPhase: KCDScrollPhase = .none,
                hasPreciseDeltas: Bool = true, timestamp: TimeInterval = 0) {
        self.dx = dx; self.dy = dy; self.shift = shift
        self.phase = phase; self.momentumPhase = momentumPhase
        self.hasPreciseDeltas = hasPreciseDeltas; self.timestamp = timestamp
    }
}

/// Pure one-page-per-gesture state machine for horizontal media-device paging.
///
/// Direction convention matches the previous monitor: negative travel
/// (drag/scroll left) pages to the next device (+1), positive to previous (-1).
public struct KCDMediaPagingGesture: Equatable, Sendable {
    public struct Output: Equatable, Sendable {
        /// Current accumulated travel in points (signed). Meaningful while a
        /// precise gesture is tracking; the view clamps it to the page width.
        public var dragOffset: Double
        /// True when the sample was claimed by paging and must not fall
        /// through to volume/panel scrolling.
        public var consumed: Bool
        /// Set once, on the sample that resolves the gesture. `+1` = next
        /// device, `-1` = previous device.
        public var commit: Int?
        /// True when a locked precise gesture ended (commit or spring back);
        /// the view should settle the card now.
        public var finished: Bool
        public var velocity: Double

        public init(dragOffset: Double = 0, consumed: Bool = false,
                    commit: Int? = nil, finished: Bool = false, velocity: Double = 0) {
            self.dragOffset = dragOffset; self.consumed = consumed
            self.commit = commit; self.finished = finished; self.velocity = velocity
        }
    }

    /// Number of eligible media devices. Horizontal paging is never consumed
    /// with fewer than two.
    public var pageCount: Int

    /// Travel fraction of the page width that commits on release.
    public var commitFraction: Double = 0.35
    /// Release velocity (pt/s) that commits a short, fast flick.
    public var flickVelocity: Double = 400
    /// Minimum travel for a velocity flick to count.
    public var flickMinTravel: Double = 20
    /// Accumulated travel that commits one wheel burst.
    public var wheelThreshold: Double = 12
    /// Idle gap that starts a new wheel burst.
    public var wheelBurstGap: TimeInterval = 0.15

    private var accumulated: Double = 0
    private var gestureActive = false
    private var axisLocked = false
    private var suppressMomentum = false
    private var lastTimestamp: TimeInterval?
    private var previousAccumulated: Double = 0
    private var velocity: Double = 0

    public init(pageCount: Int = 0) {
        self.pageCount = pageCount
    }

    public mutating func reset() {
        accumulated = 0; gestureActive = false; axisLocked = false
        suppressMomentum = false; lastTimestamp = nil
        previousAccumulated = 0; velocity = 0
    }

    public mutating func handle(_ sample: KCDScrollSample, pageWidth: Double) -> Output {
        guard pageWidth > 0 else { return Output() }

        // Trackpad inertia never pages a second time. While a just-committed
        // gesture settles, swallow its momentum so it cannot leak into volume.
        if sample.momentumPhase != .none {
            if suppressMomentum {
                if sample.momentumPhase == .ended || sample.momentumPhase == .cancelled {
                    suppressMomentum = false
                }
                return Output(dragOffset: accumulated, consumed: true, velocity: velocity)
            }
            return Output()
        }

        if !sample.hasPreciseDeltas {
            return handleWheel(sample)
        }
        return handlePrecise(sample, pageWidth: pageWidth)
    }

    private mutating func handleWheel(_ sample: KCDScrollSample) -> Output {
        guard pageCount > 1 else { return Output() }
        if let lastTimestamp, sample.timestamp - lastTimestamp >= wheelBurstGap {
            suppressMomentum = false
            accumulated = 0
        }
        lastTimestamp = sample.timestamp

        let delta: Double
        if abs(sample.dx) > abs(sample.dy), sample.dx != 0 {
            delta = sample.dx
        } else if sample.shift, abs(sample.dy) >= abs(sample.dx), sample.dy != 0 {
            delta = sample.dy
        } else {
            return Output() // vertical wheel stays volume/panel scrolling
        }

        accumulated += delta
        var commit: Int?
        if !suppressMomentum, abs(accumulated) >= wheelThreshold {
            commit = accumulated < 0 ? 1 : -1
            suppressMomentum = true // one commit per burst
        }
        return Output(dragOffset: accumulated, consumed: true, commit: commit)
    }

    private mutating func handlePrecise(_ sample: KCDScrollSample, pageWidth: Double) -> Output {
        let isEnd = sample.phase == .ended
        let isCancelled = sample.phase == .cancelled

        if sample.phase == .began {
            gestureActive = true; axisLocked = false; accumulated = 0
            suppressMomentum = false; previousAccumulated = 0; velocity = 0
            lastTimestamp = sample.timestamp
        } else if !gestureActive, sample.phase == .changed || sample.phase == .mayBegin {
            // A .changed stream without a seen .began (owner installed
            // mid-gesture): start tracking rather than dropping the gesture.
            gestureActive = true; axisLocked = false; accumulated = 0
            suppressMomentum = false; previousAccumulated = 0; velocity = 0
            lastTimestamp = sample.timestamp
        }

        guard gestureActive else { return Output() }

        // Axis lock at the first meaningful delta.
        let candidate: Double?
        if sample.shift, abs(sample.dy) >= abs(sample.dx), sample.dy != 0 {
            candidate = sample.dy
        } else if abs(sample.dx) > abs(sample.dy), sample.dx != 0 {
            candidate = sample.dx
        } else {
            candidate = nil
        }

        if let candidate {
            axisLocked = true
            if pageCount > 1 {
                accumulated += candidate
            }
        }

        // Velocity from the last two sample intervals.
        if let lastTimestamp, sample.timestamp > lastTimestamp {
            let dt = sample.timestamp - lastTimestamp
            let instant = (accumulated - previousAccumulated) / dt
            velocity = velocity == 0 ? instant : (velocity * 0.65 + instant * 0.35)
        }
        previousAccumulated = accumulated
        lastTimestamp = sample.timestamp

        if isEnd || isCancelled {
            let travel = accumulated
            let vel = velocity
            let wasLocked = axisLocked
            gestureActive = false; axisLocked = false
            accumulated = 0; previousAccumulated = 0; velocity = 0

            guard wasLocked, pageCount > 1 else {
                return Output(consumed: wasLocked && pageCount > 1, finished: wasLocked)
            }
            var commit: Int?
            if !isCancelled {
                let travelCommit = abs(travel) > pageWidth * commitFraction
                let flickCommit = abs(travel) >= flickMinTravel
                    && abs(vel) >= flickVelocity
                    && (vel < 0) == (travel < 0)
                if travelCommit || flickCommit {
                    commit = travel < 0 ? 1 : -1
                }
            }
            if commit != nil { suppressMomentum = true }
            return Output(dragOffset: travel, consumed: true, commit: commit,
                          finished: true, velocity: vel)
        }

        guard axisLocked else { return Output() }
        if pageCount <= 1 { return Output() } // single device: never swallow
        return Output(dragOffset: accumulated, consumed: true, velocity: velocity)
    }
}

/// Pure volume-scroll rules (BH-13): momentum never changes volume, and one
/// event can only nudge the volume by a bounded step.
public enum KCDVolumeAdjustment {
    public static let maxStepPerEvent = 8

    public static func step(forDelta delta: Double) -> Int {
        guard delta != 0 else { return 0 }
        let raw = Int((abs(delta) * 2).rounded())
        return min(maxStepPerEvent, max(1, raw))
    }

    public static func adjustedVolume(current: Int, deltaY: Double) -> Int {
        let step = step(forDelta: deltaY)
        guard step != 0 else { return min(100, max(0, current)) }
        let next = deltaY > 0 ? current + step : current - step
        return min(100, max(0, next))
    }

    /// Whether a scroll sample over the artwork may adjust volume.
    public static func isVolumeSample(dx: Double, dy: Double,
                                      momentumPhase: KCDScrollPhase,
                                      shift: Bool) -> Bool {
        guard momentumPhase == .none, !shift, dy != 0 else { return false }
        return abs(dy) >= abs(dx)
    }
}
