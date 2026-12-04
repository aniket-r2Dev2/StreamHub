import Foundation
import Combine
import SwiftData

struct DiscoveryShow: Codable, Identifiable, Equatable {
    let id: Int
    let name: String
    let language: String?
    let genres: [String]
    let premiered: String?
    let rating: Rating?
    let network: Channel?
    let webChannel: Channel?

    struct Rating: Codable, Equatable { let average: Double? }
    struct Channel: Codable, Equatable {
        let name: String
        let country: Country?
    }
    struct Country: Codable, Equatable { let code: String }

    // Never open arbitrary URLs returned by an external metadata service.
    var sourceURL: URL { URL(string: "https://www.tvmaze.com/shows/\(id)")! }
    var channel: String { webChannel?.name ?? network?.name ?? "Not listed" }
    var channelRegion: String? { webChannel != nil ? webChannel?.country?.code : network?.country?.code }
    var isValid: Bool {
        id > 0 && !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        name.count <= 200 && !name.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains)
    }
}

struct DiscoveryResult: Identifiable, Equatable {
    let show: DiscoveryShow
    var airDate: String? = nil
    var id: Int { show.id }
}

enum DiscoveryRequest: Hashable {
    case search(String)
    case schedule(country: String, date: String)
    case globalWeb(date: String)

    var url: URL? {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "api.tvmaze.com"
        switch self {
        case .search(let query):
            let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
            guard (2...100).contains(text.count) else { return nil }
            components.path = "/search/shows"
            components.queryItems = [URLQueryItem(name: "q", value: text)]
        case .schedule(let country, let date):
            guard country.range(of: "^[A-Z]{2}$", options: .regularExpression) != nil,
                  Self.validDate(date) else { return nil }
            components.path = "/schedule"
            components.queryItems = [URLQueryItem(name: "country", value: country), URLQueryItem(name: "date", value: date)]
        case .globalWeb(let date):
            guard Self.validDate(date) else { return nil }
            components.path = "/schedule/web"
            components.queryItems = [URLQueryItem(name: "country", value: ""), URLQueryItem(name: "date", value: date)]
        }
        return components.url
    }

    static func dateString(_ date: Date, timeZone: TimeZone = .current) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = timeZone
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    private static func validDate(_ date: String) -> Bool {
        guard date.range(of: "^[0-9]{4}-[0-9]{2}-[0-9]{2}$", options: .regularExpression) != nil else { return false }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.isLenient = false
        guard let parsed = formatter.date(from: date) else { return false }
        return formatter.string(from: parsed) == date
    }
}

enum DiscoveryError: LocalizedError {
    case invalidRequest, rateLimited, response, tooLarge
    var errorDescription: String? {
        switch self {
        case .invalidRequest: return "Enter a search between 2 and 100 characters."
        case .rateLimited: return "TVmaze is limiting requests. Try again shortly."
        case .response: return "TVmaze could not be reached. Try again later."
        case .tooLarge: return "The response exceeded the supported size."
        }
    }
}

enum DiscoveryClient {
    static let maximumBytes = 4 * 1024 * 1024
    private struct SearchRow: Decodable { let show: DiscoveryShow }
    private struct ScheduleRow: Decodable {
        let airdate: String?
        let show: DiscoveryShow?
        let _embedded: Embedded?
        struct Embedded: Decodable { let show: DiscoveryShow? }
    }

    static func decode(_ data: Data, request: DiscoveryRequest) throws -> [DiscoveryResult] {
        guard data.count <= maximumBytes else { throw DiscoveryError.tooLarge }
        let decoder = JSONDecoder()
        let rows: [DiscoveryResult]
        switch request {
        case .search:
            rows = try decoder.decode([SearchRow].self, from: data).map { DiscoveryResult(show: $0.show) }
        case .schedule, .globalWeb:
            rows = try decoder.decode([ScheduleRow].self, from: data).compactMap {
                guard let show = $0.show ?? $0._embedded?.show else { return nil }
                return DiscoveryResult(show: show, airDate: $0.airdate)
            }
        }
        var seen = Set<Int>()
        return Array(rows.filter { $0.show.isValid && seen.insert($0.id).inserted }.prefix(100))
    }

