import Foundation

struct Catalogue: Codable, Equatable {
    let schemaVersion: Int
    let revision: Int
    let platforms: [Entry]

    struct Entry: Codable, Equatable {
        let id: UUID
        let name: String
        let url: String
        let icon: String
        let regions: [String]
        let categories: [String]
        let pricing: String
        let playbackMode: String

        var platform: StreamingPlatform {
            StreamingPlatform(id: id, name: name, url: url, icon: icon)
        }
    }

    static let maximumBytes = 128 * 1024
    static let endpoint = URL(string: "https://raw.githubusercontent.com/aniket-r2Dev2/watchvane/main/StreamHub/platforms.json")!
    static let allowedCategories: Set<String> = ["Movies & TV", "Sports", "Live", "Anime", "Documentaries"]
    static let allowedPricing: Set<String> = ["free", "mixed", "subscription"]
    static let allowedPlayback: Set<String> = ["embedded", "browser"]

    enum Invalid: Error { case schema, entry, rollback, transport, size }

    static func decode(_ data: Data) throws -> Catalogue {
        guard data.count <= maximumBytes else { throw Invalid.size }
        let value = try JSONDecoder().decode(Self.self, from: data)
        guard value.schemaVersion == 1, value.revision > 0,
              (1...100).contains(value.platforms.count),
              Set(value.platforms.map(\.id)).count == value.platforms.count else { throw Invalid.schema }
        for entry in value.platforms {
            guard !entry.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  entry.name.count <= 80,
                  !entry.name.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains),
                  !entry.icon.isEmpty, entry.icon.count <= 80,
                  entry.regions.count > 0, entry.regions.count <= 250,
                  Set(entry.regions).count == entry.regions.count,
                  entry.regions.allSatisfy({ $0 == "*" || $0.range(of: "^[A-Z]{2}$", options: .regularExpression) != nil }),
                  !entry.regions.contains("*") || entry.regions.count == 1,
                  !entry.categories.isEmpty,
                  Set(entry.categories).count == entry.categories.count,
                  Set(entry.categories).isSubset(of: allowedCategories),
                  allowedPricing.contains(entry.pricing), allowedPlayback.contains(entry.playbackMode),
                  validProviderURL(entry.url) else { throw Invalid.entry }
        }
        return value
    }

    // Remote catalogue entries must use public-looking DNS hostnames, default HTTPS port,
    // no query/fragment or credentials. Repo review remains the trust boundary for new hosts.
    static func validProviderURL(_ input: String) -> Bool {
        guard let url = PlatformURL.validated(input),
              let parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let host = parts.host?.lowercased(), parts.port == nil || parts.port == 443,
              parts.query == nil, parts.fragment == nil,
              host.count <= 253,
              ![".local", ".localhost", ".internal", ".test", ".invalid", ".example", ".onion"].contains(where: { host.hasSuffix($0) }) else { return false }
        return host.range(of: "^(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\\.)+[a-z]{2,63}$", options: .regularExpression) != nil
    }

    static func accepted(_ data: Data, replacing current: Catalogue?) throws -> Catalogue {
        let next = try decode(data)
        if let current {
            guard next.revision > current.revision || next == current else { throw Invalid.rollback }
        }
        return next
    }

    static let bundled: Catalogue? = {
        guard let url = Bundle.main.url(forResource: "platforms", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? decode(data)
    }()

    // No redirects, cookies, credential storage or persistent URL cache.
    static func download() async throws -> Data {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 15
        config.timeoutIntervalForResource = 25
        config.httpShouldSetCookies = false
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        config.urlCache = nil
        let delegate = NoRedirect()
        let session = URLSession(configuration: config, delegate: delegate, delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        let (bytes, response) = try await session.bytes(from: endpoint)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200,
              http.url == endpoint, response.expectedContentLength <= Int64(maximumBytes) else { throw Invalid.transport }
        var data = Data()
        for try await byte in bytes {
            guard data.count < maximumBytes else { throw Invalid.size }
            data.append(byte)
        }
        return data
    }
}

private final class NoRedirect: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}
