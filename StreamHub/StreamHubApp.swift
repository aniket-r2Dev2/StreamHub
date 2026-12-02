import SwiftUI
import AppKit
import SwiftData

@main
struct StreamHubApp: App {
    // Never delete a database or silently substitute an ephemeral store on failure.
    // The offline UI test process uses a separate in-memory library.
    private let libraryContainer = try? LibraryPersistence.makeContainer(
        inMemory: ProcessInfo.processInfo.arguments.contains("--offline-ui-tests"))
    var body: some Scene {
        Window("StreamHub", id: "main") {
            ContentView(libraryContainer: libraryContainer)
        }
        .defaultSize(width: 1200, height: 800)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Add Platform…") {
                    NotificationCenter.default.post(name: .showAddPlatform, object: nil)
                }
                .keyboardShortcut("n", modifiers: .command)
            }
            CommandMenu("Navigate") {
                Button("Find Platform…") {
                    NotificationCenter.default.post(name: .showPlatformPalette, object: nil)
                }
                .keyboardShortcut("k", modifiers: .command)
                Button("Discover") {
                    NotificationCenter.default.post(name: .showDiscovery, object: nil)
                }
                .keyboardShortcut("d", modifiers: .command)
                Button("My Library") {
                    NotificationCenter.default.post(name: .showLibrary, object: nil)
                }
                .keyboardShortcut("l", modifiers: .command)
                Button("Home") {
                    NotificationCenter.default.post(name: .showHome, object: nil)
                }
                .keyboardShortcut("0", modifiers: .command)
            }
            CommandGroup(replacing: .help) {
                Link("StreamHub Help", destination: URL(string: "https://github.com/aniket-r2Dev2/StreamHub")!)
                Link("Report an Issue", destination: URL(string: "https://github.com/aniket-r2Dev2/StreamHub/issues")!)
            }
        }
    }
}

extension Notification.Name {
    static let showAddPlatform = Notification.Name("showAddPlatform")
    static let showPlatformPalette = Notification.Name("showPlatformPalette")
    static let showHome = Notification.Name("showHome")
    static let showLibrary = Notification.Name("showLibrary")
    static let showDiscovery = Notification.Name("showDiscovery")
}
