import Foundation
import Observation
import KCDKit

@MainActor
@Observable
final class QuickActionsController {
    private let client: IPCClient
    private let deviceStore: DeviceStore
    private var queuedFiles: [(deviceID: String, deviceName: String?, url: URL, holdsSecurityScope: Bool, deleteAfterSuccess: Bool)] = []
    /// BH-03: lifecycle extracted to KCDKit so interruption/timeout recovery
    /// is testable and a missed share.complete cannot wedge every action.
    private var transferState = KCDActiveTransferState()
    private var activeURL: URL?
    /// Device name captured when the active transfer was queued, so feedback
    /// names the phone the file went to even if the target changes mid-send.
    private var activeDeviceName: String?
    private var holdsSecurityScope = false
    private var deleteActiveFileAfterSuccess = false
    private var transferWatchdog: Task<Void, Never>?
    private var volumeTarget: (deviceID: String, player: String, volume: Int)?
    private var volumeTask: Task<Void, Never>?
    /// BH-04: media requests have their own latest-wins queue, independent of
    /// the exclusive device-action flag (ping/ring/SFTP/screenshot/send).
    private var mediaTarget: (deviceID: String, player: String, action: String?, setPosition: Int64?)?
    private var mediaTask: Task<Void, Never>?

    /// Device actions (ping, ring, clipboard, SFTP, screenshot) are exclusive;
    /// media transport/seek/volume deliberately are not part of this flag.
    private(set) var isPerformingAction = false
    private(set) var message: String?
    private(set) var error: String?
    var activeTransfer: KCDFileTransfer? { transferState.active }
    var isBusy: Bool { isPerformingAction || transferState.isActive }

    init(client: IPCClient, deviceStore: DeviceStore) {
        self.client = client
        self.deviceStore = deviceStore
    }

    func perform(_ command: String, deviceID: String, deviceName: String? = nil,
                 successMessage: String) {
        guard !isPerformingAction, activeTransfer == nil else { return }
        message = nil
        error = nil
        isPerformingAction = true
        // Captured at action time so feedback names the phone the action went
        // to, not whoever becomes the target while it is in flight.
        let capturedName = deviceName?.isEmpty == false ? deviceName : nil
        Task {
            defer { isPerformingAction = false }
            do {
                if command == "clipboard_push" {
                    let result = try await client.clipboardPush(deviceID: deviceID)
                    message = Self.clipboardMessage(kind: result.kind,
                                                    resultDeviceName: result.deviceName,
                                                    capturedDeviceName: capturedName)
                } else {
                    try await client.deviceAction(command, deviceID: deviceID)
                    message = successMessage
                }
            } catch {
                self.error = error.localizedDescription
            }
        }
    }

    /// Name precedence: the daemon's reported device, then the name captured
    /// when the action started, then the old generic message. Never logs or
    /// includes clipboard content.
    static func clipboardMessage(kind: KCDClipboardPushKind, resultDeviceName: String?,
                                 capturedDeviceName: String?) -> String {
        let name = resultDeviceName?.isEmpty == false ? resultDeviceName : capturedDeviceName
        switch kind {
        case .none:
            return "Clipboard is empty"
        case .image:
            return name.map { "Image sent to \($0)" } ?? "Image sent"
        case .text:
            return name.map { "Clipboard sent to \($0)" } ?? "Clipboard sent"
        }
    }

    func performMediaAction(deviceID: String, player: String, action: String) {
        _ = performMediaRequest(deviceID: deviceID, player: player, action: action, setPosition: nil)
    }

    @discardableResult
    func seekMedia(deviceID: String, player: String, position: Int64) -> Bool {
        performMediaRequest(deviceID: deviceID, player: player, action: nil, setPosition: position)
    }

    func setMediaVolume(deviceID: String, player: String, volume: Int) {
        error = nil
        volumeTarget = (deviceID: deviceID, player: player, volume: min(100, max(0, volume)))
        guard volumeTask == nil else { return }
        volumeTask = Task { @MainActor in
            defer { volumeTask = nil }
            while let target = volumeTarget {
                volumeTarget = nil
                do {
                    try await client.mprisAction(deviceID: target.deviceID, player: target.player,
                                                 volume: target.volume)
                } catch {
                    self.error = error.localizedDescription
                }
            }
        }
    }

    func sendFiles(_ urls: [URL], to deviceID: String, deviceName: String? = nil) {
        guard !urls.isEmpty else { return }
        message = nil
        error = nil
        enqueueFiles(urls, to: deviceID, deviceName: deviceName, deleteAfterSuccess: false)
    }

