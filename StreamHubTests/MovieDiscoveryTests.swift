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
