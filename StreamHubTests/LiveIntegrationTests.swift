import Foundation
import Testing
@testable import StreamHub

// Explicitly selected by the live integration workflow, not the offline CI suite.
// Fixed public search/date inputs: no accounts, private data or playback requests.
@Suite(.serialized)
struct LiveIntegrationTests {
    @Test func liveTVmazeSearch() async throws {
        let results = try await DiscoveryClient.fetch(.search("The Office"))
        #expect(!results.isEmpty)
        #expect(results.contains { $0.show.name.localizedStandardContains("The Office") })
        #expect(results.allSatisfy { $0.show.isValid && $0.show.sourceURL.host == "www.tvmaze.com" })
        #expect(Set(results.map(\.id)).count == results.count)
    }

    @Test func liveCountrySchedule() async throws {
        let date = "2014-12-01"
        let results = try await DiscoveryClient.fetch(.schedule(country: "US", date: date))
        #expect(!results.isEmpty)
        #expect(results.allSatisfy { $0.airDate == date && $0.show.isValid })
    }

    @Test func liveGlobalWebSchedule() async throws {
        let date = "2020-05-29"
        let results = try await DiscoveryClient.fetch(.globalWeb(date: date))
        #expect(!results.isEmpty)
        #expect(results.allSatisfy { $0.airDate == date && $0.show.isValid })
    }

    @Test func liveCatalogueTransport() async throws {
        let data = try await Catalogue.download()
        let catalogue = try Catalogue.decode(data)
        #expect(!catalogue.platforms.isEmpty)
        #expect(catalogue.platforms.allSatisfy { Catalogue.validProviderURL($0.url) })
    }
    @Test func liveWikidataMovieSearch() async throws {
        let results = try await MovieDiscovery.search("The Godfather", background: true)
        #expect(!results.isEmpty)
        #expect(results.contains { $0.title.localizedStandardContains("The Godfather") })
        #expect(results.allSatisfy { MovieDiscovery.validID($0.id) })
    }
}
