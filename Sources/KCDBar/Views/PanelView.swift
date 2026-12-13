import AppKit
import Foundation
import SwiftUI
import KCDKit
import UniformTypeIdentifiers

struct PanelView: View {
    let state: KCDPanelState
    let capabilities: KCDHelloResponse?
    let daemonControl: DaemonControl
    let pairing: PairingController
    @ObservedObject var notificationController: NotificationController
    var devices: [KCDDeviceSummary] = []
    var notifications: [KCDRemoteNotification] = []
    var quickActions: QuickActionsController
    var isPanelOpen = false
    var transfers: [KCDFileTransfer] = []
    var modalStateChanged: (Bool) -> Void = { _ in }
    var onOpenSettings: () -> Void = {}
    /// The shared explicit target selection owned by the app model and
    /// persisted in preferences. This view only reads it (carousel display,
    /// quick actions, picker checkmark) and writes it through
    /// `onTargetDeviceSelected` when the user pages the carousel or picks a
    /// device; it keeps no selection state of its own.
    var selectedTargetDeviceID: String? = nil
    var onTargetDeviceSelected: (String?) -> Void = { _ in }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var expandedDeviceID: String?
    @State private var otherDevicesExpanded = false
    @State private var moreActionsExpanded = true
    @State private var confirmation: Confirmation?
    @State private var isFileImporterPresented = false
    @State private var hoveredDeviceID: String?
    @State private var replies = KCDNotificationReplyModel()
    @State private var expandedNotificationID: String?
    @State private var hoveredNotificationID: String?
    @State private var dismissalState = KCDNotificationDismissalState()
    /// Single gesture owner above the cards (BH-01); see MediaPagerScrollView.
    @State private var pager = MediaPagerModel()
    /// Non-nil while a commit/spring-back animation drives the offset.
    @State private var settleOffset: CGFloat?
    @State private var settleDirection = 1
    @State private var isSettling = false
    @State private var settleToken = UUID()

    private enum Confirmation: Identifiable {
        case unpair(String), accept(String), refuse(String)
        var id: String {
            switch self {
            case .unpair(let id), .accept(let id), .refuse(let id): id
            }
        }
    }

    private var pairedDevices: [KCDDeviceSummary] {
        DeviceStoreReducer.orderedPairedDevices(in: devices).filter { $0.connected && !daemonStopped }
    }

    private var unpairedDevices: [KCDDeviceSummary] {
        devices.filter { $0.state != "PAIRED" || !$0.connected || daemonStopped }.sorted {
            let order = $0.name.localizedCaseInsensitiveCompare($1.name)
            return order == .orderedSame ? $0.id < $1.id : order == .orderedAscending
        }
    }

    private var mediaChoices: [(device: KCDDeviceSummary, media: KCDMediaState)] {
        DeviceStoreReducer.mediaChoices(in: devices)
    }

    private func selectedMedia(in choices: [(device: KCDDeviceSummary, media: KCDMediaState)])
        -> (device: KCDDeviceSummary, media: KCDMediaState)? {
        // Display-only resolution: when the target has no eligible media the
        // carousel shows the first choice, but the target itself is left
        // untouched (no write-back), so picking a silent phone still works.
        let selectedID = KCDMediaSelection.resolvedDeviceID(
            selectedID: selectedTargetDeviceID,
            choices: choices.map { $0.device.id }
        )
        return choices.first { $0.device.id == selectedID }
    }

    private var selectedMedia: (device: KCDDeviceSummary, media: KCDMediaState)? {
        selectedMedia(in: mediaChoices)
    }

    private func selectedMediaIndex(in choices: [(device: KCDDeviceSummary, media: KCDMediaState)]) -> Int {
        guard let selected = selectedMedia(in: choices),
              let index = choices.firstIndex(where: { $0.device.id == selected.device.id }) else { return 0 }
        return index
    }

    /// The device quick actions, Send File, and the notification list act
    /// on: the explicit target when paired+connected, else the first
    /// connected device.
    private var activeDevice: KCDDeviceSummary? {
        DeviceStoreReducer.targetDevice(in: devices, selectedID: selectedTargetDeviceID)
    }

    /// Every paired device, in picker order (connected first). The picker is
    /// hidden unless more than one exists.
    private var allPairedDevices: [KCDDeviceSummary] {
        DeviceStoreReducer.orderedPairedDevices(in: devices)
    }

    private var selectedDeviceNotifications: [KCDRemoteNotification] {
        guard let id = activeDevice?.id else { return [] }
        return notifications.filter { $0.deviceID == id }
    }

