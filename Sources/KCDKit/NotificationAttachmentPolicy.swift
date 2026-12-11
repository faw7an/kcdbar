import Foundation

/// Validates the daemon-provided image before it is handed to
/// UserNotifications. The same bounds are used by the in-panel card.
public enum KCDNotificationAttachmentPolicy {
    public static let maxBytes = 1_048_576

    public static func sourceImageURL(_ path: String) -> URL? {
        guard !path.isEmpty else { return nil }
        let url = URL(fileURLWithPath: path)
        guard url.isFileURL,
              let values = try? url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey]),
              values.isRegularFile == true,
              let size = values.fileSize,
              size > 0,
              size <= maxBytes else {
            return nil
        }
        return url
    }

    /// Sniffs the image format from the leading bytes so the notification
    /// attachment carries the real type hint and filename extension instead
    /// of hard-coded PNG (BH-15); a JPEG/WebP icon otherwise fails
    /// attachment validation while the in-panel card renders it fine.
    /// Returns a UTI identifier and preferred extension.
    public static func imageType(fromPrefix prefix: Data) -> (utType: String, fileExtension: String) {
        let bytes = [UInt8](prefix)
        func matches(_ magic: [UInt8], at offset: Int = 0) -> Bool {
            guard bytes.count >= offset + magic.count else { return false }
            return Array(bytes[offset..<(offset + magic.count)]) == magic
        }
        if matches([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]) {
            return ("public.png", "png")
        }
        if matches([0xFF, 0xD8, 0xFF]) {
            return ("public.jpeg", "jpg")
        }
        if matches([0x47, 0x49, 0x46, 0x38]) { // GIF8
            return ("com.compuserve.gif", "gif")
        }
        if matches([0x52, 0x49, 0x46, 0x46]) && matches([0x57, 0x45, 0x42, 0x50], at: 8) { // RIFF....WEBP
            return ("org.webmproject.webp", "webp")
        }
        if matches([0x42, 0x4D]) { // BM
            return ("com.microsoft.bmp", "bmp")
        }
        return ("public.png", "png")
    }

    public static func imageType(forFileAt url: URL) -> (utType: String, fileExtension: String) {
        guard let handle = try? FileHandle(forReadingFrom: url),
              let prefix = try? handle.read(upToCount: 16) else {
            return imageType(fromPrefix: Data())
        }
        defer { try? handle.close() }
        return imageType(fromPrefix: prefix)
    }
}