    static func fetch(_ request: DiscoveryRequest) async throws -> [DiscoveryResult] {
        guard let url = request.url else { throw DiscoveryError.invalidRequest }
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 15
        config.timeoutIntervalForResource = 25
        config.httpShouldSetCookies = false
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        config.urlCache = nil
        config.httpAdditionalHeaders = ["User-Agent": "StreamHub (https://github.com/aniket-r2Dev2/StreamHub)", "Accept": "application/json"]
        let session = URLSession(configuration: config, delegate: DiscoveryNoRedirect(), delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        let (bytes, response) = try await session.bytes(from: url)
        guard let http = response as? HTTPURLResponse, http.url == url else { throw DiscoveryError.response }
        if http.statusCode == 429 { throw DiscoveryError.rateLimited }
        guard http.statusCode == 200 else { throw DiscoveryError.response }
        guard response.expectedContentLength <= Int64(maximumBytes) else { throw DiscoveryError.tooLarge }
        var data = Data()
        for try await byte in bytes {
            guard data.count < maximumBytes else { throw DiscoveryError.tooLarge }
            data.append(byte)
        }
        return try decode(data, request: request)
    }
}

private final class DiscoveryNoRedirect: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

@MainActor final class DiscoveryStore: ObservableObject {
    @Published private(set) var results: [DiscoveryResult] = []
    @Published private(set) var fetchedAt: Date?
    @Published private(set) var isLoading = false
    @Published private(set) var error: String?
    @Published private(set) var activeRequest: DiscoveryRequest?
    private var cache: [DiscoveryRequest: Snapshot] = [:]
    private var generation = UUID()
    private struct Snapshot { let results: [DiscoveryResult]; let date: Date }

    // Search is explicitly submitted, not sent on every keystroke.
    // Memory-only cache; never send personal-library data to TVmaze.
    func load(_ request: DiscoveryRequest, force: Bool = false, now: Date = Date(),
              fetch: (DiscoveryRequest) async throws -> [DiscoveryResult] = DiscoveryClient.fetch) async {
        guard request.url != nil else { error = DiscoveryError.invalidRequest.localizedDescription; return }
        let token = UUID()
        generation = token
        activeRequest = request
        error = nil
        if let cached = cache[request] {
            results = cached.results
            fetchedAt = cached.date
            if !force && now.timeIntervalSince(cached.date) >= 0 && now.timeIntervalSince(cached.date) < 900 {
                isLoading = false
                return
            }
        } else {
            results = []
            fetchedAt = nil
        }
        isLoading = true
        defer { if generation == token { isLoading = false } }
        do {
            let loaded = try await fetch(request)
            try Task.checkCancellation()
            guard generation == token else { return }
            if cache.count >= 20 && cache[request] == nil,
               let oldest = cache.min(by: { $0.value.date < $1.value.date })?.key { cache.removeValue(forKey: oldest) }
            cache[request] = Snapshot(results: loaded, date: now)
            results = loaded
            fetchedAt = now
        } catch is CancellationError {
            return
        } catch {
            guard generation == token else { return }
            self.error = error.localizedDescription
        }
    }

    func cancel() {
        generation = UUID()
        isLoading = false
    }

    static func filtered(_ results: [DiscoveryResult], genre: String, language: String) -> [DiscoveryResult] {
        results.filter {
            (genre == "All" || $0.show.genres.contains(genre)) &&
            (language == "All" || $0.show.language == language)
        }
    }
}

@MainActor enum DiscoveryLibrary {
    static func save(_ show: DiscoveryShow, in context: ModelContext) throws -> Bool {
        let link = show.sourceURL.absoluteString
        let items = try context.fetch(FetchDescriptor<LibraryItem>())
        guard !items.contains(where: { $0.link == link }) else { return false }
        try LibraryRepository.add(title: show.name, kind: .show, link: link, in: context)
        return true
    }
}