    /// Animated page used by the gesture owner and the arrow buttons. The
    /// offset animates to ±page width, then the selection swaps and the
    /// offset resets without animation so identities slide invisibly.
    private func pageMedia(_ direction: Int) {
        let choices = mediaChoices
        guard !isSettling, direction != 0, choices.count > 1,
              let next = KCDMediaSelection.nextDeviceID(
                selectedID: selectedMedia(in: choices)?.device.id,
                choices: choices.map { $0.device.id },
                direction: direction
              ) else { return }
        let pageWidth = Self.mediaPageWidth
        let token = UUID()
        settleToken = token
        settleDirection = direction
        if reduceMotion {
            var transaction = Transaction()
            transaction.animation = nil
            withTransaction(transaction) {
                onTargetDeviceSelected(next)
                pager.resetDrag()
            }
            return
        }
        isSettling = true
        settleOffset = CGFloat(pager.dragOffset)
        withAnimation(.interpolatingSpring(stiffness: 260, damping: 26)) {
            settleOffset = CGFloat(-direction) * pageWidth
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(320))
            guard settleToken == token, isSettling else { return }
            var transaction = Transaction()
            transaction.animation = nil
            withTransaction(transaction) {
                onTargetDeviceSelected(next)
                settleOffset = nil
                pager.resetDrag()
            }
            isSettling = false
        }
    }

    private func springBackPager() {
        guard !isSettling else { return }
        let token = UUID()
        settleToken = token
        if reduceMotion {
            pager.resetDrag()
            return
        }
        isSettling = true
        settleDirection = 1
        settleOffset = CGFloat(pager.dragOffset)
        withAnimation(.interpolatingSpring(stiffness: 260, damping: 26)) {
            settleOffset = 0
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(320))
            guard settleToken == token else { return }
            settleOffset = nil
            pager.resetDrag()
            isSettling = false
        }
    }

    private func configurePager(choices: [(device: KCDDeviceSummary, media: KCDMediaState)]) {
        pager.pageCount = choices.count
        pager.reduceMotion = reduceMotion
        pager.onCommit = { direction in pageMedia(direction) }
        pager.onSpringBack = { springBackPager() }
    }

    private var daemonStopped: Bool {
        if case .daemonStopped = state { return true }
        return false
    }

    private var confirmationPresented: Binding<Bool> {
        Binding(get: { confirmation != nil }, set: { if !$0 { confirmation = nil } })
    }

    /// Panel (320) minus the horizontal padding (14pt each side).
    private static let mediaPageWidth: CGFloat = 292

    private var mediaExpandedHeight: CGFloat {
        // Constant while a device set is shown, so paging never moves the
        // header (Track A step 4). The error line is global to quick actions,
        // so it moves every card's height together rather than per page.
        let choices = mediaChoices
        guard !choices.isEmpty else { return 0 }
        return choices.map {
            MediaCardView.expandedHeight(for: $0.media, hasError: quickActions.error != nil)
        }.max() ?? 0
    }

    private var mediaContainer: some View {
        CollapsingMediaScrollContainer(expandedHeight: mediaExpandedHeight,
                                       hasPlayer: selectedMedia != nil,
                                       isPanelOpen: isPanelOpen,
                                       reduceTransparency: reduceTransparency) { progress in
            selectedMediaCard(progress: progress)
        } content: {
            panelContent
        }
    }

    private struct PagerEntry: Identifiable {
        var id: String { device.id }
        let device: KCDDeviceSummary
        let media: KCDMediaState
        let index: Int
        let relative: Int
    }

    /// The selected card plus its immediate neighbours, keyed stably by
    /// device so artwork/assistant state survives paging (no recreation).
    private func pagerEntries(choices: [(device: KCDDeviceSummary, media: KCDMediaState)],
                              selectedIndex: Int, renderOffset: CGFloat) -> [PagerEntry] {
        let pageWidth = Self.mediaPageWidth
        return choices.enumerated().compactMap { index, choice in
            let relative: Int
            if choices.count == 2, index != selectedIndex {
                // With two devices prev and next are the same phone; render
                // it on the side matching the drag/settle direction only.
                let direction = isSettling ? settleDirection
                    : (renderOffset < 0 ? 1 : renderOffset > 0 ? -1 : 1)
                relative = direction
            } else {
                var value = index - selectedIndex
                if value > choices.count / 2 { value -= choices.count }
                if value < -choices.count / 2 { value += choices.count }
                relative = value
            }
            guard abs(relative) <= 1 else { return nil }
            _ = pageWidth
            return PagerEntry(device: choice.device, media: choice.media,
                              index: index, relative: relative)
        }
    }

    @ViewBuilder
    private func selectedMediaCard(progress: CGFloat) -> some View {
        let choices = mediaChoices
        if !choices.isEmpty {
            let selectedIndex = selectedMediaIndex(in: choices)
            let renderOffset = settleOffset ?? CGFloat(pager.dragOffset)
            ZStack(alignment: .top) {
                ForEach(pagerEntries(choices: choices, selectedIndex: selectedIndex,
                                     renderOffset: renderOffset)) { entry in
                    MediaCardView(media: entry.media, deviceID: entry.device.id,
                                  connected: true, pluginEnabled: capabilities?.plugins["MPRIS"] != false,
                                  isPanelOpen: isPanelOpen, actions: quickActions, layout: .featured,
                                  collapseProgress: Double(progress), deviceName: entry.device.name,
                                  pageIndex: entry.index, pageCount: choices.count,
                                  onMediaPage: pageMedia)
                        .id(entry.device.id)
                        .frame(width: Self.mediaPageWidth, alignment: .topLeading)
                        .offset(x: CGFloat(entry.relative) * Self.mediaPageWidth + renderOffset)
                        .allowsHitTesting(entry.index == selectedIndex && !isSettling)
                        .accessibilityHidden(entry.index != selectedIndex)
                }
            }
            .frame(width: Self.mediaPageWidth, alignment: .center)
            .clipped()
            .overlay {
                MediaPagerScrollView(model: pager, pageWidth: Self.mediaPageWidth)
                    .allowsHitTesting(false)
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Media player, device \(selectedIndex + 1) of \(choices.count)")
            .accessibilityAdjustableAction { direction in
                pageMedia(direction == .increment ? 1 : -1)
            }
            .help("Scroll horizontally or Shift-scroll to switch devices. Scroll vertically over the artwork to adjust volume.")
            .onAppear {
                configurePager(choices: choices)
            }
            .onChange(of: reduceMotion) { _, value in pager.reduceMotion = value }
            .onChange(of: choices.map { $0.device.id }) { _, ids in
                pager.pageCount = ids.count
                // A device set change mid-drag cancels the drag and snaps to
                // the resolved selection (Track A constraints).
                if pager.dragOffset != 0 || isSettling {
                    settleToken = UUID()
                    isSettling = false
                    settleOffset = nil
                    pager.cancelDrag()
                }
            }
        }
    }

    private var panelContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            deviceList
            divider
            quickActionsSection
            if !transfers.isEmpty { activitySection }
            if !selectedDeviceNotifications.isEmpty { notificationSection }
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 10)
    }

    private var panelRoot: some View {
        VStack(spacing: 0) {
            mediaContainer
            footer
        }
        .frame(width: 320, height: 520)
        .background { panelBackground }
    }

    @ViewBuilder
    private var panelBackground: some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        if reduceTransparency {
            shape.fill(Color(nsColor: .windowBackgroundColor))
        } else {
            shape.fill(.ultraThinMaterial)
        }
    }

    private var stateBehavior: some View {
        panelRoot
        .task(id: daemonStopped) { await daemonControl.refreshServiceStatus() }
        // No media-driven write-back of the target: the carousel resolves its
        // display selection from the shared target without mutating it, so a
        // target with no eligible media is never clobbered to the first choice.
    }

    private var animatedPanel: some View {
        stateBehavior
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: expandedDeviceID)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: otherDevicesExpanded)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: moreActionsExpanded)
        // Note: no animation keyed to the media selection here (BH-01/Track A);
        // only the pager itself animates, so nothing below the player moves.
    }

    private var confirmationPanel: some View {
        animatedPanel
        .confirmationDialog(confirmationTitle, isPresented: confirmationPresented) {
            switch confirmation {
            case .unpair(let id):
                Button("Unpair", role: .destructive) { pairing.unpair(deviceID: id) }
            case .accept(let id):
                Button("Accept") { pairing.accept(deviceID: id) }
            case .refuse(let id):
                Button("Refuse", role: .destructive) { pairing.refuse(deviceID: id) }
            case nil:
                EmptyView()
            }
            Button("Cancel", role: .cancel) { confirmation = nil }
        } message: {
            Text(confirmationMessage)
        }
        .fileImporter(isPresented: $isFileImporterPresented, allowedContentTypes: [.item], allowsMultipleSelection: true) { result in
            guard let activeDevice else { return }
            switch result {
            case .success(let urls): quickActions.sendFiles(urls, to: activeDevice.id, deviceName: activeDevice.name)
            case .failure(let error): quickActions.reportError(error.localizedDescription)
            }
        }
    }

    private var modalPanel: some View {
        confirmationPanel
        .onChange(of: isFileImporterPresented) { _, presented in
            modalStateChanged(presented || confirmationPresented.wrappedValue)
        }
        .onChange(of: confirmationPresented.wrappedValue) { _, presented in
            modalStateChanged(presented || isFileImporterPresented)
        }
    }

    var body: some View {
        modalPanel
        .task(id: feedbackKey) {
            guard !feedbackKey.isEmpty else { return }
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled else { return }
            quickActions.clearFeedback()
        }
    }

    private var deviceList: some View {
        VStack(alignment: .leading, spacing: 2) {
            sectionHeading("Devices")
                .padding(.bottom, 3)
            ForEach(pairedDevices) { device in
                deviceRow(device)
                if expandedDeviceID == device.id { expandedDeviceDetails(device) }
            }
            if pairedDevices.isEmpty, !daemonStopped {
                Text("No connected devices")
                    .font(.system(size: 13)).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
            }
            otherDevicesDisclosure
            if daemonStopped { startDaemonRow }
        }
        .padding(.top, 10)
    }

    private func deviceRow(_ device: KCDDeviceSummary) -> some View {
        let isExpanded = expandedDeviceID == device.id
        let online = device.connected && !daemonStopped
        return Button {
            expandedDeviceID = isExpanded ? nil : device.id
        } label: {
            HStack(spacing: 9) {
                Image(systemName: device.type == "desktop" ? "desktopcomputer" : "iphone")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(online ? Color.white : Color.secondary)
                    .frame(width: 28, height: 28)
                    .background(online ? Color.accentColor : Color.primary.opacity(0.07), in: Circle())
                Text(device.name)
                    .font(.system(size: 13, weight: .medium))
                    .lineLimit(1)
                    .foregroundStyle(online ? .primary : .secondary)
                Spacer(minLength: 4)
                Text(online ? (device.battery.map { "\($0.charge)%" } ?? "Connected") : "Offline")
                    .font(.system(size: 12, weight: .regular).monospacedDigit())
                    .foregroundStyle(online ? .secondary : .tertiary)
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.tertiary)
                    .rotationEffect(.degrees(isExpanded ? 90 : 0))
                    .frame(width: 14)
            }
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity, minHeight: 36)
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .background(hoveredDeviceID == device.id ? Color.primary.opacity(0.07) : .clear,
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hoveredDeviceID = $0 ? device.id : nil }
        .accessibilityLabel("\(device.name), \(online ? "connected" : "offline")\(device.battery.map { ", battery \($0.charge) percent" } ?? "")")
        .accessibilityHint(isExpanded ? "Hide device details" : "Show device details")
        .contextMenu {
            Button("Copy Device ID") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(device.id, forType: .string)
            }
            Button("Unpair…", role: .destructive) { confirmation = .unpair(device.id) }
        }
    }

    @ViewBuilder
    private func expandedDeviceDetails(_ device: KCDDeviceSummary) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 12) {
                if let battery = device.battery {
                    Label("\(battery.charge)%\(battery.charging ? " Charging" : "")", systemImage: "battery.100percent")
                }
                if let network = networkDescription(device) {
                    Label(network, systemImage: "antenna.radiowaves.left.and.right")
                }
            }
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
            Button("Unpair…", role: .destructive) { confirmation = .unpair(device.id) }
                .font(.system(size: 12))
                    .frame(minHeight: 36, alignment: .leading)
        }
        .padding(.leading, 37)
        .padding(.top, 3)
        .padding(.bottom, 6)
        .transition(.opacity.combined(with: .move(edge: .top)))
    }

    private var otherDevicesDisclosure: some View {
        VStack(alignment: .leading, spacing: 2) {
            Button { otherDevicesExpanded.toggle() } label: {
                HStack {
                    Text("Other Devices").font(.system(size: 13, weight: .medium)).foregroundStyle(.primary)
                    Text("\(unpairedDevices.count)").font(.system(size: 12)).foregroundStyle(.tertiary)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .semibold)).foregroundStyle(.tertiary)
                        .rotationEffect(.degrees(otherDevicesExpanded ? 90 : 0))
                }
                .padding(.horizontal, 6)
                .frame(maxWidth: .infinity, minHeight: 36)
                .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .background(hoveredDeviceID == "__other_devices" ? Color.primary.opacity(0.07) : .clear,
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .buttonStyle(.plain)
            .onHover { hoveredDeviceID = $0 ? "__other_devices" : nil }
            .accessibilityHint(otherDevicesExpanded ? "Hide nearby devices" : "Show nearby devices")

            if otherDevicesExpanded {
                if unpairedDevices.isEmpty {
                    Text("No other devices discovered.")
                        .font(.system(size: 12)).foregroundStyle(.secondary)
                        .frame(minHeight: 30, alignment: .leading)
                }
                ForEach(unpairedDevices) { candidate in unpairedDeviceRow(candidate) }
                HStack {
                    Spacer()
                    Button(pairing.isDiscovering ? "Stop Discovering" : "Discover Devices") {
                        pairing.setDiscovering(!pairing.isDiscovering)
                    }
                    .font(.system(size: 12, weight: .medium))
                    .disabled(pairing.busyDeviceID != nil)
                }
                .padding(.horizontal, 6)
                .frame(maxWidth: .infinity, minHeight: 36)
                if let error = pairing.error {
                    Text(error).font(.system(size: 12)).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    @ViewBuilder
    private func unpairedDeviceRow(_ candidate: KCDDeviceSummary) -> some View {
        HStack(spacing: 8) {
            Image(systemName: candidate.type == "desktop" ? "desktopcomputer" : "iphone")
                .font(.system(size: 12)).foregroundStyle(.secondary).frame(width: 20)
            Text(candidate.name).font(.system(size: 13)).lineLimit(1)
            Spacer(minLength: 4)
            if candidate.state == "PAIR_REQUESTED_BY_PEER" {
                Button("Refuse") { confirmation = .refuse(candidate.id) }
                Button("Accept") { confirmation = .accept(candidate.id) }
            } else if candidate.state == "PAIR_REQUESTED" {
                Text(candidate.verificationKey ?? "Waiting…").font(.system(size: 11, design: .monospaced))
            } else if candidate.state == "PAIRED" {
                Text("Offline").foregroundStyle(.secondary)
                Button("Unpair…", role: .destructive) { confirmation = .unpair(candidate.id) }
            } else {
                Button("Pair") { pairing.requestPairing(deviceID: candidate.id) }
            }
        }
        .font(.system(size: 12))
        .frame(minHeight: 36)
        .disabled(pairing.busyDeviceID != nil)
        if candidate.state == "PAIR_REQUESTED_BY_PEER" {
            Text("Verification code: \(candidate.verificationKey ?? "Waiting…")")
                .font(.system(size: 11, design: .monospaced)).foregroundStyle(.secondary)
                .padding(.leading, 28)
        }
    }

    @ViewBuilder
    private var startDaemonRow: some View {
        HStack(spacing: 8) {
            Text("kcd is stopped").font(.system(size: 13)).foregroundStyle(.secondary)
            Spacer()
            Button(daemonControl.isStarting ? "Starting…" : "Start kcd") {
                Task { await daemonControl.start() }
            }
            .font(.system(size: 13, weight: .medium))
            .disabled(daemonControl.isChangingService)
        }
        .frame(minHeight: 38)
        if let error = daemonControl.startError {
            Text(error).font(.system(size: 12)).foregroundStyle(.red)
        }
    }

    /// Compact target picker shown in the Quick Actions header, left of the
    /// disclosure chevron. Hidden entirely with one or zero paired devices.
    @ViewBuilder
    private func targetDevicePicker(target: KCDDeviceSummary?) -> some View {
        if allPairedDevices.count > 1 {
            let targetName = target?.name ?? "No connected phone"
            Menu {
                ForEach(allPairedDevices) { candidate in
                    Button {
                        onTargetDeviceSelected(candidate.id)
                    } label: {
                        HStack(spacing: 6) {
                            if candidate.id == target?.id {
                                Image(systemName: "checkmark")
                            }
                            if let symbol = transportSymbol(candidate) {
                                Image(systemName: symbol)
                            }
                            Text(candidate.name)
                            Spacer()
                            if candidate.connected {
                                if let battery = candidate.battery {
                                    Text("\(battery.charge)%")
                                }
                            } else {
                                Text("Offline")
                            }
                        }
                    }
                    .disabled(!candidate.connected)
                }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "iphone")
                        .font(.system(size: 11, weight: .medium))
                    Text(targetName)
                        .font(.system(size: 12, weight: .medium))
                        .lineLimit(1)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
                .frame(height: 28)
                .contentShape(Rectangle())
            }
            .menuStyle(.borderlessButton)
            .accessibilityLabel("Send to, \(targetName)")
            .help("Send to \(targetName)")
        }
    }

    /// Transport icon from the daemon-reported transport; falls back to the
    /// Wi-Fi icon only when signal data proves a network connection. Unknown
    /// transports show no icon rather than a guessed one.
    private func transportSymbol(_ device: KCDDeviceSummary) -> String? {
        switch device.transport?.lowercased() {
        case "bluetooth":
            return "bluetooth"
        case "tcp", "wifi", "wlan", "lan":
            return "wifi"
        case .some:
            return nil
        case nil:
            return device.signal == nil ? nil : "wifi"
        }
    }

    private var quickActionsSection: some View {
        // Quick actions target the explicit target device (see activeDevice).
        let device = activeDevice
        let plugins = capabilities?.plugins ?? [:]
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                sectionHeading("Quick Actions")
                Spacer()
                targetDevicePicker(target: device)
                Button { moreActionsExpanded.toggle() } label: {
                    Image(systemName: moreActionsExpanded ? "chevron.down" : "chevron.right")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(moreActionsExpanded ? "Hide other quick actions" : "Show other quick actions")
                .help(moreActionsExpanded ? "Hide other quick actions" : "Show other quick actions")
            }
            HStack(spacing: 0) {
                actionButton("Ring", symbol: "bell", device: device, enabled: device != nil && plugins["FindMyPhone"] != false) {
                    if let device {
                        quickActions.perform("findmyphone", deviceID: device.id, deviceName: device.name,
                                             successMessage: device.name.isEmpty ? "Phone is ringing" : "Ringing \(device.name)")
                    }
                }
                actionButton("Clipboard", symbol: "doc.on.clipboard", device: device, enabled: device != nil && plugins["Clipboard"] != false) {
                    if let device {
                        quickActions.perform("clipboard_push", deviceID: device.id, deviceName: device.name,
                                             successMessage: "Clipboard sent")
                    }
                }
                actionButton("Send File", symbol: "paperplane", device: device, enabled: device != nil && plugins["Share"] != false) {
                    isFileImporterPresented = true
                }
            }
            if moreActionsExpanded {
              HStack(spacing: 0) {
                actionButton("Ping", symbol: "waveform", device: device, enabled: device != nil && plugins["Ping"] != false) {
                    if let device {
                        quickActions.perform("ping", deviceID: device.id, deviceName: device.name,
                                             successMessage: device.name.isEmpty ? "Ping sent" : "Pinging \(device.name)")
                    }
                }
                actionButton(device?.sftp?.mounted == true ? "Unmount Files" : "Mount Files",
                             symbol: device?.sftp?.mounted == true ? "externaldrive.badge.minus" : "externaldrive",
                             device: device, enabled: device != nil && plugins["SFTP"] != false) {
                    if let device {
                        quickActions.toggleSFTP(deviceID: device.id, mounted: device.sftp?.mounted == true,
                                                deviceName: device.name)
                    }
                }
                actionButton("Screenshot", symbol: "viewfinder", device: device, enabled: device != nil && plugins["Share"] != false) {
                    if let device { quickActions.captureScreenshot(to: device.id, deviceName: device.name) }
                }
              }
            }
            if let error = quickActions.error {
                Text(error).font(.system(size: 12)).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true)
            } else if let message = quickActions.message {
                Text(message).font(.system(size: 12)).foregroundStyle(.secondary)
            }
            if let error = pairing.error {
                Text(error).font(.system(size: 12)).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.top, 9)
    }

    private func actionButton(_ title: String, symbol: String, device: KCDDeviceSummary?, enabled: Bool,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: symbol)
                    .font(.system(size: 15, weight: .medium))
                    .frame(width: 36, height: 36)
                    .background(Color.primary.opacity(0.07), in: Circle())
                Text(title).font(.system(size: 11)).lineLimit(1).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, minHeight: 54)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled || quickActions.isBusy)
        .foregroundStyle(.primary)
        .help(device.map { "Send \(title) to \($0.name)" } ?? "No connected phone")
        .accessibilityLabel(title)
        .accessibilityHint(device?.name ?? "No connected phone")
    }

    private var activitySection: some View {
        VStack(alignment: .leading, spacing: 5) {
            divider
            sectionHeading("Recent Activity")
            ForEach(transfers.suffix(3).reversed()) { transfer in
                HStack(spacing: 6) {
                    Image(systemName: transfer.success == true ? "checkmark.circle" : transfer.success == false ? "xmark.circle" : "arrow.up.circle")
                        .foregroundStyle(transfer.success == false ? .red : .secondary)
                    Text(transfer.file).font(.system(size: 12)).lineLimit(1)
                    // Rows carry only the device ID; name it (looked up from
                    // current devices, never invented) when more than one
                    // phone is paired, so the recipient is unambiguous.
                    if allPairedDevices.count > 1,
                       let deviceName = devices.first(where: { $0.id == transfer.deviceID })?.name {
                        Text(deviceName).font(.system(size: 11)).foregroundStyle(.tertiary).lineLimit(1)
                    }
                    Spacer()
                    Text(activityStatus(transfer)).font(.system(size: 11)).foregroundStyle(.secondary)
                }
                .frame(minHeight: 28)
            }
        }
        .padding(.top, 2)
    }

    private var notificationSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            divider
            sectionHeading("Notifications")
            ForEach(selectedDeviceNotifications.suffix(3).reversed()) { item in
                NotificationCardView(
                    item: item,
                    draft: Binding(
                        get: { replies.draft(for: item.id) },
                        set: { replies.setDraft($0, for: item.id) }
                    ),
                    phase: replies.phase(for: item.id),
                    isExpanded: expandedNotificationID == item.id,
                    isHovered: hoveredNotificationID == item.id,
                    isDismissing: dismissalState.contains(item.id),
                    canSend: replies.canSend(for: item.id, requestReplyID: item.requestReplyId),
                    onToggleReply: { toggleReply(for: item) },
                    onSend: { sendReply(item) },
                    onDismiss: { dismissNotification(item) },
                    onAction: { notificationController.perform(item, action: $0) }
                )
                .onHover { hoveredNotificationID = $0 ? item.id : nil }
                .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
            }
            if let error = notificationController.error {
                Text(error)
                    .font(.system(size: 11))
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: selectedDeviceNotifications.map(\.id))
        .onChange(of: selectedDeviceNotifications.map(\.id)) { _, ids in
            replies.prune(keeping: Set(ids))
            dismissalState.retain(only: Set(ids))
            if let expanded = expandedNotificationID, !ids.contains(expanded) {
                expandedNotificationID = nil
            }
            if let hovered = hoveredNotificationID, !ids.contains(hovered) {
                hoveredNotificationID = nil
            }
        }
    }

    private func toggleReply(for item: KCDRemoteNotification) {
        guard item.requestReplyId != nil else { return }
        expandedNotificationID = expandedNotificationID == item.id ? nil : item.id
    }

    private func sendReply(_ item: KCDRemoteNotification) {
        guard let text = replies.beginSend(for: item.id, requestReplyID: item.requestReplyId) else { return }
        Task { @MainActor in
            do {
                try await notificationController.reply(item, message: text)
                replies.succeed(for: item.id)
            } catch {
                replies.fail(for: item.id, error: error.localizedDescription)
            }
        }
    }

    private func dismissNotification(_ item: KCDRemoteNotification) {
        guard dismissalState.begin(item.id) else { return }
        // Keep the reply layout as-is during dismissal: collapsing it while the
        // card is already fading produces the visible jump the user reported.
        Task { @MainActor in
            do {
                try await notificationController.dismiss(item)
                // The in-flight mark stays until the authoritative
                // notification list removes the card. IPC acceptance alone is
                // not a delivery acknowledgement.
            } catch {
                // The card remains present and usable after a failed request.
                dismissalState.fail(item.id)
            }
        }
    }

    private var footer: some View {
        VStack(spacing: 0) {
            divider
            HStack {
                Button(action: onOpenSettings) {
                    Label("Settings", systemImage: "gearshape")
                        .frame(minHeight: 36, alignment: .leading)
                }
                .keyboardShortcut(",", modifiers: .command)
                .buttonStyle(.plain)
                .foregroundStyle(.primary)
                Spacer()
                Button { NSApp.terminate(nil) } label: {
                    Label("Quit", systemImage: "power")
                        .frame(minHeight: 36, alignment: .trailing)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.primary)
            }
        }
        .font(.system(size: 12))
        .padding(.horizontal, 14)
        .padding(.bottom, 4)
    }

    private var divider: some View {
        Divider().padding(.vertical, 7)
    }

    private var feedbackKey: String {
        [quickActions.message, quickActions.error].compactMap { $0 }.joined(separator: "|")
    }

    private var confirmationTitle: String {
        switch confirmation {
        case .unpair: "Unpair device?"
        case .accept: "Accept pairing?"
        case .refuse: "Refuse pairing?"
        case nil: "Pairing"
        }
    }

    private var confirmationMessage: String {
        if case .unpair = confirmation { return "This device will need to be paired again to reconnect." }
        return "Only accept if the verification code matches on both devices."
    }

    private func sectionHeading(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(.secondary)
            .frame(minHeight: 24, alignment: .leading)
    }

    private func networkDescription(_ device: KCDDeviceSummary) -> String? {
        guard let signal = device.signal?.signalStrengths.values.sorted(by: { $0.networkType < $1.networkType }).first else { return nil }
        return signal.networkDetailedType?.isEmpty == false ? signal.networkDetailedType : signal.networkType
    }

    private func activityStatus(_ transfer: KCDFileTransfer) -> String {
        if transfer.success == true { return transfer.direction == .sent ? "Sent" : "Received" }
        if transfer.success == false { return "Failed" }
        if let fraction = transfer.fractionCompleted { return "\(Int(fraction * 100))%" }
        return transfer.direction == .sent ? "Sending" : "Receiving"
    }
}

