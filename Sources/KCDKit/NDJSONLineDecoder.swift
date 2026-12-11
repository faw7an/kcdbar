import Foundation

public struct NDJSONLineDecoder: Sendable {
    /// Longest accepted line. A peer that never sends `\n` cannot grow the
    /// buffer without bound (BH-19); the oversized line is discarded up to
    /// the next newline and decoding resumes there.
    public static let defaultMaxLineLength = 1_048_576

    private var buffer = Data()
    private var discardingOversizedLine = false
    private let maxLineLength: Int

    public init(maxLineLength: Int = NDJSONLineDecoder.defaultMaxLineLength) {
        self.maxLineLength = max(1, maxLineLength)
    }

    public mutating func append(_ data: Data) -> [Data] {
        buffer.append(data)
        var lines: [Data] = []
        while true {
            if discardingOversizedLine {
                guard let newline = buffer.firstIndex(of: 0x0A) else {
                    buffer.removeAll(keepingCapacity: true)
                    break
                }
                buffer.removeSubrange(...newline)
                discardingOversizedLine = false
                continue
            }
            guard let newline = buffer.firstIndex(of: 0x0A) else {
                if buffer.count > maxLineLength {
                    buffer.removeAll(keepingCapacity: true)
                    discardingOversizedLine = true
                }
                break
            }
            guard newline - buffer.startIndex <= maxLineLength else {
                buffer.removeSubrange(...newline)
                continue
            }
            var line = Data(buffer[..<newline])
            buffer.removeSubrange(...newline)
            if line.last == 0x0D {
                line.removeLast()
            }
            if !line.isEmpty {
                lines.append(line)
            }
        }
        return lines
    }
}

public struct NDJSONEventDecoder: Sendable {
    private var lines = NDJSONLineDecoder()

    public init() {}

    public mutating func append(_ data: Data) -> [KCDIPCEvent] {
        lines.append(data).compactMap { line in
            guard let event = try? JSONDecoder.kcd.decode(KCDIPCEvent.self, from: line),
                  event.knownType != nil else {
                return nil
            }
            return event
        }
    }
}
