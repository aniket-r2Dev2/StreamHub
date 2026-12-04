import Foundation
import Testing
@testable import StreamHub

struct BrandTests {
    @Test func canonicalIdentityAndCatalogue() {
        #expect(WatchvaneBrand.name == "Watchvane")
        #expect(WatchvaneBrand.repositoryURL.absoluteString == "https://github.com/aniket-r2Dev2/watchvane")
        #expect(WatchvaneBrand.userAgent == "Watchvane (https://github.com/aniket-r2Dev2/watchvane)")
        #expect(Catalogue.endpoint.absoluteString == "https://raw.githubusercontent.com/aniket-r2Dev2/watchvane/main/StreamHub/platforms.json")
        #expect(Catalogue.bundled != nil)
    }

    @Test func preservesNativeBundleIdentity() {
        #expect(Bundle.main.bundleIdentifier == "com.aniket.StreamHub")
        #expect(Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String == WatchvaneBrand.name)
    }
}