private struct CollapsingMediaScrollContainer<Player: View, Content: View>: View {
    let expandedHeight: CGFloat
    let hasPlayer: Bool
    let isPanelOpen: Bool
    let reduceTransparency: Bool
    private let player: (CGFloat) -> Player
    private let content: () -> Content

    @State private var scrollOffset: CGFloat = 0

    private var headerExpandedHeight: CGFloat {
        hasPlayer ? expandedHeight + 16 : 0
    }

    private var collapseDistance: CGFloat {
        max(0, headerExpandedHeight - 80)
    }

    private var progress: CGFloat {
        guard hasPlayer, collapseDistance > 0 else { return 0 }
        return min(1, max(0, scrollOffset / collapseDistance))
    }

    init(expandedHeight: CGFloat, hasPlayer: Bool, isPanelOpen: Bool,
         reduceTransparency: Bool,
         @ViewBuilder player: @escaping (CGFloat) -> Player,
         @ViewBuilder content: @escaping () -> Content) {
        self.expandedHeight = expandedHeight
        self.hasPlayer = hasPlayer
        self.isPanelOpen = isPanelOpen
        self.reduceTransparency = reduceTransparency
        self.player = player
        self.content = content
    }

    var body: some View {
        GeometryReader { scrollGeometry in
            ScrollViewReader { scrollProxy in
                ZStack(alignment: .top) {
                    ScrollView {
                        VStack(spacing: 0) {
                            if hasPlayer {
                                Color.clear
                                    .frame(height: headerExpandedHeight)
                                    .overlay(alignment: .topLeading) {
                                        ScrollOffsetProbe { scrollOffset = $0 }
                                            .frame(width: 1, height: 1)
                                            .allowsHitTesting(false)
                                    }
                                    .id("mediaTop")
                            }

                            content()
                                .frame(minHeight: hasPlayer
                                       ? max(0, scrollGeometry.size.height - headerExpandedHeight)
                                       : 0,
                                       alignment: .topLeading)

                            if hasPlayer {
                                Color.clear.frame(height: collapseDistance)
                            }

                            // SwiftUI's modifier is not sufficient on every
                            // macOS scrollbar preference; configure the actual
                            // enclosing NSScrollView as well.
                            PanelScrollConfigurator()
                                .frame(width: 1, height: 1)
                                .allowsHitTesting(false)
                        }
                    }
                    .scrollIndicators(.never)

                    if hasPlayer {
                        player(progress)
                            .frame(height: interpolate(expandedHeight, 72, progress))
                            .padding(.top, interpolate(8, 4, progress))
                            .padding(.horizontal, 14)
                            .frame(height: interpolate(headerExpandedHeight, 80, progress), alignment: .top)
                            .background { playerBackground.opacity(progress) }
                            .overlay(alignment: .bottom) {
                                Divider().padding(.horizontal, 14).opacity(progress)
                            }
                            .zIndex(1)
                    }
                }
                .onAppear {
                    if isPanelOpen, hasPlayer { scrollProxy.scrollTo("mediaTop", anchor: .top) }
                }
                .onChange(of: isPanelOpen) { _, isOpen in
                    guard isOpen, hasPlayer else { return }
                    scrollOffset = 0
                    scrollProxy.scrollTo("mediaTop", anchor: .top)
                }
            }
        }
    }

