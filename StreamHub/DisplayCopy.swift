import Foundation

extension String {
    /// Native display copy only. Preserve original titles, search terms, links and backups.
    var uiDisplay: String {
        replacingOccurrences(of: "[ \t]*\u{2014}[ \t]*", with: " - ", options: .regularExpression)
    }
}
