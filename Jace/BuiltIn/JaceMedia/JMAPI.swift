import Foundation

/// What Jace Media's app API (/api/app/…) sends back. Fields the app doesn't
/// need are left out; anything missing decodes as nil.

@available(iOS 17.0, *)
struct JMVideo: Decodable, Identifiable, Hashable {
    let source: String
    let id: String
    let title: String
    let thumbnail: String?
    let channelId: String
    let channelName: String
    let channelPicture: String?
    let publishedAt: String?
    let views: Double?
    let short: Bool?
    let src: String?

    var isShort: Bool { short ?? false }
    var thumbURL: URL? { thumbnail.flatMap(URL.init(string:)) }
}

@available(iOS 17.0, *)
struct JMAuthor: Decodable, Hashable {
    let name: String
    let handle: String
    let picture: String?
}

@available(iOS 17.0, *)
struct JMMedia: Decodable, Hashable {
    let kind: String
    let url: String?
    let thumb: String?
    let src: String?
}

@available(iOS 17.0, *)
struct JMPostStats: Decodable, Hashable {
    let likes: Double?
    let replies: Double?
    let reposts: Double?
}

@available(iOS 17.0, *)
struct JMPostVideo: Decodable, Hashable {
    let source: String
    let id: String
    let title: String?
    let thumbnail: String?
    let src: String?
}

@available(iOS 17.0, *)
struct JMPost: Decodable, Identifiable, Hashable {
    let network: String
    let id: String
    let text: String
    let title: String?
    let createdAt: String?
    let author: JMAuthor
    let media: [JMMedia]?
    let url: String?
    let stats: JMPostStats?
    let likedByMe: Bool?
    let canDelete: Bool?
    let video: JMPostVideo?
    let authorSub: String?

    /// Who to follow from this post (like the website's followTarget).
    var followKind: String { network }
    var followRef: String {
        switch network {
        case "jace": return authorSub ?? ""
        case "bluesky", "mastodon": return author.handle.hasPrefix("@") ? String(author.handle.dropFirst()) : author.handle
        default: return ""
        }
    }

    /// Where its page is on the site.
    var path: String { network == "jace" ? "/post/\(id)" : "/p/\(network)/\(id.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? id)" }
}

@available(iOS 17.0, *)
struct JMAccount: Decodable, Hashable, Identifiable {
    let sub: String
    let handle: String
    let name: String
    let picture: String?
    var id: String { sub }
}

@available(iOS 17.0, *)
struct JMMe: Decodable {
    let account: JMAccount?
    let others: [JMAccount]
    let services: [String]?
}

@available(iOS 17.0, *)
struct JMHome: Decodable {
    let videos: [JMVideo]
    let shorts: [JMVideo]
    let posts: [JMPost]
}

@available(iOS 17.0, *)
struct JMVideoList: Decodable {
    let videos: [JMVideo]
}

@available(iOS 17.0, *)
struct JMChannel: Decodable, Hashable {
    let kind: String
    let ref: String
    let name: String
    let picture: String?
}

@available(iOS 17.0, *)
struct JMSubscriptions: Decodable {
    let channels: [JMChannel]
    let videos: [JMVideo]
    let posts: [JMPost]
}

@available(iOS 17.0, *)
struct JMFoundChannel: Decodable, Hashable {
    let id: String
    let name: String
    let picture: String?
}

@available(iOS 17.0, *)
struct JMSearchResults: Decodable {
    let videos: [JMVideo]
    let shorts: [JMVideo]
    let channels: [JMFoundChannel]
    let posts: [JMPost]
    let people: [FoundPerson]?
}

@available(iOS 17.0, *)
struct JMVideoStream: Decodable {
    let type: String
    let url: String?
    let id: String?
}

@available(iOS 17.0, *)
struct JMWatchVideo: Decodable {
    let source: String
    let id: String
    let title: String
    let description: String
    let channelId: String?
    let channelName: String
    let channelPicture: String?
    let views: Double?
    let likes: Double?
    let dislikes: Double?
    let myVote: Int?
    let live: Bool?
    let thumbnail: String?
    let stream: JMVideoStream
    let subscribed: Bool?
}

@available(iOS 17.0, *)
struct JMWatch: Decodable {
    let video: JMWatchVideo
    let upNext: [JMVideo]
}