    private func interpolate(_ expanded: CGFloat, _ compact: CGFloat, _ progress: CGFloat) -> CGFloat {
        expanded + (compact - expanded) * progress
    }

    @ViewBuilder
    private var playerBackground: some View {
        if reduceTransparency { Color(nsColor: .windowBackgroundColor) }
        else { Rectangle().fill(.ultraThinMaterial) }
    }
}

/// Removes the scrollers from the SwiftUI ScrollView's backing NSScrollView.
/// `.scrollIndicators(.hidden)` is a SwiftUI hint; system scrollbar preferences
/// can still leave a legacy NSScroller visible.
private struct PanelScrollConfigurator: NSViewRepresentable {
    func makeNSView(context: Context) -> PanelScrollConfiguratorView {
        PanelScrollConfiguratorView()
    }

    func updateNSView(_ view: PanelScrollConfiguratorView, context: Context) {
        view.configureScrollView()
    }
}

private final class PanelScrollConfiguratorView: NSView {
    private weak var observedScrollView: NSScrollView?
    private var observations: [NSKeyValueObservation] = []
    private var scheduledRetry = false
    private var retryCount = 0

    override func viewDidMoveToSuperview() {
        super.viewDidMoveToSuperview()
        configureScrollView()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        configureScrollView()
        scheduleRetry()
    }

