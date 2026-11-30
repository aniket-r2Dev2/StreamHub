import SwiftUI

enum Appearance: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    var scheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

struct HomeDashboard: View {
    @ObservedObject var manager: PlatformManager
    let onOpen: (UUID) -> Void
    let onSearch: () -> Void
    let onAdd: () -> Void

    private var recents: [StreamingPlatform] {
        let visible = Set(manager.visiblePlatforms.map(\.id))
        return manager.recentPlatforms.filter { visible.contains($0.id) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 7) {
                    Text("HOME").font(.caption.weight(.semibold)).tracking(2).foregroundStyle(.secondary)
                    Text("Your entertainment.").font(.largeTitle.bold())
                    Text("Your favorite streaming platforms in one place.")
                        .foregroundStyle(.secondary)
                }
                .accessibilityIdentifier("home-heading")

                HStack(alignment: .center, spacing: 18) {
                    VStack(alignment: .leading, spacing: 10) {
                        Label("YOUR NEXT WATCH", systemImage: "play.tv").font(.caption.weight(.semibold)).tracking(1)
                            .foregroundStyle(.white.opacity(0.82))
                        Text("Find your next favorite.").font(.title.bold()).foregroundStyle(.white)
                        Text("Open an official streaming service, or add your own.")
                            .font(.callout).foregroundStyle(.white.opacity(0.86))
                        Button(action: onSearch) {
                            Label("Find a platform", systemImage: "magnifyingglass")
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.white)
                        .foregroundStyle(Color(red: 0.15, green: 0.17, blue: 0.30))
                        .accessibilityIdentifier("home-search")
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "play.rectangle.on.rectangle")
                        .font(.system(size: 68, weight: .ultraLight))
                        .foregroundStyle(.white.opacity(0.45))
                        .accessibilityHidden(true)
                }
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    LinearGradient(colors: [Color(red: 0.24, green: 0.27, blue: 0.48),
                                            Color(red: 0.12, green: 0.14, blue: 0.27)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: 18)
                )

                if !recents.isEmpty {
                    HStack {
                        Text("Recently opened").font(.title2.bold())
                        Spacer()
                        Button("Clear") { manager.clearRecents() }.buttonStyle(.borderless)
                            .accessibilityIdentifier("clear-recents")
                    }
                    .accessibilityIdentifier("recents-heading")
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(recents) { platform in
                                Button { onOpen(platform.id) } label: {
                                    Label(platform.name, systemImage: platform.icon)
                                        .padding(10)
                                        .background(.quaternary, in: RoundedRectangle(cornerRadius: 10))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                HStack {
                    Text("Platforms").font(.title2.bold())
                    Spacer()
                    Text("\(manager.visiblePlatforms.count) available").font(.caption).foregroundStyle(.secondary)
                    Button(action: onAdd) { Label("Add", systemImage: "plus") }
                        .accessibilityIdentifier("home-add-platform")
                }
                if manager.visiblePlatforms.isEmpty {
                    ContentUnavailableView("No matching platforms", systemImage: "line.3.horizontal.decrease.circle",
                                           description: Text("Change the sidebar filters to see more services."))
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 170), spacing: 14)], spacing: 14) {
                        ForEach(manager.visiblePlatforms) { platform in
                            PlatformTile(platform: platform, entry: manager.entry(for: platform.id),
                                         favorite: manager.favorites.contains(platform.id),
                                         onOpen: { onOpen(platform.id) },
                                         onFavorite: { manager.toggleFavorite(platform.id) })
                        }
                    }
                }
                Text("Provider subscriptions and regional restrictions may apply.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            .padding(26)
            .frame(maxWidth: 1200)
            .frame(maxWidth: .infinity)
        }
        .accessibilityIdentifier("home-dashboard")
    }
}

private struct PlatformTile: View {
    let platform: StreamingPlatform
    let entry: Catalogue.Entry?
    let favorite: Bool
    let onOpen: () -> Void
    let onFavorite: () -> Void

    private var tint: Color {
        switch platform.name.lowercased() {
        case "netflix", "youtube": return .red
        case "prime video": return .blue
        case "jiohotstar": return .indigo
        case "waves": return .teal
        default: return .accentColor
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: platform.icon).font(.title2.weight(.medium))
                    .foregroundStyle(tint)
                    .frame(width: 42, height: 42)
                    .background(tint.opacity(0.13), in: RoundedRectangle(cornerRadius: 12))
                Spacer()
                Button(action: onFavorite) {
                    Image(systemName: favorite ? "star.fill" : "star")
                        .foregroundStyle(favorite ? Color.orange : Color.secondary)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(favorite ? "Remove \(platform.name) from favorites" : "Add \(platform.name) to favorites")
            }
            Button(action: onOpen) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(platform.name).font(.headline).lineLimit(1)
                    Text(entry?.categories.joined(separator: " · ") ?? "Custom platform")
                        .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    Label(entry?.playbackMode == "browser" ? "Open in browser" : "Open platform",
                          systemImage: entry?.playbackMode == "browser" ? "arrow.up.right.square" : "play.circle")
                        .font(.caption.weight(.medium)).foregroundStyle(Color.accentColor)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Open \(platform.name)")
            .accessibilityIdentifier("platform-card-\(platform.id.uuidString)")
        }
        .padding(14)
        .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 14))
        .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(.secondary.opacity(0.14)) }
    }
}

struct PlatformPalette: View {
    @ObservedObject var manager: PlatformManager
    let onOpen: (UUID) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @FocusState private var focused: Bool
    @State private var selection: UUID?

    private var results: [StreamingPlatform] { manager.search(query) }

    private func open(_ id: UUID) {
        onOpen(id)
        dismiss()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Find a platform").font(.title2.bold())
            TextField("Search by name, website or category", text: $query)
                .textFieldStyle(.roundedBorder)
                .focused($focused)
                .accessibilityIdentifier("palette-search")
                .onSubmit {
                    if let id = selection ?? results.first?.id { open(id) }
                }
            if results.isEmpty {
                ContentUnavailableView("No results", systemImage: "magnifyingglass")
                    .frame(maxHeight: .infinity)
            } else {
                List(selection: $selection) {
                    ForEach(results) { platform in
                        Button { open(platform.id) } label: {
                            HStack {
                                Label(platform.name, systemImage: platform.icon)
                                Spacer()
                                Text(PlatformURL.validated(platform.url)?.host ?? "")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .tag(platform.id)
                        .accessibilityIdentifier("palette-result-\(platform.id.uuidString)")
                    }
                }
                .listStyle(.plain)
            }
            HStack {
                Text("Search all platforms, regardless of sidebar filters.").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Open") {
                    if let id = selection ?? results.first?.id { open(id) }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(results.isEmpty)
            }
        }
        .padding(20)
        .frame(width: 530, height: 380)
        .onAppear { focused = true; selection = results.first?.id }
        .onChange(of: query) { _, _ in selection = results.first?.id }
    }
}