@available(iOS 17.0, *)
struct JMChannelPage: Decodable {
    struct Info: Decodable {
        let name: String
        let picture: String?
        let banner: String?
        let subscribers: Double?
        let sub: String?
        let handle: String?
        let bio: String?
    }
    let channel: Info
    let videos: [JMVideo]
    let shorts: [JMVideo]
    let posts: [JMPost]?
}

/// A Jace Media channel (a person on Jace Media) found by search.
@available(iOS 17.0, *)
struct FoundPerson: Decodable, Hashable, Identifiable {
    let sub: String
    let handle: String
    let name: String
    let picture: String?
    var id: String { sub }
}

@available(iOS 17.0, *)
struct JMHistoryItem: Decodable, Identifiable, Hashable {
    let source: String
    let id: String
    let title: String
    let channelId: String?
    let channelName: String?
}

@available(iOS 17.0, *)
struct JMHistoryList: Decodable {
    let items: [JMHistoryItem]
}

@available(iOS 17.0, *)
struct JMAPIError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

/// Talks to Jace Media. Signed-in requests carry the (encrypted) session in a header.
@available(iOS 17.0, *)
enum JMAPI {
    static var session: String?

    static func url(_ path: String) -> URL {
        URL(string: jmSite.absoluteString + path)!
    }

    static func get<T: Decodable>(_ path: String, as type: T.Type = T.self) async throws -> T {
        var req = URLRequest(url: url(path))
        if let session { req.setValue(session, forHTTPHeaderField: "x-jace-media-session") }
        req.setValue("JaceMediaApp/\(jmAppVersion) (iOS)", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: req)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            let message = (try? JSONDecoder().decode([String: String].self, from: data))?["error"] ?? "Something went wrong (\(status))."
            throw JMAPIError(message: message)
        }
        return try JSONDecoder().decode(T.self, from: data)
    }

    /// POST / PUT / DELETE with a JSON body. True when it worked.
    @discardableResult
    static func send(_ path: String, method: String = "POST", body: [String: Any?] = [:]) async -> Bool {
        var req = URLRequest(url: url(path))
        req.httpMethod = method
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let session { req.setValue(session, forHTTPHeaderField: "x-jace-media-session") }
        let object = body.compactMapValues { $0 }
        // Never hand JSONSerialization something it can't encode (it would crash the app).
        guard JSONSerialization.isValidJSONObject(object) else { return false }
        req.httpBody = try? JSONSerialization.data(withJSONObject: object)
        guard let (_, response) = try? await URLSession.shared.data(for: req) else { return false }
        return (200..<300).contains((response as? HTTPURLResponse)?.statusCode ?? 0)
    }
}

@available(iOS 17.0, *)
func jmCompactNumber(_ n: Double?) -> String? {
    guard let n else { return nil }
    let f = NumberFormatter()
    f.maximumFractionDigits = 1
    switch n {
    case 1_000_000_000...: return (f.string(from: NSNumber(value: n / 1_000_000_000)) ?? "") + "B"
    case 1_000_000...: return (f.string(from: NSNumber(value: n / 1_000_000)) ?? "") + "M"
    case 1_000...: return (f.string(from: NSNumber(value: n / 1_000)) ?? "") + "K"
    default: return String(Int(n))
    }
}

@available(iOS 17.0, *)
func jmTimeAgo(_ iso: String?) -> String? {
    guard let iso else { return nil }
    let parser = ISO8601DateFormatter()
    parser.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    let date = parser.date(from: iso) ?? ISO8601DateFormatter().date(from: iso)
    guard let date else { return nil }
    let f = RelativeDateTimeFormatter()
    f.unitsStyle = .full
    return f.localizedString(for: date, relativeTo: Date())
}

// MARK: - More screens (comments, posts, library, live, feeds, settings, upload)

/// A comment from YouTube or Jace (or a reply). `key` likes it and replies to it.
@available(iOS 17.0, *)
struct JMOtherComment: Decodable, Identifiable, Hashable {
    let id: String
    let key: String
    let name: String
    let picture: String?
    let text: String
    let when: String?
    let likes: Double?
    let liked: Bool?
    let pinned: Bool?
    let replies: Int?
}

