import Foundation
import Testing
@testable import KCDKit

struct MediaPagingGestureTests {
    private let pageWidth: Double = 292

    private func sample(_ dx: Double, _ dy: Double = 0, phase: KCDScrollPhase = .changed,
                        momentum: KCDScrollPhase = .none, shift: Bool = false,
                        precise: Bool = true, at time: TimeInterval) -> KCDScrollSample {
        KCDScrollSample(dx: dx, dy: dy, shift: shift, phase: phase, momentumPhase: momentum,
                        hasPreciseDeltas: precise, timestamp: time)
    }

    @Test func slowDragBelowThresholdSpringsBackWithoutCommit() {
        var gesture = KCDMediaPagingGesture(pageCount: 2)
        _ = gesture.handle(sample(0, phase: .began, at: 0), pageWidth: pageWidth)
        let drag = gesture.handle(sample(-20, phase: .changed, at: 0.05), pageWidth: pageWidth)
        #expect(drag.consumed)
        #expect(drag.dragOffset == -20)
        let end = gesture.handle(sample(-10, phase: .ended, at: 0.4), pageWidth: pageWidth)
        #expect(end.finished)
        #expect(end.commit == nil)
    }

    @Test func dragPastThresholdCommitsExactlyOnceAndMomentumNeverPagesAgain() {
        var gesture = KCDMediaPagingGesture(pageCount: 2)
        _ = gesture.handle(sample(0, phase: .began, at: 0), pageWidth: pageWidth)
        _ = gesture.handle(sample(-60, phase: .changed, at: 0.05), pageWidth: pageWidth)
        _ = gesture.handle(sample(-60, phase: .changed, at: 0.1), pageWidth: pageWidth)
        let end = gesture.handle(sample(0, phase: .ended, at: 0.15), pageWidth: pageWidth)
        #expect(end.commit == 1)

        // The same physical swipe's inertia (BH-01's double-page) is consumed
        // but can never produce a second commit.
        for (index, momentum) in [KCDScrollPhase.changed, .changed, .ended].enumerated() {
            let out = gesture.handle(sample(-80, momentum: momentum, at: 0.2 + Double(index) * 0.05),
                                     pageWidth: pageWidth)
            #expect(out.consumed)
            #expect(out.commit == nil)
        }
    }

    @Test func fastFlickCommitsByVelocity() {
        var gesture = KCDMediaPagingGesture(pageCount: 3)
        _ = gesture.handle(sample(0, phase: .began, at: 0), pageWidth: pageWidth)
        _ = gesture.handle(sample(-30, phase: .changed, at: 0.016), pageWidth: pageWidth)
        let end = gesture.handle(sample(-5, phase: .ended, at: 0.032), pageWidth: pageWidth)
        #expect(end.commit == 1)
    }

    @Test func cancelledGestureNeverCommits() {
        var gesture = KCDMediaPagingGesture(pageCount: 2)
        _ = gesture.handle(sample(0, phase: .began, at: 0), pageWidth: pageWidth)
        _ = gesture.handle(sample(-150, phase: .changed, at: 0.05), pageWidth: pageWidth)
        let end = gesture.handle(sample(0, phase: .cancelled, at: 0.1), pageWidth: pageWidth)
        #expect(end.finished)
        #expect(end.commit == nil)
    }

    @Test func verticalOnlyScrollIsNeverConsumed() {
        var gesture = KCDMediaPagingGesture(pageCount: 2)
        _ = gesture.handle(sample(0, 0, phase: .began, at: 0), pageWidth: pageWidth)
        let out = gesture.handle(sample(0, 40, phase: .changed, at: 0.05), pageWidth: pageWidth)
        #expect(!out.consumed)
        let end = gesture.handle(sample(0, 10, phase: .ended, at: 0.1), pageWidth: pageWidth)
        #expect(!end.consumed)
        #expect(end.commit == nil)
    }

