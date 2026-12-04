import Foundation
import SwiftData
import Testing
@testable import StreamHub

struct DiscoveryTests {
    private static let show = """
    {"id":123,"name":"Example Show","language":"English","genres":["Drama"],"rating":{"average":8.5},"network":{"name":"Example TV","country":{"code":"IN"}}}
    """

    @Test func requestEncodingAndScope() throws {
        let url = try #require(DiscoveryRequest.search("A & B?").url)
        let parts = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false))
        #expect(parts.host == "api.tvmaze.com")
        #expect(parts.queryItems?.first?.value == "A & B?")
        #expect(DiscoveryRequest.search(" ").url == nil)
        #expect(DiscoveryRequest.schedule(country: "IN&bad", date: "2026-12-02").url == nil)
        #expect(DiscoveryRequest.schedule(country: "IN", date: "2026-02-30").url == nil)
        #expect(DiscoveryRequest.globalWeb(date: "2026-02-29").url == nil)
        #expect(DiscoveryRequest.globalWeb(date: "2028-02-29").url != nil)
        let global = try #require(DiscoveryRequest.globalWeb(date: "2026-12-02").url)
        #expect(URLComponents(url: global, resolvingAgainstBaseURL: false)?.queryItems?.first?.value == "")
    }

    @Test func decodeSearchAndScheduleDeduplicatesAndFilters() throws {
        let search = Data("[{\"show\":\(Self.show)},{\"show\":\(Self.show)}]".utf8)
        let results = try DiscoveryClient.decode(search, request: .search("Example"))
        #expect(results.count == 1)
        let first = try #require(results.first)
        #expect(first.show.channelRegion == "IN")
        #expect(first.show.sourceURL.absoluteString == "https://www.tvmaze.com/shows/123")
        let schedule = Data("[{\"airdate\":\"2026-12-02\",\"_embedded\":{\"show\":\(Self.show)}}]".utf8)
        let dated = try DiscoveryClient.decode(schedule, request: .globalWeb(date: "2026-12-02"))
        #expect(dated.first?.airDate == "2026-12-02")
        let local = Data("[{\"airdate\":\"2026-12-02\",\"show\":\(Self.show)}]".utf8)
        #expect(try DiscoveryClient.decode(local, request: .schedule(country: "IN", date: "2026-12-02")) == dated)
    }

    @MainActor @Test func cacheKeepsOnlyMatchingResultsAndPreservesOnFailure() async throws {
        let store = DiscoveryStore()
        let request = DiscoveryRequest.search("Example")
        let data = Data("[{\"show\":\(Self.show)}]".utf8)
        let results = try DiscoveryClient.decode(data, request: request)
        let now = Date(timeIntervalSince1970: 10000)
        await store.load(request, now: now) { _ in results }
        #expect(store.results == results)
        #expect(DiscoveryStore.filtered(results, genre: "Drama", language: "English").count == 1)
        #expect(DiscoveryStore.filtered(results, genre: "Comedy", language: "All").isEmpty)
        var called = false
        await store.load(request, now: now.addingTimeInterval(30)) { _ in called = true; return [] }
        #expect(!called)
        await store.load(request, force: true) { _ in throw DiscoveryError.rateLimited }
        #expect(store.results == results)
        #expect(store.error != nil)
        await store.load(.search("Different")) { _ in throw DiscoveryError.response }
        #expect(store.results.isEmpty)
        #expect(store.fetchedAt == nil)
    }

    @MainActor @Test func savingIsIdempotentAndKeepsAttribution() throws {
        let container = try LibraryPersistence.makeContainer(inMemory: true)
        let show = try JSONDecoder().decode(DiscoveryShow.self, from: Data(Self.show.utf8))
        #expect(try DiscoveryLibrary.save(show, in: container.mainContext))
        #expect(try !DiscoveryLibrary.save(show, in: container.mainContext))
        let items = try container.mainContext.fetch(FetchDescriptor<LibraryItem>())
        #expect(items.count == 1)
        #expect(items.first?.link == show.sourceURL.absoluteString)
        #expect(items.first?.type == .show)
    }
}