    override func layout() {
        super.layout()
        enforceHiddenScrollers()
    }

    func configureScrollView() {
        guard let scrollView = enclosingScrollView else {
            scheduleRetry()
            return
        }
        scheduledRetry = false
        retryCount = 0
        if observedScrollView !== scrollView {
            observations.removeAll()
            observedScrollView = scrollView
            observations = [
                scrollView.observe(\.hasVerticalScroller, options: [.new]) { [weak self] _, _ in
                    self?.enforceHiddenScrollers()
                },
                scrollView.observe(\.hasHorizontalScroller, options: [.new]) { [weak self] _, _ in
                    self?.enforceHiddenScrollers()
                },
                scrollView.observe(\.autohidesScrollers, options: [.new]) { [weak self] _, _ in
                    self?.enforceHiddenScrollers()
                },
            ]
        }
        enforceHiddenScrollers()
    }

    private func enforceHiddenScrollers() {
        guard let scrollView = observedScrollView ?? enclosingScrollView else {
            scheduleRetry()
            return
        }
        if observedScrollView == nil {
            configureScrollView()
            return
        }
        if scrollView.hasVerticalScroller {
            scrollView.hasVerticalScroller = false
        }
        if scrollView.hasHorizontalScroller {
            scrollView.hasHorizontalScroller = false
        }
        if !scrollView.autohidesScrollers {
            scrollView.autohidesScrollers = true
        }
    }