    func captureScreenshot(to deviceID: String, deviceName: String? = nil) {
        guard !isPerformingAction, activeTransfer == nil else { return }
        message = nil
        error = nil
        isPerformingAction = true
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("kcd-screenshot-\(UUID().uuidString).png")
        Task {
            defer { isPerformingAction = false }
            do {
                try await captureScreenshot(at: url)
                let values = try? FileManager.default.attributesOfItem(atPath: url.path)
                guard (values?[.size] as? NSNumber)?.intValue ?? 0 > 0 else {
                    try? FileManager.default.removeItem(at: url)
                    // BH-28: screencapture can also produce an empty file when
                    // Screen Recording permission is missing, not only on Esc.
                    message = "Screenshot cancelled. If nothing was captured, allow Screen Recording for KCDBar in System Settings > Privacy & Security."
                    return
                }
                enqueueFiles([url], to: deviceID, deviceName: deviceName, deleteAfterSuccess: true)
            } catch {
                try? FileManager.default.removeItem(at: url)
                self.error = "Could not capture screenshot: \(error.localizedDescription)"
            }
        }
    }

    func toggleSFTP(deviceID: String, mounted: Bool, deviceName: String? = nil) {
        guard !isPerformingAction, activeTransfer == nil else { return }
        message = nil
        error = nil
        isPerformingAction = true
        let name = deviceName?.isEmpty == false ? deviceName : nil
        Task {
            defer { isPerformingAction = false }
            do {
                if mounted {
                    try await client.unmountSFTP(deviceID: deviceID)
                    message = name.map { "\($0) storage unmounted" } ?? "Phone storage unmounted"
                } else {
                    let mountPath = try await client.mountSFTP(deviceID: deviceID)
                    message = name.map { "\($0) storage mounted at \(mountPath)" }
                        ?? "Phone storage mounted at \(mountPath)"
                }
            } catch {
                self.error = error.localizedDescription
            }
        }
    }

    private func enqueueFiles(_ urls: [URL], to deviceID: String, deviceName: String?,
                              deleteAfterSuccess: Bool) {
        let name = deviceName?.isEmpty == false ? deviceName : nil
        let files = urls.filter(\.isFileURL).map {
            (deviceID: deviceID, deviceName: name, url: $0,
             holdsSecurityScope: $0.startAccessingSecurityScopedResource(),
             deleteAfterSuccess: deleteAfterSuccess)
        }
        guard !files.isEmpty else {
            error = "Choose a local file to send."
            return
        }
        if let name {
            message = files.count == 1
                ? "Sending 1 file to \(name)"
                : "Sending \(files.count) files to \(name)"
        }
        queuedFiles.append(contentsOf: files)
        if activeTransfer == nil { sendNextFile() }
    }

    func reportError(_ message: String) {
        error = message
    }

    func clearFeedback() {
        message = nil
        error = nil
    }

    func handleShareEvent(_ event: KCDIPCEvent) {
        guard let deviceID = event.deviceId else { return }
        switch event.knownType {
        case .shareProgress:
            guard let payload = try? event.decodePayload(ShareProgressEvent.self),
                  let file = payload.file,
                  transferState.recordProgress(deviceID: deviceID, file: file,
                                                 at: Date().timeIntervalSince1970) else { return }
            scheduleTransferWatchdog()
        case .shareComplete:
            guard let active = transferState.active,
                  let payload = try? event.decodePayload(ShareCompleteEvent.self),
                  let file = payload.file,
                  transferState.complete(deviceID: deviceID, file: file) != nil else { return }
            transferWatchdog?.cancel()
            transferWatchdog = nil
            if payload.success == true {
                message = activeDeviceName.map { "Sent \(active.file) to \($0)" }
                    ?? "Sent \(active.file)"
                if deleteActiveFileAfterSuccess, let activeURL {
                    try? FileManager.default.removeItem(at: activeURL)
                }
            } else if payload.success == false {
                let failure = payload.error ?? "Could not send \(active.file)"
                error = deleteActiveFileAfterSuccess && activeURL != nil
                    ? "\(failure). Screenshot kept at \(activeURL!.path)"
                    : failure
            }
            releaseActiveFile()
            sendNextFile()
        default:
            break
        }
    }

    /// BH-03: the daemon connection dropped or the transfer's device went
    /// away, so the matching share.complete will never arrive. Fail the
    /// transfer (releasing its file) instead of disabling actions forever.
    func handleWatchInterrupted(deviceID: String?) {
        guard let active = transferState.active else { return }
        if let deviceID, active.deviceID != deviceID { return }
        failActiveTransfer(reason: "Send interrupted: the connection was lost")
    }

