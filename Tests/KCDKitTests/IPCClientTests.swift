import Foundation
import Testing
@testable import KCDKit

struct IPCClientTests {
    @Test func helloFailsPromptlyWhenSocketDoesNotExist() async throws {
        let path = "/tmp/kcdbar-missing-\(UUID().uuidString).sock"
        let client = IPCClient(socketPath: path)
        try await withThrowingTaskGroup(of: Bool.self) { group in
            group.addTask {
                do {
                    _ = try await client.hello()
                    return false
                } catch {
                    return true
                }
            }
            group.addTask {
                try await Task.sleep(for: .seconds(3))
                throw TimeoutError()
            }
            let first = try await group.next()!
            group.cancelAll()
            #expect(first)
        }
    }
}

private struct TimeoutError: Error {}

struct ClipboardPushResultTests {
    private func decode(_ json: String) throws -> KCDClipboardPushResult {
        try JSONDecoder.kcd.decode(KCDClipboardPushResult.self, from: Data(json.utf8))
    }

    @Test func decodesTextResultWithDevice() throws {
        let result = try decode(#"{"kind":"text","deviceId":"p2","deviceName":"itel RS4"}"#)
        #expect(result == KCDClipboardPushResult(kind: .text, file: nil, deviceID: "p2", deviceName: "itel RS4"))
    }

    @Test func decodesImageResultWithFile() throws {
        let result = try decode(#"{"kind":"image","file":"shot.png","deviceId":"p2","deviceName":"itel RS4"}"#)
        #expect(result.kind == .image)
        #expect(result.file == "shot.png")
        #expect(result.deviceID == "p2")
        #expect(result.deviceName == "itel RS4")
    }

    @Test func decodesNoneResult() throws {
        let result = try decode(#"{"kind":"none","deviceId":"p2","deviceName":"itel RS4"}"#)
        #expect(result.kind == .none)
        #expect(result.file == nil)
    }

    @Test func absentDataDecodesAsText() {
        // Older daemon: no `data` at all in the clipboard_push response.
        #expect(KCDClipboardPushResult(data: nil) == KCDClipboardPushResult(kind: .text))
        #expect(KCDClipboardPushResult(data: .object([:])) == KCDClipboardPushResult(kind: .text))
    }

    @Test func unknownKindDecodesAsText() throws {
        #expect(try decode(#"{"kind":"hologram"}"#).kind == .text)
    }

    @Test func deviceDataValueDecodesThroughJSONValue() throws {
        let value = try JSONDecoder.kcd.decode(JSONValue.self, from: Data(#"{"kind":"image","file":"a.png","deviceId":"p1","deviceName":"Pixel"}"#.utf8))
        let result = KCDClipboardPushResult(data: value)
        #expect(result == KCDClipboardPushResult(kind: .image, file: "a.png", deviceID: "p1", deviceName: "Pixel"))
    }
}
