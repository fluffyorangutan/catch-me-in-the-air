import Foundation

/// Answer of `GET /oauth/v2/device/code`.
struct RDDeviceCode: Decodable, Sendable, Equatable {
    let deviceCode: String
    let userCode: String
    let interval: Int
    let expiresIn: Int
    let verificationUrl: String
    let directVerificationUrl: String?
}

/// Answer of `GET /oauth/v2/device/credentials` once the user has approved the code.
struct RDClientCredentials: Decodable, Sendable, Equatable {
    let clientId: String
    let clientSecret: String
}

/// Answer of `POST /oauth/v2/token`.
struct RDToken: Decodable, Sendable, Equatable {
    let accessToken: String
    let expiresIn: Int
    let tokenType: String?
    let refreshToken: String
}

/// One row of `GET /rest/1.0/downloads`.
struct RDDownload: Decodable, Sendable, Equatable, Identifiable, Hashable {
    let id: String
    let filename: String
    let mimeType: String?
    let filesize: Int64
    let link: String?
    let host: String?
    let chunks: Int?
    let download: String
    let streamable: Int?
    let generated: Date?

    static let videoExtensions: Set<String> = ["mkv", "mp4", "m4v", "mov", "ts", "m2ts", "avi", "webm"]

    /// Video by mime type (`video/...`), else by file extension.
    var isVideo: Bool {
        if let mimeType, mimeType.lowercased().hasPrefix("video/") { return true }
        let ext = (filename as NSString).pathExtension.lowercased()
        return Self.videoExtensions.contains(ext)
    }
}

/// Decodes one element and keeps nil when it does not decode, so one bad row cannot fail a list.
struct Lossy<T: Decodable>: Decodable {
    let value: T?

    init(from decoder: Decoder) throws {
        value = try? T(from: decoder)
    }
}

/// Error body of the Real-Debrid API: `{"error": "...", "error_code": 8}`.
struct RDErrorBody: Decodable, Sendable, Equatable {
    let error: String?
    let errorCode: Int?
}

/// What the app keeps in the Keychain. Never written to a file or a log.
struct RDCredentials: Codable, Sendable, Equatable {
    var clientId: String
    var clientSecret: String
    var accessToken: String
    var refreshToken: String
    var expiresAt: Date
}

enum RDError: Error, Equatable {
    case http(status: Int, code: Int?)
    case rateLimited
    case notSignedIn
    /// The refresh token was refused. The Keychain item is cleared; sign in again.
    case signedOut
    case badResponse
}

enum RDJSON {
    static func decoder() -> JSONDecoder {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        d.dateDecodingStrategy = .custom { decoder in
            let c = try decoder.singleValueContainer()
            let s = try c.decode(String.self)
            if let date = parseDate(s) { return date }
            throw DecodingError.dataCorruptedError(in: c, debugDescription: "date")
        }
        return d
    }

    /// Real-Debrid dates follow JavaScript `Date.toJSON`: `2032-06-06T04:42:42.000Z`.
    static func parseDate(_ s: String) -> Date? {
        let withFraction = ISO8601DateFormatter()
        withFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = withFraction.date(from: s) { return d }
        let plain = ISO8601DateFormatter()
        plain.formatOptions = [.withInternetDateTime]
        return plain.date(from: s)
    }
}
