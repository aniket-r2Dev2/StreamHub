import Foundation
import Testing
@testable import StreamHub

struct StreamHubTests {
    @Test func acceptsHTTPSAndBareHost() {
        #expect(PlatformURL.validated(" https://example.com/watch ")?.host == "example.com")
        #expect(PlatformURL.validated("example.com/watch", allowBareHost: true)?.absoluteString == "https://example.com/watch")
    }

    @Test(arguments: ["http://example.com", "file:///etc/passwd", "javascript:alert(1)",
                      "https://user:password@example.com", "https://", "",
                      "https://example.com/a b", "https://example.com\\evil"])
    func rejectsUnsafeURLs(_ value: String) {
        #expect(PlatformURL.validated(value) == nil)
        #expect(PlatformURL.validated(value, allowBareHost: true) == nil)
    }

    @Test func updatedCatalogue() {
        let platforms = PlatformManager.defaultPlatforms
        #expect(platforms.contains { $0.name == "JioHotstar" })
        #expect(platforms.contains { $0.name == "YouTube" })
        #expect(!platforms.contains { $0.name == "JioCinema" || $0.name == "Disney+ Hotstar" })
        #expect(Set(platforms.map(\.id)).count == platforms.count)
        #expect(platforms.allSatisfy { PlatformURL.validated($0.url) != nil })
    }

    @Test func customPlatformsPersistAndCanBeRemoved() throws {
        let suite = "StreamHubTests." + UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let manager = PlatformManager(defaults: defaults)
        let added = try #require(manager.addCustomPlatform(name: " Example ", url: "example.com"))
        #expect(added.name == "Example")
        #expect(manager.addCustomPlatform(name: "Unsafe", url: "http://example.com") == nil)
        #expect(manager.addCustomPlatform(name: " ", url: "https://example.com") == nil)
        let restored = PlatformManager(defaults: defaults)
        #expect(restored.platforms.contains { $0.id == added.id })
        restored.removePlatform(added)
        #expect(!PlatformManager(defaults: defaults).platforms.contains { $0.id == added.id })
        let builtIn = try #require(restored.platforms.first { !$0.isCustom })
        restored.removePlatform(builtIn)
        #expect(restored.platforms.contains(builtIn))
    }

    @Test func corruptStorageFallsBackToDefaults() throws {
        let suite = "StreamHubTests." + UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(Data("invalid JSON".utf8), forKey: "customPlatforms")
        #expect(PlatformManager(defaults: defaults).platforms == PlatformManager.defaultPlatforms)
    }
}