    private func failActiveTransfer(reason: String) {
        guard let active = transferState.fail() else { return }
        transferWatchdog?.cancel()
        transferWatchdog = nil
        deviceStore.transferFailed(id: active.id, error: reason)
        error = deleteActiveFileAfterSuccess && activeURL != nil
            ? "\(reason). Screenshot kept at \(activeURL!.path)"
            : reason
        releaseActiveFile()
        sendNextFile()
    }

    private func scheduleTransferWatchdog() {
        transferWatchdog?.cancel()
        guard transferState.isActive else { return }
        transferWatchdog = Task { @MainActor in
            try? await Task.sleep(for: .seconds(KCDActiveTransferState.defaultInactivityTimeout))
            guard !Task.isCancelled,
                  transferState.isStale(now: Date().timeIntervalSince1970) else { return }
            failActiveTransfer(reason: "Send timed out waiting for the phone to finish receiving the file")
        }
    }

    private func sendNextFile() {
        guard !transferState.isActive, !queuedFiles.isEmpty else { return }
        let entry = queuedFiles.removeFirst()
        let transfer = KCDFileTransfer(deviceID: entry.deviceID, file: entry.url.lastPathComponent, direction: .sent)
        transferState.begin(transfer, at: Date().timeIntervalSince1970)
        activeURL = entry.url
        activeDeviceName = entry.deviceName
        holdsSecurityScope = entry.holdsSecurityScope
        deleteActiveFileAfterSuccess = entry.deleteAfterSuccess
        deviceStore.transferStarted(transfer)
        scheduleTransferWatchdog()

        Task {
            do {
                try await client.shareFile(deviceID: entry.deviceID, fileURL: entry.url)
                if transferState.active?.id == transfer.id {
                    message = entry.deviceName.map { "Sending \(entry.url.lastPathComponent) to \($0)…" }
                        ?? "Sending \(entry.url.lastPathComponent)…"
                }
            } catch {
                deviceStore.transferFailed(id: transfer.id, error: error.localizedDescription)
                self.error = entry.deleteAfterSuccess
                    ? "\(error.localizedDescription). Screenshot kept at \(entry.url.path)"
                    : error.localizedDescription
                _ = transferState.fail()
                transferWatchdog?.cancel()
                transferWatchdog = nil
                releaseActiveFile()
                sendNextFile()
            }
        }
    }

    /// BH-04: media runs on its own latest-wins queue. It is never refused
    /// because an unrelated action or file send is in flight, and failures
    /// surface in `error` instead of silently snapping the seek bar back.
    @discardableResult
    private func performMediaRequest(deviceID: String, player: String, action: String?, setPosition: Int64?) -> Bool {
        guard !player.isEmpty else {
            error = "No playable media session is selected."
            return false
        }
        mediaTarget = (deviceID: deviceID, player: player, action: action, setPosition: setPosition)
        guard mediaTask == nil else { return true }
        mediaTask = Task { @MainActor in
            defer { mediaTask = nil }
            while let target = mediaTarget {
                mediaTarget = nil
                do {
                    try await client.mprisAction(deviceID: target.deviceID, player: target.player,
                                                 action: target.action, setPosition: target.setPosition)
                } catch {
                    self.error = error.localizedDescription
                }
            }
        }
        return true
    }

    private func releaseActiveFile() {
        if holdsSecurityScope { activeURL?.stopAccessingSecurityScopedResource() }
        holdsSecurityScope = false
        deleteActiveFileAfterSuccess = false
        activeURL = nil
        activeDeviceName = nil
    }

    private func captureScreenshot(at url: URL) async throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        process.arguments = ["-i", url.path]
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            process.terminationHandler = { process in
                if process.terminationStatus == 0 {
                    continuation.resume()
                } else {
                    continuation.resume(throwing: ScreenshotCaptureError(status: process.terminationStatus))
                }
            }
            do {
                try process.run()
            } catch {
                continuation.resume(throwing: error)
            }
        }
    }
}

private struct ScreenshotCaptureError: LocalizedError {
    let status: Int32

    var errorDescription: String? { "screencapture exited with status \(status)" }
}

private struct ShareCompleteEvent: Decodable {
    let file: String?
    let success: Bool?
    let error: String?
}

private struct ShareProgressEvent: Decodable {
    let file: String?
}