    /// The SwiftUI hierarchy can attach this probe before its enclosing
    /// NSScrollView exists. Retry once on the next run-loop turn instead of
    /// polling or installing repeated timers.
    private func scheduleRetry() {
        guard !scheduledRetry, retryCount < 3 else { return }
        scheduledRetry = true
        retryCount += 1
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.scheduledRetry = false
            self.configureScrollView()
        }
    }
}

private struct ScrollOffsetProbe: NSViewRepresentable {
    let onChange: (CGFloat) -> Void

    func makeNSView(context: Context) -> ScrollOffsetProbeView {
        let view = ScrollOffsetProbeView()
        view.onChange = onChange
        return view
    }

    func updateNSView(_ view: ScrollOffsetProbeView, context: Context) {
        view.onChange = onChange
        view.attachToScrollView()
    }
}

private final class ScrollOffsetProbeView: NSView {
    var onChange: ((CGFloat) -> Void)?
    private weak var observedClipView: NSClipView?
    private var boundsObserver: NSObjectProtocol?
    private var lastPublishedOffset: CGFloat?
    private var pendingOffset: CGFloat?
    private var publishScheduled = false

    override func viewDidMoveToSuperview() {
        super.viewDidMoveToSuperview()
        attachToScrollView()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        attachToScrollView()
    }

