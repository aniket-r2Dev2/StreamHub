import Foundation
import Combine

struct StreamingPlatform: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var url: String
    var icon: String
    var isCustom = false
}

enum PlatformURL {
    static func validated(_ input: String, allowBareHost: Bool = false) -> URL? {
        let value = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty,
              !value.contains(where: { $0.isWhitespace || $0.isNewline }),
              !value.contains("\\") else { return nil }
        let candidate = allowBareHost && !value.contains("://") ? "https://" + value : value
        guard let components = URLComponents(string: candidate),
              components.scheme?.lowercased() == "https",
              let host = components.host, !host.isEmpty,
              components.user == nil, components.password == nil,
              let url = components.url else { return nil }
        return url
    }
}

final class PlatformManager: ObservableObject {
    @Published private(set) var platforms: [StreamingPlatform] = []
    private let defaults: UserDefaults
    private static let storageKey = "customPlatforms"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let saved = defaults.data(forKey: Self.storageKey)
            .flatMap { try? JSONDecoder().decode([StreamingPlatform].self, from: $0) } ?? []
        platforms = Self.defaultPlatforms + saved.filter { $0.isCustom }
    }

    static let defaultPlatforms = [
        StreamingPlatform(name: "Prime Video", url: "https://www.primevideo.com", icon: "play.rectangle.fill"),
        StreamingPlatform(name: "Netflix", url: "https://www.netflix.com", icon: "tv.fill"),
        StreamingPlatform(name: "JioHotstar", url: "https://www.hotstar.com", icon: "star.fill"),
        StreamingPlatform(name: "YouTube", url: "https://www.youtube.com", icon: "play.circle.fill"),
        StreamingPlatform(name: "ZEE5", url: "https://www.zee5.com", icon: "play.square.fill"),
        StreamingPlatform(name: "SonyLIV", url: "https://www.sonyliv.com", icon: "rectangle.stack.fill"),
        StreamingPlatform(name: "Airtel Xstream", url: "https://www.airtelxstream.in", icon: "antenna.radiowaves.left.and.right"),
        StreamingPlatform(name: "Apple TV", url: "https://tv.apple.com", icon: "appletv"),
        StreamingPlatform(name: "WAVES", url: "https://www.wavespb.com", icon: "waveform")
    ]

    @discardableResult
    func addCustomPlatform(name: String, url: String) -> StreamingPlatform? {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, let validated = PlatformURL.validated(url, allowBareHost: true) else { return nil }
        let platform = StreamingPlatform(name: name, url: validated.absoluteString, icon: "globe", isCustom: true)
        platforms.append(platform)
        save()
        return platform
    }

    func removePlatform(_ platform: StreamingPlatform) {
        guard platform.isCustom else { return }
        platforms.removeAll { $0.id == platform.id && $0.isCustom }
        save()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(platforms.filter(\.isCustom)) {
            defaults.set(data, forKey: Self.storageKey)
        }
    }
}