/// A comment someone wrote on Jace Media.
@available(iOS 17.0, *)
struct JMMineComment: Decodable, Identifiable, Hashable {
    let id: String
    let key: String
    let text: String
    let createdAt: String?
    let author: JMAuthor
    let likes: Double?
    let liked: Bool?
    let replies: Int?
    let canDelete: Bool?
    let canEdit: Bool?
}

@available(iOS 17.0, *)
struct JMCommentsResponse: Decodable {
    let mine: [JMMineComment]
    let others: [JMOtherComment]
}

@available(iOS 17.0, *)
struct JMRepliesResponse: Decodable {
    let replies: [JMOtherComment]
    let mine: [JMMineComment]
}

@available(iOS 17.0, *)
struct JMLikeResult: Decodable {
    let count: Int
    let mine: Bool
}

@available(iOS 17.0, *)
struct JMNotificationItem: Decodable, Identifiable, Hashable {
    let id: String
    let kind: String
    let actor: JMAuthor
    let postId: String?
    let postText: String?
    let read: Bool?
    let createdAt: String?

    var text: String {
        switch kind {
        case "reply": return "replied to your post"
        case "like": return "liked your post"
        case "repost": return "reposted your post"
        case "quote": return "quoted your post"
        case "follow": return "followed you"
        case "mention": return "mentioned you"
        case "live": return "is live now"
        default: return kind
        }
    }
}

@available(iOS 17.0, *)
struct JMNotificationsResponse: Decodable {
    let items: [JMNotificationItem]
}

@available(iOS 17.0, *)
struct JMPlaylistInfo: Decodable, Identifiable, Hashable {
    let id: String
    let name: String
    let count: Int?
    let thumbnail: String?
}

@available(iOS 17.0, *)
struct JMLibraryResponse: Decodable {
    let continueWatching: [JMVideo]
    let watchLater: [JMVideo]
    let playlists: [JMPlaylistInfo]
}

@available(iOS 17.0, *)
struct JMPlaylistResponse: Decodable {
    let name: String
    let videos: [JMVideo]
}

@available(iOS 17.0, *)
struct JMLiveHost: Decodable, Hashable {
    let name: String
    let picture: String?
}

@available(iOS 17.0, *)
struct JMLiveStream: Decodable, Identifiable, Hashable {
    let id: String
    let title: String
    let thumbnail: String?
    let viewers: Int?
    let host: JMLiveHost
}

@available(iOS 17.0, *)
struct JMLiveResponse: Decodable {
    let jace: [JMLiveStream]
    let youtube: [JMVideo]
}

@available(iOS 17.0, *)
struct JMPostsResponse: Decodable {
    let posts: [JMPost]
}

@available(iOS 17.0, *)
struct JMFeedInfo: Decodable, Identifiable, Hashable {
    let id: String
    let name: String
    let home: Bool?
}

@available(iOS 17.0, *)
struct JMFeedsResponse: Decodable {
    let feeds: [JMFeedInfo]
}

@available(iOS 17.0, *)
struct JMFeedResponse: Decodable {
    struct Info: Decodable { let id: String; let name: String }
    let feed: Info
    let videos: [JMVideo]
    let shorts: [JMVideo]
    let posts: [JMPost]
}

@available(iOS 17.0, *)
struct JMFollowingResponse: Decodable {
    let following: [String]
}

@available(iOS 17.0, *)
struct JMMyVideo: Decodable, Identifiable, Hashable {
    let id: String
    let title: String
    let thumbnail: String?
    let publishedAt: String?
    let src: String?
    let visibility: String?
}

@available(iOS 17.0, *)
struct JMMyVideosResponse: Decodable {
    let videos: [JMMyVideo]
}

@available(iOS 17.0, *)
struct JMMeSettings: Decodable {
    struct Ext: Decodable { let rating: String? }
    let services: [String]?
    let extensions: Ext?
}

@available(iOS 17.0, *)
struct JMUploadTicket: Decodable {
    let path: String
    let upload_url: String
    let method: String
    let headers: [String: String]?
    let public_url: String?
}

@available(iOS 17.0, *)
struct JMSessionAnswer: Decodable {
    let session: String?
    let reauth: Bool?
    let banned: Bool?
}