    func attachToScrollView() {
        guard let clipView = enclosingScrollView?.contentView else { return }
        guard observedClipView !== clipView else {
            publishOffset()
            return
        }

        detachFromScrollView()
        observedClipView = clipView
        clipView.postsBoundsChangedNotifications = true
        boundsObserver = NotificationCenter.default.addObserver(
            forName: NSView.boundsDidChangeNotification,
            object: clipView,
            queue: .main
        ) { [weak self] _ in
            self?.publishOffset()
        }
        publishOffset()
    }

    private func publishOffset() {
        let offset = max(0, observedClipView?.bounds.origin.y ?? 0)
        pendingOffset = offset
        guard !publishScheduled else { return }
        publishScheduled = true
        // updateNSView can call attachToScrollView synchronously; publishing
        // the state change on the next run-loop turn avoids mutating SwiftUI
        // state during a view update.
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.publishScheduled = false
            guard self.observedClipView != nil, let offset = self.pendingOffset else { return }
            self.pendingOffset = nil
            guard self.lastPublishedOffset.map({ abs($0 - offset) > 0.1 }) ?? true else { return }
            self.lastPublishedOffset = offset
            self.onChange?(offset)
        }
    }

    private func detachFromScrollView() {
        if let boundsObserver {
            NotificationCenter.default.removeObserver(boundsObserver)
            self.boundsObserver = nil
        }
        observedClipView = nil
        lastPublishedOffset = nil
        pendingOffset = nil
    }

    deinit {
        if let boundsObserver {
            NotificationCenter.default.removeObserver(boundsObserver)
        }
    }
}

