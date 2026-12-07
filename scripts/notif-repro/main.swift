import AppKit
import UserNotifications

// Variant is passed by the wrapper script as the last command-line argument:
// A plain, B attachment, C attachment + message shape, D C with a fresh bundle
// ID, E message shape without an attachment.
let variant = CommandLine.arguments.dropFirst().last?.uppercased() ?? "A"
let replyCategory = "KCD_REPRO_REPLY"

final class ReproDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSLog(
            "KCDRepro: launched variant=\(variant) bundle=\(Bundle.main.bundleIdentifier ?? "nil") icon=\(Bundle.main.path(forResource: "AppIcon", ofType: "icns") ?? "nil")"
        )
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        center.setNotificationCategories([
            UNNotificationCategory(
                identifier: replyCategory,
                actions: [
                    UNTextInputNotificationAction(
                        identifier: "KCD_REPRO_REPLY_ACTION",
                        title: "Reply",
                        options: [],
                        textInputButtonTitle: "Send",
                        textInputPlaceholder: "Message"
                    )
                ],
                intentIdentifiers: []
            )
        ])

        center.requestAuthorization(options: [.alert, .sound]) { granted, error in
            DispatchQueue.main.async {
                self.post(center: center, granted: granted, authorizationError: error)
            }
        }
    }

    private func post(center: UNUserNotificationCenter, granted: Bool, authorizationError: Error?) {
        let content = UNMutableNotificationContent()
        content.title = "KCD repro \(variant)"
        content.body = "Variant \(variant)"
        content.sound = .default

        let withAttachment = ["B", "C", "D"].contains(variant)
        let withMessageShape = ["C", "D", "E"].contains(variant)

        if withAttachment, let url = Bundle.main.url(forResource: "attachment", withExtension: "png") {
            let copy = FileManager.default.temporaryDirectory
                .appendingPathComponent("kcd-repro-\(UUID().uuidString).png")
            do {
                try FileManager.default.copyItem(at: url, to: copy)
                let attachment = try UNNotificationAttachment(
                    identifier: "kcd-repro-attachment",
                    url: copy,
                    options: [UNNotificationAttachmentOptionsTypeHintKey: "public.png"]
                )
                content.attachments = [attachment]
            } catch {
                NSLog("KCDRepro: attachment error \(error.localizedDescription)")
            }
        }

        if withMessageShape {
            content.subtitle = "Source app"
            content.threadIdentifier = "kcd-repro-thread"
            content.categoryIdentifier = replyCategory
        }

        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: nil
        )

        center.add(request) { addError in
            NSLog(
                "KCDRepro: variant=\(variant) granted=\(granted) authError=\(authorizationError?.localizedDescription ?? "nil") addError=\(addError?.localizedDescription ?? "nil")"
            )
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                NSApp.terminate(nil)
            }
        }
    }
}

let app = NSApplication.shared
let delegate = ReproDelegate()
app.delegate = delegate
_ = app.setActivationPolicy(.accessory)
app.run()
