import Foundation
import Testing
@testable import StreamHub

struct RecommendationTests {
    private func candidate(_ id: Int, _ genres: [String], _ language: String?) -> DiscoveryResult {
        DiscoveryResult(show: DiscoveryShow(id: id, name: "Show \(id)", language: language,
                                            genres: genres, premiered: nil, rating: nil, network: nil, webChannel: nil))
    }

    @Test func ranksExplicitMatchesAndExcludesSaved() {
        let a = candidate(1, ["Drama"], "English")
        let b = candidate(2, ["Drama", "Comedy"], "English")
        let c = candidate(3, ["Crime"], "English")
        let d = candidate(4, ["Horror"], "French")
        let preferences = DiscoveryPreferences(genres: ["drama", "COMEDY"], languages: ["english"])
        let ranked = DiscoveryRecommendations.rank([a,b,c,d,b], preferences: preferences, savedLinks: [a.show.sourceURL.absoluteString])
        #expect(ranked.map(\.id) == [2,3])
        #expect(ranked.first?.score == 8)
        #expect(ranked.first?.reasons == ["Genre: Comedy", "Genre: Drama", "Language: English"])
    }

    @Test func noPreferencesNoGuessAndStableTies() {
        let a = candidate(1, ["Drama"], nil)
        let b = candidate(2, ["Drama"], nil)
        #expect(DiscoveryRecommendations.rank([a,b], preferences: .init(), savedLinks: []).isEmpty)
        let preferences = DiscoveryPreferences(genres: ["Drama"])
        #expect(DiscoveryRecommendations.rank([b,a], preferences: preferences, savedLinks: []).map(\.id) == [2,1])
        #expect(DiscoveryRecommendations.rank([a,b], preferences: preferences, savedLinks: [], limit: 1).map(\.id) == [1])
        #expect(DiscoveryRecommendations.rank([a,b], preferences: preferences, savedLinks: [], limit: 0).isEmpty)
    }

    @Test func preferencesRoundTripAndDiacritics() throws {
        let preferences = DiscoveryPreferences(genres: ["Drama"], languages: ["Español"])
        let decoded = try JSONDecoder().decode(DiscoveryPreferences.self, from: JSONEncoder().encode(preferences))
        #expect(decoded == preferences)
        let result = candidate(1, [], "Espanol")
        #expect(DiscoveryRecommendations.rank([result], preferences: decoded, savedLinks: []).map(\.id) == [1])
    }
}
