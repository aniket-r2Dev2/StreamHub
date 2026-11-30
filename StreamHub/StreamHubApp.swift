import SwiftUI
import AppKit

@main
struct StreamHubApp: App {
    var body: some Scene {
        Window("StreamHub", id: "main") {
            ContentView()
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
}
