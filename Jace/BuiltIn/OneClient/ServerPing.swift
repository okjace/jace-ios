import Foundation
import Network
import UIKit

/// Asks a Minecraft Java server for its status, the way the game's server list does
/// (the "Server List Ping"): straight from this iPhone, nothing goes through a third party.
enum ServerPing {
    struct Status {
        var motd: String
        var version: String
        var online: Int
        var max: Int
        var sample: [String]
        var latency: Int
        var icon: UIImage?
    }

    enum Failure: LocalizedError {
        case badAddress, timedOut, closed, unreadable, unreachable(String)

        var errorDescription: String? {
            switch self {
            case .badAddress: return "That isn't a server address."
            case .timedOut: return "The server didn't answer."
            case .closed, .unreadable: return "The server sent something unexpected."
            case .unreachable(let why): return "Couldn't reach the server. \(why)"
            }
        }
    }

    /// "play.example.com", "play.example.com:25566" or "1.2.3.4"
    static func split(_ address: String) -> (host: String, port: UInt16)? {
        let trimmed = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.contains(" ") else { return nil }
        if let colon = trimmed.lastIndex(of: ":"), !trimmed.hasPrefix("[") {
            let host = String(trimmed[..<colon])
            guard !host.isEmpty, let port = UInt16(trimmed[trimmed.index(after: colon)...]) else { return nil }
            return (host, port)
        }
        return (trimmed, 25565)
    }

    static func fetch(_ address: String) async throws -> Status {
        guard let parts = split(address), let nwPort = NWEndpoint.Port(rawValue: parts.port) else {
            throw Failure.badAddress
        }
        let host = parts.host
        let port = parts.port
        let connection = NWConnection(host: NWEndpoint.Host(host), port: nwPort, using: .tcp)
        defer { connection.cancel() }

        return try await withThrowingTaskGroup(of: Status.self) { group in
            group.addTask { try await talk(connection, host: host, port: port) }
            group.addTask {
                try await Task.sleep(nanoseconds: 7_000_000_000)
                connection.cancel()
                throw Failure.timedOut
            }
            defer { group.cancelAll() }
            guard let first = try await group.next() else { throw Failure.timedOut }
            return first
        }
    }

