import Foundation
import SwiftData
import Testing
@testable import StreamHub

struct MovieDiscoveryTests {
    static let search = Data("""
    {"search":[{"id":"Q123","label":"Example film","description":"2020 film"},{"id":"Q456","label":"Example book"},{"id":"Q123","label":"Duplicate"},{"id":"bad","label":"Bad"}]}
    """.utf8)
    static let entities = Data("""
    {"entities":{"Q123":{"claims":{"P31":[{"rank":"normal","mainsnak":{"datavalue":{"value":{"id":"Q11424"}}}}],"P1476":[{"mainsnak":{"datavalue":{"value":{"text":"Title","language":"en"}}}}]}},"Q456":{"claims":{"P31":[{"rank":"normal","mainsnak":{"datavalue":{"value":{"id":"Q571"}}}}]}}}}
    """.utf8)

    @Test func validatesURLAndInput() throws {
        let url = try #require(MovieDiscovery.searchURL("A & B?"))
        let parts = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false))
        #expect(parts.host == "www.wikidata.org")
        #expect(parts.queryItems?.first(where: { $0.name == "search" })?.value == "A & B?")
        #expect(parts.queryItems?.contains { $0.name == "maxlag" } == false)
        let background = try #require(MovieDiscovery.searchURL("Example", background: true))
        #expect(URLComponents(url: background, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "maxlag" })?.value == "5")
        let backgroundEntities = try #require(MovieDiscovery.entitiesURL(["Q123"], background: true))
        #expect(URLComponents(url: backgroundEntities, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "maxlag" })?.value == "5")
        #expect(MovieDiscovery.searchURL(" ") == nil)
        #expect(MovieDiscovery.searchURL("Bad\nQuery") == nil)
        #expect(MovieDiscovery.entitiesURL(["Q123|Q456"]) == nil)
        #expect(MovieDiscovery.entitiesURL([]) == nil)
    }

    @Test func filtersEntitiesAndPreservesSourceOrder() async throws {
        var requests = [URL]()
        let movies = try await MovieDiscovery.search("Example") { url in
            requests.append(url)
            return requests.count == 1 ? Self.search : Self.entities
        }
        #expect(requests.count == 2)
        #expect(movies.map(\.id) == ["Q123"])
        #expect(movies.first?.sourceURL.absoluteString == "https://www.wikidata.org/wiki/Q123")
        let query = try #require(URLComponents(url: requests[1], resolvingAgainstBaseURL: false))
        #expect(query.queryItems?.first(where: { $0.name == "ids" })?.value == "Q123|Q456")
    }

    @Test func emptySearchDoesNotFetchEntities() async throws {
        var count = 0
        let movies = try await MovieDiscovery.search("Missing") { _ in
            count += 1
            return Data(#"{"search":[]}"#.utf8)
        }
        #expect(count == 1)
        #expect(movies.isEmpty)
    }

    @Test func rejectsOversizedAndMalformedResponses() throws {
        #expect(throws: MovieDiscoveryError.self) {
            try MovieDiscovery.candidates(Data(repeating: 0, count: MovieDiscovery.maxBytes + 1))
        }
        #expect(throws: (any Error).self) {
            try MovieDiscovery.candidates(Data("invalid".utf8))
        }
    }

    @Test func recognizesAPIErrorEnvelopes() throws {
        let lag = Data(#"{"error":{"code":"maxlag","info":"Busy"},"servedby":"host"}"#.utf8)
        #expect(throws: MovieDiscoveryError.serviceBusy(retryAfter: 5)) {
            try MovieDiscovery.candidates(lag)
        }
        #expect(throws: MovieDiscoveryError.serviceBusy(retryAfter: 12)) {
            try MovieDiscovery.checkAPIError(lag, retryAfter: "12")
        }
        #expect(throws: MovieDiscoveryError.serviceBusy(retryAfter: 5)) {
            try MovieDiscovery.checkAPIError(lag, retryAfter: "1")
        }
        let rate = Data(#"{"error":{"code":"ratelimited","info":"Slow down"}}"#.utf8)
        #expect(throws: MovieDiscoveryError.rateLimited) {
            try MovieDiscovery.candidates(rate)
        }
        let invalid = Data(#"{"error":{"code":"badvalue","info":"Invalid parameter"}}"#.utf8)
        #expect(throws: MovieDiscoveryError.apiError("badvalue")) {
            try MovieDiscovery.films(invalid, candidates: MovieDiscovery.candidates(Self.search))
        }
        let unsafe = Data(#"{"error":{"code":"<script>"}}"#.utf8)
        #expect(throws: MovieDiscoveryError.apiError("unknown")) {
            try MovieDiscovery.checkAPIError(unsafe)
        }
    }

    @Test func apiErrorDoesNotBecomeEmptySearch() async throws {
        var calls = 0
        await #expect(throws: MovieDiscoveryError.apiError("badvalue")) {
            try await MovieDiscovery.search("Example") { _ in
                calls += 1
                return Data(#"{"error":{"code":"badvalue"}}"#.utf8)
            }
        }
        #expect(calls == 1)
    }

    @Test func backgroundBusyBackoffHonorsServerAndRecovers() async throws {
        var calls = 0
        var waits: [Int] = []
        let result = try await MovieDiscovery.retryBusy(background: true, operation: {
            calls += 1
            if calls == 1 { throw MovieDiscoveryError.serviceBusy(retryAfter: 15) }
            if calls == 2 { throw MovieDiscoveryError.serviceBusy(retryAfter: 5) }
            return Self.search
        }, sleep: { waits.append($0) })
        #expect(result == Self.search)
        #expect(calls == 3)
        #expect(waits == [15, 30])
    }

    @Test func backgroundBusyRetryIsBounded() async {
        var calls = 0
        var waits: [Int] = []
        await #expect(throws: MovieDiscoveryError.serviceBusy(retryAfter: 5)) {
            try await MovieDiscovery.retryBusy(background: true, operation: {
                calls += 1
                throw MovieDiscoveryError.serviceBusy(retryAfter: 5)
            }, sleep: { waits.append($0) })
        }
        #expect(calls == 4)
        #expect(waits == [10, 30, 60])
    }

    @Test func doesNotRetryInteractiveOrRateLimitedOrExcessiveDelay() async {
        for (background, error) in [(false, MovieDiscoveryError.serviceBusy(retryAfter: 5)),
                                     (true, .rateLimited), (true, .serviceBusy(retryAfter: 121))] {
            var calls = 0
            var waits: [Int] = []
            await #expect(throws: error) {
                try await MovieDiscovery.retryBusy(background: background, operation: {
                    calls += 1
                    throw error
                }, sleep: { waits.append($0) })
            }
            #expect(calls == 1)
            #expect(waits.isEmpty)
        }
    }

    @MainActor @Test func savesMovieOnceWithMetadataLink() throws {
        let container = try LibraryPersistence.makeContainer(inMemory: true)
        let movie = MovieResult(id: "Q123", title: "Example film", description: nil)
        #expect(try MovieDiscovery.save(movie, in: container.mainContext))
        #expect(try !MovieDiscovery.save(movie, in: container.mainContext))
        let items = try container.mainContext.fetch(FetchDescriptor<LibraryItem>())
        #expect(items.count == 1)
        #expect(items.first?.type == .movie)
        #expect(items.first?.link == movie.sourceURL.absoluteString)
    }
}
