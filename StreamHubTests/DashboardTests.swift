import Foundation
import Testing
@testable import StreamHub

struct DashboardTests {
    @Test func recentPlatformsPersistDeduplicateAndClear() throws {
        let suite = "DashboardTests." + UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let manager = PlatformManager(defaults: defaults)
        let first = try #require(manager.platforms.first)
        let second = try #require(manager.platforms.dropFirst().first)
        manager.recordOpened(first.id)
        manager.recordOpened(second.id)
        manager.recordOpened(first.id)
        manager.recordOpened(UUID())
        #expect(manager.recentPlatforms.map(\.id) == [first.id, second.id])
        let restored = PlatformManager(defaults: defaults)
        #expect(restored.recentPlatforms.map(\.id) == [first.id, second.id])
        let custom = try #require(restored.addCustomPlatform(name: "Test", url: "example.org"))
        restored.recordOpened(custom.id)
        restored.removePlatform(custom)
        #expect(!restored.recentIDs.contains(custom.id))
        restored.clearRecents()
        #expect(PlatformManager(defaults: defaults).recentPlatforms.isEmpty)
    }

    @Test func recentPlatformsAreBounded() throws {
        let suite = "DashboardTests." + UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let manager = PlatformManager(defaults: defaults)
        for platform in manager.platforms { manager.recordOpened(platform.id) }
        #expect(manager.recentIDs.count == 8)
        #expect(manager.recentIDs.first == manager.platforms.last?.id)
    }

    @Test func paletteSearchMatchesNamesHostsCategoriesAndMultipleTerms() throws {
        let suite = "DashboardTests." + UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let manager = PlatformManager(defaults: defaults)
        #expect(manager.search("  NETFLIX ").map(\.name) == ["Netflix"])
        #expect(manager.search("hotstar.com").map(\.name) == ["JioHotstar"])
        #expect(manager.search("sports").contains { $0.name == "JioHotstar" })
        #expect(manager.search("jio sports").map(\.name) == ["JioHotstar"])
        #expect(manager.search("nonexistent platform").isEmpty)
        #expect(manager.search(" ").count == manager.platforms.count)
        manager.onlyFavorites = true
        #expect(manager.visiblePlatforms.isEmpty)
        #expect(manager.search("Netflix").count == 1)
    }
}