    private static func talk(_ connection: NWConnection, host: String, port: UInt16) async throws -> Status {
        try await open(connection)

        var handshake = Data()
        handshake.appendVarInt(0x00)
        handshake.appendVarInt(-1) // any protocol version
        handshake.appendString(host)
        handshake.append(UInt8(port >> 8))
        handshake.append(UInt8(port & 0xff))
        handshake.appendVarInt(1) // next: status

        var request = Data()
        request.appendPacket(handshake)
        request.appendPacket(Data([0x00])) // status request

        let started = Date()
        try await send(connection, request)

        var buffer = Data()
        var latency: Int?
        while true {
            let chunk = try await receive(connection)
            if latency == nil { latency = Int(Date().timeIntervalSince(started) * 1000) }
            buffer.append(chunk)
            guard buffer.count < 2_000_000 else { throw Failure.unreadable }

            var reader = PacketReader(data: buffer)
            guard let length = reader.varInt() else { continue }
            guard length > 0 else { throw Failure.unreadable }
            guard reader.remaining >= length else { continue }
            guard reader.varInt() == 0x00, let json = reader.string(),
                  let object = try? JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any]
            else { throw Failure.unreadable }
            return status(from: object, latency: latency ?? 0)
        }
    }

    private static func status(from object: [String: Any], latency: Int) -> Status {
        let players = object["players"] as? [String: Any]
        let sample = (players?["sample"] as? [[String: Any]] ?? [])
            .compactMap { $0["name"] as? String }
            .map(stripFormatting)
            .filter { !$0.isEmpty }
        let version = (object["version"] as? [String: Any])?["name"] as? String ?? ""

        var icon: UIImage?
        if let favicon = object["favicon"] as? String, let comma = favicon.firstIndex(of: ",") {
            let base64 = String(favicon[favicon.index(after: comma)...]).replacingOccurrences(of: "\n", with: "")
            if let data = Data(base64Encoded: base64) { icon = UIImage(data: data) }
        }

        return Status(
            motd: stripFormatting(flatten(object["description"] ?? "")),
            version: stripFormatting(version),
            online: players?["online"] as? Int ?? 0,
            max: players?["max"] as? Int ?? 0,
            sample: sample,
            latency: latency,
            icon: icon
        )
    }

    /// The message of the day is plain text or chat components ({"text", "extra": [...]}).
    private static func flatten(_ value: Any) -> String {
        if let text = value as? String { return text }
        if let parts = value as? [Any] { return parts.map(flatten).joined() }
        if let component = value as? [String: Any] {
            var text = component["text"] as? String ?? ""
            if let extra = component["extra"] { text += flatten(extra) }
            return text
        }
        return ""
    }

    /// Drops the old "§a" colour codes.
    private static func stripFormatting(_ text: String) -> String {
        var out = ""
        var skip = false
        for character in text {
            if skip { skip = false; continue }
            if character == "§" { skip = true; continue }
            out.append(character)
        }
        return out.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Network.framework, async

    private final class Once: @unchecked Sendable {
        private let lock = NSLock()
        private var done = false
        func claim() -> Bool {
            lock.lock(); defer { lock.unlock() }
            if done { return false }
            done = true
            return true
        }
    }

    private static func open(_ connection: NWConnection) async throws {
        let once = Once()
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            connection.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    if once.claim() { continuation.resume() }
                case .waiting(let error), .failed(let error):
                    if once.claim() { continuation.resume(throwing: Failure.unreachable(reason(error))) }
                case .cancelled:
                    if once.claim() { continuation.resume(throwing: Failure.timedOut) }
                default:
                    break
                }
            }
            connection.start(queue: .global(qos: .userInitiated))
        }
    }

    private static func reason(_ error: NWError) -> String {
        switch error {
        case .dns: return "The address wasn't found."
        case .posix(let code) where code == .ECONNREFUSED: return "It refused the connection."
        default: return "Check the address and your connection."
        }
    }

    private static func send(_ connection: NWConnection, _ data: Data) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            connection.send(content: data, completion: .contentProcessed { error in
                if let error { continuation.resume(throwing: Failure.unreachable(reason(error))) } else { continuation.resume() }
            })
        }
    }

    private static func receive(_ connection: NWConnection) async throws -> Data {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Data, Error>) in
            connection.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { data, _, isComplete, error in
                if let error {
                    continuation.resume(throwing: Failure.unreachable(reason(error)))
                } else if let data, !data.isEmpty {
                    continuation.resume(returning: data)
                } else if isComplete {
                    continuation.resume(throwing: Failure.closed)
                } else {
                    continuation.resume(returning: Data())
                }
            }
        }
    }
}

// MARK: - The game's packet format

private extension Data {
    mutating func appendVarInt(_ value: Int32) {
        var bits = UInt32(bitPattern: value)
        repeat {
            var byte = UInt8(bits & 0x7f)
            bits >>= 7
            if bits != 0 { byte |= 0x80 }
            append(byte)
        } while bits != 0
    }

    mutating func appendString(_ text: String) {
        let bytes = Data(text.utf8)
        appendVarInt(Int32(bytes.count))
        append(bytes)
    }

    mutating func appendPacket(_ body: Data) {
        appendVarInt(Int32(body.count))
        append(body)
    }
}

private struct PacketReader {
    let bytes: [UInt8]
    var position = 0

    init(data: Data) { bytes = [UInt8](data) }

    var remaining: Int { bytes.count - position }

    mutating func varInt() -> Int? {
        var value: UInt32 = 0
        var shift: UInt32 = 0
        while position < bytes.count {
            let byte = bytes[position]
            position += 1
            value |= UInt32(byte & 0x7f) << shift
            if byte & 0x80 == 0 { return Int(Int32(bitPattern: value)) }
            shift += 7
            if shift >= 35 { return nil }
        }
        return nil
    }

    mutating func string() -> String? {
        guard let length = varInt(), length >= 0, remaining >= length else { return nil }
        let text = String(decoding: bytes[position..<position + length], as: UTF8.self)
        position += length
        return text
    }
}