@MainActor
private struct PanelPreview: View {
    let state: KCDPanelState
    let devices: [KCDDeviceSummary]

    var body: some View {
        let client = IPCClient()
        let store = DeviceStore()
        let pairing = PairingController(client: client, deviceStore: store)
        PanelView(state: state, capabilities: nil, daemonControl: DaemonControl(),
                  pairing: pairing,
                  notificationController: NotificationController(client: client, store: store, pairing: pairing),
                  devices: devices, quickActions: QuickActionsController(client: client, deviceStore: store))
    }
}

private func previewMedia(playing: Bool) -> KCDMediaState {
    let status = playing ? "Playing" : "Paused"
    let data = """
    {"player":"Music","title":"Midnight City","artist":"M83","album":"Hurry Up, We're Dreaming","albumArtUrl":"","length":229000,"pos":103000,"posAnchorMs":0,"isPlaying":\(playing),"volume":70,"canControl":true,"canGoNext":true,"canGoPrevious":true,"canPause":true,"canPlay":true,"canSeek":true,"playbackStatus":"\(status)"}
    """.data(using: .utf8)!
    return try! JSONDecoder().decode(KCDMediaState.self, from: data)
}

#Preview("Playing") {
    PanelPreview(state: .connected(KCDDeviceSummary(id: "p1", name: "BETHRÖ", type: "phone", state: "PAIRED", connected: true,
                                                    connectedSince: 1, battery: KCDBatteryStatus(charge: 55, charging: false, batteryAgeMs: 0),
                                                    media: previewMedia(playing: true))),
                 devices: [KCDDeviceSummary(id: "p1", name: "BETHRÖ", type: "phone", state: "PAIRED", connected: true,
                                             connectedSince: 1, battery: KCDBatteryStatus(charge: 55, charging: false, batteryAgeMs: 0),
                                             media: previewMedia(playing: true))])
}

#Preview("Paused") {
    let device = KCDDeviceSummary(id: "p1", name: "BETHRÖ", type: "phone", state: "PAIRED", connected: true,
                                 connectedSince: 1, media: previewMedia(playing: false))
    PanelPreview(state: .connected(device), devices: [device])
}

#Preview("No media") {
    let device = KCDDeviceSummary(id: "p1", name: "BETHRÖ", type: "phone", state: "PAIRED", connected: true)
    PanelPreview(state: .connected(device), devices: [device])
}

#Preview("Two devices") {
    let first = KCDDeviceSummary(id: "p1", name: "BETHRÖ", type: "phone", state: "PAIRED", connected: true,
                                connectedSince: 1, battery: KCDBatteryStatus(charge: 55, charging: false, batteryAgeMs: 0),
                                media: previewMedia(playing: true))
    let second = KCDDeviceSummary(id: "p2", name: "itel RS4", type: "phone", state: "PAIRED", connected: false,
                                 battery: KCDBatteryStatus(charge: 28, charging: false, batteryAgeMs: 0))
    PanelPreview(state: .connected(first), devices: [second, first])
}

#Preview("Offline") {
    let device = KCDDeviceSummary(id: "p1", name: "BETHRÖ", type: "phone", state: "PAIRED", connected: false)
    PanelPreview(state: .pairedOffline(device), devices: [device])
}

#Preview("Daemon stopped") {
    PanelPreview(state: .daemonStopped, devices: [])
}
