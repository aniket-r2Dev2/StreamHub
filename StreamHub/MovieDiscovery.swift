import Foundation
import SwiftData

struct MovieResult: Identifiable, Equatable {
    let id: String
    let title: String
    let description: String?
    var sourceURL: URL { URL(string: "https://www.wikidata.org/wiki/\(id)")! }
}

enum MovieDiscoveryError: LocalizedError, Equatable {
    case invalidQuery, response, rateLimited, tooLarge
    case serviceBusy(retryAfter: Int)
    case apiError(String)
    var errorDescription: String? {
        switch self {
        case .invalidQuery: return "Enter a movie title between 2 and 100 characters."
        case .response: return "Wikidata could not return movie results. Please try again."
        case .rateLimited: return "Wikidata is limiting requests. Please try again later."
        case .tooLarge: return "The response exceeds the supported size."
        case .serviceBusy: return "Wikidata is temporarily busy. Please try again later."
        case .apiError(let code): return "Wikidata returned an API error (\(code)). Please try again later."
        }
    }
}

enum MovieDiscovery {
    static let maxBytes = 4 * 1024 * 1024
    static func validID(_ id: String) -> Bool {
        id.range(of: "^Q[1-9][0-9]{0,15}$", options: .regularExpression) != nil
    }
    static func cleanQuery(_ text: String) -> String? {
        let q = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (2...100).contains(q.count),
              !q.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains) else { return nil }
        return q
    }
    private static func endpoint(_ items: [URLQueryItem], background: Bool) -> URL? {
        var c = URLComponents()
        c.scheme = "https"
        c.host = "www.wikidata.org"
        c.path = "/w/api.php"
        c.queryItems = items + [URLQueryItem(name: "format", value: "json")]
        // User-initiated reads may omit maxlag; automated checks must respect it.
        if background { c.queryItems?.append(URLQueryItem(name: "maxlag", value: "5")) }
        return c.url
    }
    static func searchURL(_ query: String, background: Bool = false) -> URL? {
        guard let q = cleanQuery(query) else { return nil }
        return endpoint([.init(name: "action", value: "wbsearchentities"),
                         .init(name: "search", value: q), .init(name: "language", value: "en"),
                         .init(name: "type", value: "item"), .init(name: "limit", value: "15")], background: background)
    }
    static func entitiesURL(_ ids: [String], background: Bool = false) -> URL? {
        guard (1...15).contains(ids.count), ids.allSatisfy(validID) else { return nil }
        return endpoint([.init(name: "action", value: "wbgetentities"),
                         .init(name: "ids", value: ids.joined(separator: "|")),
                         .init(name: "props", value: "claims")], background: background)
    }

    struct Candidate: Decodable {
        let id: String
        let label: String?
        let description: String?
    }
    private struct ErrorEnvelope: Decodable {
        struct APIError: Decodable { let code: String }
        let error: APIError?
    }

    // Action API errors can arrive with HTTP 200. Do not mistake them for empty results.
    static func checkAPIError(_ data: Data, retryAfter: String? = nil) throws {
        guard let error = (try? JSONDecoder().decode(ErrorEnvelope.self, from: data))?.error else { return }
        switch error.code {
        case "maxlag", "readonly":
            // Respect the server's minimum delay. A long delay means no automatic retry.
            let seconds = retryAfter.flatMap(Int.init) ?? 5
            throw MovieDiscoveryError.serviceBusy(retryAfter: max(5, seconds))
        case "ratelimited":
            throw MovieDiscoveryError.rateLimited
        default:
            let code = error.code.range(of: "^[a-zA-Z0-9_-]{1,80}$", options: .regularExpression) != nil
                ? error.code : "unknown"
            throw MovieDiscoveryError.apiError(code)
        }
    }

    private struct SearchResponse: Decodable { let search: [Candidate] }
    private struct EntityResponse: Decodable { let entities: [String: Entity] }
    private struct Entity: Decodable { let claims: [String: [Claim]]? }
    private struct Claim: Decodable {
        let rank: String?
        let mainsnak: Snak
    }
    private struct Snak: Decodable { let datavalue: DataValue? }
    // Other claims have heterogeneous values; decode only the entity ID if present.
    private struct DataValue: Decodable {
        let entityID: String?
        private struct EntityID: Decodable { let id: String? }
        private enum CodingKeys: String, CodingKey { case value }
        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            entityID = (try? container.decode(EntityID.self, forKey: .value))?.id
        }
    }

    static func candidates(_ data: Data) throws -> [Candidate] {
        guard data.count <= maxBytes else { throw MovieDiscoveryError.tooLarge }
        try checkAPIError(data)
        let response = try JSONDecoder().decode(SearchResponse.self, from: data)
        var seen = Set<String>()
        return Array(response.search.filter {
            guard let title = $0.label else { return false }
            return validID($0.id) && !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
                title.count <= 200 && !title.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains) &&
                seen.insert($0.id).inserted
        }.prefix(15))
    }

    static func films(_ data: Data, candidates: [Candidate]) throws -> [MovieResult] {
        guard data.count <= maxBytes else { throw MovieDiscoveryError.tooLarge }
        try checkAPIError(data)
        let response = try JSONDecoder().decode(EntityResponse.self, from: data)
        return candidates.compactMap { candidate in
            guard validID(candidate.id), let title = candidate.label,
                  let claims = response.entities[candidate.id]?.claims?["P31"],
                  claims.contains(where: { $0.rank != "deprecated" && $0.mainsnak.datavalue?.entityID == "Q11424" })
            else { return nil }
            return MovieResult(id: candidate.id, title: title,
                               description: candidate.description.map { String($0.prefix(300)) })
        }
    }

    static func search(_ query: String, background: Bool = false,
                       transport: (URL) async throws -> Data = download) async throws -> [MovieResult] {
        guard let url = searchURL(query, background: background) else { throw MovieDiscoveryError.invalidQuery }
        let rows = try candidates(await transport(url))
        try Task.checkCancellation()
        guard !rows.isEmpty else { return [] }
        guard let entities = entitiesURL(rows.map(\.id), background: background) else { throw MovieDiscoveryError.response }
        return try films(await transport(entities), candidates: rows)
    }

    static func download(_ url: URL) async throws -> Data {
        let background = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.contains { $0.name == "maxlag" } == true
        return try await retryBusy(background: background, operation: { try await downloadOnce(url) },
                                   sleep: { seconds in try await Task.sleep(for: .seconds(seconds)) })
    }

    // Automated reads retain maxlag=5. At most three retries, with growing
    // delays, honoring Retry-After and a total sleep budget of 120 seconds.
    // Never retry rate limiting, unrelated errors or interactive requests.
    static func retryBusy(background: Bool, operation: () async throws -> Data,
                          sleep: (Int) async throws -> Void) async throws -> Data {
        let backoff = [10, 30, 60]
        var waited = 0
        for attempt in 0...backoff.count {
            try Task.checkCancellation()
            do { return try await operation() }
            catch MovieDiscoveryError.serviceBusy(let delay) {
                guard background, attempt < backoff.count else {
                    throw MovieDiscoveryError.serviceBusy(retryAfter: delay)
                }
                let wait = max(delay, backoff[attempt])
                guard wait <= 120 - waited else {
                    throw MovieDiscoveryError.serviceBusy(retryAfter: delay)
                }
                waited += wait
                try await sleep(wait)
            }
        }
        throw MovieDiscoveryError.response
    }

    private static func downloadOnce(_ url: URL) async throws -> Data {
        guard url.scheme == "https", url.host == "www.wikidata.org", url.path == "/w/api.php",
              url.user == nil, url.password == nil, url.port == nil else { throw MovieDiscoveryError.response }
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 15
        config.timeoutIntervalForResource = 25
        config.httpShouldSetCookies = false
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        config.urlCache = nil
        config.httpAdditionalHeaders = ["User-Agent": WatchvaneBrand.userAgent, "Accept": "application/json"]
        let session = URLSession(configuration: config, delegate: MovieNoRedirect(), delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        let (bytes, response) = try await session.bytes(from: url)
        guard let http = response as? HTTPURLResponse, http.url == url else { throw MovieDiscoveryError.response }
        if http.statusCode == 429 { throw MovieDiscoveryError.rateLimited }
        guard http.statusCode == 200 else { throw MovieDiscoveryError.response }
        guard response.expectedContentLength <= Int64(maxBytes) else { throw MovieDiscoveryError.tooLarge }
        var data = Data()
        for try await byte in bytes {
            guard data.count < maxBytes else { throw MovieDiscoveryError.tooLarge }
            data.append(byte)
        }
        try checkAPIError(data, retryAfter: http.value(forHTTPHeaderField: "Retry-After"))
        return data
    }

    @MainActor static func save(_ movie: MovieResult, in context: ModelContext) throws -> Bool {
        guard validID(movie.id) else { throw MovieDiscoveryError.response }
        let link = movie.sourceURL.absoluteString
        guard !(try context.fetch(FetchDescriptor<LibraryItem>())).contains(where: { $0.link == link }) else { return false }
        try LibraryRepository.add(title: movie.title, kind: .movie, link: link, in: context)
        return true
    }
}

private final class MovieNoRedirect: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) { completionHandler(nil) }
}