    @Test func shiftVerticalPagesButPlainVerticalDoesNot() {
        var gesture = KCDMediaPagingGesture(pageCount: 2)
        _ = gesture.handle(sample(0, 0, phase: .began, at: 0), pageWidth: pageWidth)
        _ = gesture.handle(sample(0, -70, phase: .changed, shift: true, at: 0.05), pageWidth: pageWidth)
        _ = gesture.handle(sample(0, -70, phase: .changed, shift: true, at: 0.1), pageWidth: pageWidth)
        let end = gesture.handle(sample(0, 0, phase: .ended, at: 0.15), pageWidth: pageWidth)
        #expect(end.commit == 1)
    }

    @Test func wheelBurstCommitsOnceAndIdleGapStartsNewBurst() {
        var gesture = KCDMediaPagingGesture(pageCount: 2)
        let first = gesture.handle(sample(-8, precise: false, at: 0), pageWidth: pageWidth)
        #expect(first.consumed)
        #expect(first.commit == nil)
        let second = gesture.handle(sample(-8, precise: false, at: 0.05), pageWidth: pageWidth)
        #expect(second.commit == 1)
        let third = gesture.handle(sample(-8, precise: false, at: 0.1), pageWidth: pageWidth)
        #expect(third.consumed)
        #expect(third.commit == nil)
        // After the idle gap a fresh burst may page again.
        let fourth = gesture.handle(sample(-13, precise: false, at: 0.5), pageWidth: pageWidth)
        #expect(fourth.commit == 1)
    }

    @Test func wheelVerticalWithoutShiftIsNotConsumed() {
        var gesture = KCDMediaPagingGesture(pageCount: 2)
        let out = gesture.handle(sample(0, -20, precise: false, at: 0), pageWidth: pageWidth)
        #expect(!out.consumed)
    }

    @Test func singleDeviceNeverConsumesHorizontalScroll() {
        var gesture = KCDMediaPagingGesture(pageCount: 1)
        _ = gesture.handle(sample(0, phase: .began, at: 0), pageWidth: pageWidth)
        let drag = gesture.handle(sample(-60, phase: .changed, at: 0.05), pageWidth: pageWidth)
        #expect(!drag.consumed)
        let end = gesture.handle(sample(0, phase: .ended, at: 0.1), pageWidth: pageWidth)
        #expect(end.commit == nil)
        let wheel = gesture.handle(sample(-20, precise: false, at: 1), pageWidth: pageWidth)
        #expect(!wheel.consumed)
    }

    @Test func previousDirectionDragCommitsMinusOne() {
        var gesture = KCDMediaPagingGesture(pageCount: 3)
        _ = gesture.handle(sample(0, phase: .began, at: 0), pageWidth: pageWidth)
        _ = gesture.handle(sample(120, phase: .changed, at: 0.05), pageWidth: pageWidth)
        let end = gesture.handle(sample(0, phase: .ended, at: 0.4), pageWidth: pageWidth)
        #expect(end.commit == -1)
    }

    @Test func volumeStepIsBoundedAndMomentumIgnored() {
        #expect(KCDVolumeAdjustment.step(forDelta: 0) == 0)
        #expect(KCDVolumeAdjustment.step(forDelta: 1) == 2)
        #expect(KCDVolumeAdjustment.step(forDelta: 100) == KCDVolumeAdjustment.maxStepPerEvent)
        #expect(KCDVolumeAdjustment.adjustedVolume(current: 98, deltaY: 100) == 100)
        #expect(KCDVolumeAdjustment.adjustedVolume(current: 3, deltaY: -100) == 0)
        #expect(KCDVolumeAdjustment.isVolumeSample(dx: 0, dy: 5, momentumPhase: .none, shift: false))
        #expect(!KCDVolumeAdjustment.isVolumeSample(dx: 0, dy: 5, momentumPhase: .changed, shift: false))
        #expect(!KCDVolumeAdjustment.isVolumeSample(dx: 6, dy: 5, momentumPhase: .none, shift: false))
        #expect(!KCDVolumeAdjustment.isVolumeSample(dx: 0, dy: 5, momentumPhase: .none, shift: true))
    }
}
