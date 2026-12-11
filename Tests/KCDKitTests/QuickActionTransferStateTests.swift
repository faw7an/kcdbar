import Testing
@testable import KCDKit

struct QuickActionTransferStateTests {
    private func transfer(device: String = "phone-1", file: String = "photo.jpg") -> KCDFileTransfer {
        KCDFileTransfer(deviceID: device, file: file, direction: .sent)
    }

    @Test func matchingCompletionClearsTheTransfer() {
        var state = KCDActiveTransferState()
        state.begin(transfer(), at: 100)
        #expect(state.isActive)
        #expect(state.complete(deviceID: "phone-1", file: "photo.jpg")?.file == "photo.jpg")
        #expect(!state.isActive)
    }

    @Test func mismatchedCompletionDoesNotClearAnotherDevicesTransfer() {
        var state = KCDActiveTransferState()
        state.begin(transfer(), at: 100)
        #expect(state.complete(deviceID: "phone-2", file: "photo.jpg") == nil)
        #expect(state.complete(deviceID: "phone-1", file: "other.jpg") == nil)
        #expect(state.isActive)
    }

    @Test func interruptionFailsOnlyTheAffectedDevice() {
        var state = KCDActiveTransferState()
        state.begin(transfer(), at: 100)
        #expect(state.fail(deviceID: "phone-2") == nil)
        #expect(state.isActive)
        #expect(state.fail(deviceID: "phone-1")?.file == "photo.jpg")
        #expect(!state.isActive)
    }

    @Test func daemonWideInterruptionFailsAnyTransfer() {
        var state = KCDActiveTransferState()
        state.begin(transfer(), at: 100)
        #expect(state.fail() != nil)
        #expect(!state.isActive)
    }

    @Test func inactivityGoesStaleWithoutProgressAndProgressRefreshesIt() {
        var state = KCDActiveTransferState()
        state.begin(transfer(), at: 100)
        #expect(!state.isStale(now: 129))
        #expect(state.isStale(now: 130))
        let recorded = state.recordProgress(deviceID: "phone-1", file: "photo.jpg", at: 125)
        #expect(recorded)
        #expect(!state.isStale(now: 154))
        #expect(state.isStale(now: 155))
        let mismatched = state.recordProgress(deviceID: "phone-1", file: "nope.jpg", at: 200)
        #expect(!mismatched)
    }
}
