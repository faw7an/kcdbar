import Foundation

/// Pure lifecycle for the one outgoing file transfer KCDBar tracks at a time
/// (BH-03). Extracted from `QuickActionsController` so the stuck-transfer
/// recovery rules can be tested without IPC:
///
/// - a matching `share.complete` clears the transfer;
/// - a watch interruption (daemon reconnecting) for the transfer's device
///   fails it instead of leaving every action disabled until relaunch;
/// - a disconnect of the transfer's device fails it;
/// - no progress for `inactivityTimeout` after the last progress event
///   (the start counts) fails it.
public struct KCDActiveTransferState: Equatable, Sendable {
    public static let defaultInactivityTimeout: TimeInterval = 30

    public private(set) var active: KCDFileTransfer?
    public private(set) var lastProgressAt: TimeInterval?

    public var isActive: Bool { active != nil }

    public init() {}

    public mutating func begin(_ transfer: KCDFileTransfer, at now: TimeInterval) {
        active = transfer
        lastProgressAt = now
    }

    /// Returns true when the progress belonged to the active transfer.
    @discardableResult
    public mutating func recordProgress(deviceID: String, file: String, at now: TimeInterval) -> Bool {
        guard let active, active.deviceID == deviceID, active.file == file else { return false }
        lastProgressAt = now
        return true
    }

    /// Clears the transfer on a matching completion. Returns the finished
    /// transfer so the caller can surface its outcome and release the file.
    @discardableResult
    public mutating func complete(deviceID: String, file: String) -> KCDFileTransfer? {
        guard let active, active.deviceID == deviceID, active.file == file else { return nil }
        self.active = nil
        lastProgressAt = nil
        return active
    }

    /// Fails and clears the active transfer (optionally only when it belongs
    /// to `deviceID`); returns it so the caller can release resources.
    @discardableResult
    public mutating func fail(deviceID: String? = nil) -> KCDFileTransfer? {
        guard let active else { return nil }
        if let deviceID, active.deviceID != deviceID { return nil }
        self.active = nil
        lastProgressAt = nil
        return active
    }

    /// The active transfer has been silent too long, so its completion event
    /// will never arrive usefully.
    public func isStale(now: TimeInterval,
                        timeout: TimeInterval = KCDActiveTransferState.defaultInactivityTimeout) -> Bool {
        guard active != nil, let lastProgressAt else { return false }
        return now - lastProgressAt >= timeout
    }
}