@available(iOS 17.0, *)
struct JMCreated: Decodable {
    let id: String?
}

@available(iOS 17.0, *)
extension JMAPI {
    /// POST (or PUT / DELETE) JSON and read the answer.
    static func post<T: Decodable>(_ path: String, body: [String: Any?], as type: T.Type = T.self, method: String = "POST") async throws -> T {
        var req = URLRequest(url: url(path))
        req.httpMethod = method
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("JaceMediaApp/\(jmAppVersion) (iOS)", forHTTPHeaderField: "User-Agent")
        if let session { req.setValue(session, forHTTPHeaderField: "x-jace-media-session") }
        let object = body.compactMapValues { $0 }
        guard JSONSerialization.isValidJSONObject(object) else { throw JMAPIError(message: "Couldn't send that.") }
        req.httpBody = try JSONSerialization.data(withJSONObject: object)
        let (data, response) = try await URLSession.shared.data(for: req)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            let message = (try? JSONDecoder().decode([String: String].self, from: data))?["error"] ?? "Something went wrong (\(status))."
            throw JMAPIError(message: message)
        }
        return try JSONDecoder().decode(T.self, from: data)
    }

    /// Sends a file straight to Jace's storage and returns its path (and public address).
    /// `progress` gets 0…1 as it goes.
    static func upload(file: URL, kind: String, contentType: String, progress: @escaping (Double) -> Void = { _ in }) async throws -> JMUploadTicket {
        let size = (try? FileManager.default.attributesOfItem(atPath: file.path)[.size] as? Int) ?? 0
        let ticket = try await post("/api/uploads", body: ["kind": kind, "filename": file.lastPathComponent, "content_type": contentType, "size": size], as: JMUploadTicket.self)
        guard let target = URL(string: ticket.upload_url) else { throw JMAPIError(message: "Upload failed.") }

        // Jace's storage takes the file as a form, like the website sends it.
        let boundary = "JaceMedia-\(UUID().uuidString)"
        let body = FileManager.default.temporaryDirectory.appendingPathComponent("upload-\(UUID().uuidString)")
        FileManager.default.createFile(atPath: body.path, contents: nil)
        let out = try FileHandle(forWritingTo: body)
        func write(_ s: String) { out.write(s.data(using: .utf8)!) }
        write("--\(boundary)\r\nContent-Disposition: form-data; name=\"cacheControl\"\r\n\r\n3600\r\n")
        write("--\(boundary)\r\nContent-Disposition: form-data; name=\"\"; filename=\"\(file.lastPathComponent)\"\r\nContent-Type: \(contentType)\r\n\r\n")
        let input = try FileHandle(forReadingFrom: file)
        while let chunk = try input.read(upToCount: 4 << 20), !chunk.isEmpty { out.write(chunk) }
        try input.close()
        write("\r\n--\(boundary)--\r\n")
        try out.close()
        defer { try? FileManager.default.removeItem(at: body) }

        var req = URLRequest(url: target)
        req.httpMethod = ticket.method
        for (k, v) in ticket.headers ?? [:] where !v.isEmpty && k.lowercased() != "content-type" { req.setValue(v, forHTTPHeaderField: k) }
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        let watcher = JMUploadProgress(progress)
        let session = URLSession(configuration: .default, delegate: watcher, delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }
        let (data, response) = try await session.upload(for: req, fromFile: body)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            let msg = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["message"] as? String
            throw JMAPIError(message: status == 413 ? "That file is bigger than Jace allows." : "Upload failed\(msg.map { ": \($0)" } ?? " (\(status))").")
        }
        progress(1)
        return ticket
    }
}

@available(iOS 17.0, *)
final class JMUploadProgress: NSObject, URLSessionTaskDelegate {
    let report: (Double) -> Void
    init(_ report: @escaping (Double) -> Void) { self.report = report }
    func urlSession(_ session: URLSession, task: URLSessionTask, didSendBodyData bytesSent: Int64, totalBytesSent: Int64, totalBytesExpectedToSend: Int64) {
        guard totalBytesExpectedToSend > 0 else { return }
        let f = Double(totalBytesSent) / Double(totalBytesExpectedToSend)
        DispatchQueue.main.async { self.report(f) }
    }
}
