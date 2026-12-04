import Foundation

struct DiscoveryPreferences: Codable, Equatable {
    var genres: Set<String> = []
    var languages: Set<String> = []

    static func normalized(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX"))
    }

    var isEmpty: Bool { genres.isEmpty && languages.isEmpty }
}

struct LocalRecommendation: Identifiable, Equatable {
    let result: DiscoveryResult
    let score: Int
    let reasons: [String]
    var id: Int { result.id }
}

enum DiscoveryRecommendations {
    // Explicit preferences only. No inferred viewing, tracking, network requests,
    // ratings masquerading as popularity or claims of streaming availability.
    static func rank(_ candidates: [DiscoveryResult], preferences: DiscoveryPreferences,
                     savedLinks: Set<String>, limit: Int = 20) -> [LocalRecommendation] {
        guard !preferences.isEmpty, limit > 0 else { return [] }
        let preferredGenres = Set(preferences.genres.map(DiscoveryPreferences.normalized).filter { !$0.isEmpty })
        let preferredLanguages = Set(preferences.languages.map(DiscoveryPreferences.normalized).filter { !$0.isEmpty })
        var seen = Set<Int>()
        let matches = candidates.enumerated().compactMap { index, result -> (Int, LocalRecommendation)? in
            let show = result.show
            guard show.isValid, !savedLinks.contains(show.sourceURL.absoluteString), seen.insert(show.id).inserted else { return nil }
            let matchedGenres = Set(show.genres.filter {
                preferredGenres.contains(DiscoveryPreferences.normalized($0))
            }).sorted()
            let matchedLanguage = show.language.flatMap { preferredLanguages.contains(DiscoveryPreferences.normalized($0)) ? $0 : nil }
            let score = matchedGenres.count * 3 + (matchedLanguage == nil ? 0 : 2)
            guard score > 0 else { return nil }
            var reasons = matchedGenres.map { "Genre: " + $0 }
            if let matchedLanguage { reasons.append("Language: " + matchedLanguage) }
            return (index, LocalRecommendation(result: result, score: score, reasons: reasons))
        }
        return Array(matches.sorted {
            if $0.1.score != $1.1.score { return $0.1.score > $1.1.score }
            return $0.0 < $1.0
        }.prefix(min(limit, 100)).map { $0.1 })
    }
}
