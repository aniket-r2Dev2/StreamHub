import SwiftUI
import SwiftData

struct DiscoveryView: View {
    let libraryContainer: ModelContainer?
    @StateObject private var store = DiscoveryStore()
    @State private var query = ""
    @State private var genre = "All"
    @State private var language = "All"
    @State private var country = Locale.current.region?.identifier ?? "IN"
    @State private var date = Date()
    @State private var requestTask: Task<Void, Never>?
    @State private var saved: Set<Int> = []
    @State private var message: String?
    private let countries = ["IN", "US", "GB", "CA", "AU", "DE", "FR", "JP", "KR"]
    private let offline = ProcessInfo.processInfo.arguments.contains("--offline-ui-tests")

    private var genres: [String] { Array(Set(store.results.flatMap { $0.show.genres })).sorted() }
    private var languages: [String] { Array(Set(store.results.compactMap { $0.show.language })).sorted() }
    private var filtered: [DiscoveryResult] { DiscoveryStore.filtered(store.results, genre: genre, language: language) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("DISCOVER").font(.caption.weight(.semibold)).tracking(2).foregroundStyle(.secondary)
                    Text("Find your next show.").font(.largeTitle.bold())
                    Text("TV shows and upcoming episode schedules from TVmaze.").foregroundStyle(.secondary)
                }
                Spacer()
                if store.isLoading { ProgressView().controlSize(.small) }
            }
            HStack {
                TextField("Search TV shows", text: $query)
                    .textFieldStyle(.roundedBorder)
                    .accessibilityIdentifier("discovery-query")
                    .onSubmit { search() }
                Button("Search") { search() }
                    .buttonStyle(.borderedProminent)
                    .disabled(!(2...100).contains(query.trimmingCharacters(in: .whitespacesAndNewlines).count))
                    .accessibilityIdentifier("discovery-search")
            }
            HStack {
                Picker("Country", selection: $country) {
                    ForEach(countries, id: \.self) { code in
                        Text(Locale.current.localizedString(forRegionCode: code) ?? code).tag(code)
                    }
                }
                DatePicker("Date", selection: $date, displayedComponents: .date)
                Button("Local schedule") {
                    load(.schedule(country: country, date: DiscoveryRequest.dateString(date)))
                }
                Button("Global web schedule") {
                    load(.globalWeb(date: DiscoveryRequest.dateString(date)))
                }
            }
            HStack {
                Picker("Genre", selection: $genre) {
                    Text("All").tag("All")
                    ForEach(genres, id: \.self) { Text($0).tag($0) }
                }
                Picker("Language", selection: $language) {
                    Text("All").tag("All")
                    ForEach(languages, id: \.self) { Text($0).tag($0) }
                }
                Spacer()
                if let request = store.activeRequest {
                    Button("Refresh") { load(request, force: true) }
                        .disabled(store.isLoading)
                }
            }
            Text("Listed channels are metadata, not verified regional availability, prices or free-to-watch offers.")
                .font(.caption).foregroundStyle(.secondary)
            if let timestamp = store.fetchedAt {
                Text("Source fetched: \(timestamp.formatted(date: .abbreviated, time: .shortened))")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if let error = store.error {
                Text(error + (store.fetchedAt == nil ? "" : " Showing previously fetched results."))
                    .foregroundStyle(.secondary)
            }
            if let message { Text(message).font(.caption).foregroundStyle(.secondary) }
            if filtered.isEmpty {
                ContentUnavailableView(store.isLoading ? "Loading shows" : store.activeRequest == nil ? "Search or choose a schedule" : "No matching shows",
                                       systemImage: "sparkle.magnifyingglass",
                                       description: Text("Search by show name or browse a date. No movie catalogue or live availability guarantee."))
                    .frame(maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 10) {
                        ForEach(filtered) { result in
                            showRow(result)
                        }
                    }
                }
            }
            HStack {
                Link("Data: TVmaze", destination: URL(string: "https://www.tvmaze.com/")!)
                Text("·")
                Link("CC BY-SA 4.0", destination: URL(string: "https://creativecommons.org/licenses/by-sa/4.0/")!)
                Spacer()
                Text("Search terms and schedule parameters go to TVmaze.").font(.caption)
            }.font(.caption).foregroundStyle(.secondary)
        }
        .padding(24)
        .onAppear { if !countries.contains(country) { country = "IN" } }
        .onDisappear { requestTask?.cancel(); store.cancel() }
    }

    private func showRow(_ result: DiscoveryResult) -> some View {
        let show = result.show
        return HStack(alignment: .top, spacing: 12) {
            Image(systemName: "tv")
                .font(.title2).foregroundStyle(Color.accentColor)
                .frame(width: 48, height: 48)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 4) {
                Text(show.name).font(.headline)
                    .accessibilityIdentifier("discovery-title-\(show.id)")
                Text(([show.language].compactMap { $0 } + show.genres).joined(separator: " · "))
                    .font(.caption).foregroundStyle(.secondary)
                Text("Listed channel: " + show.channel + (show.channelRegion.map { " (\($0))" } ?? ""))
                    .font(.caption).foregroundStyle(.secondary)
                if let date = result.airDate { Text("Listed air date: " + date).font(.caption) }
                if let rating = show.rating?.average, (0...10).contains(rating) {
                    Text("TVmaze rating: " + rating.formatted(.number.precision(.fractionLength(1))) + "/10")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            Link("TVmaze details", destination: show.sourceURL)
            Button(saved.contains(show.id) ? "Saved" : "Save to library") { save(show) }
                .disabled(libraryContainer == nil || saved.contains(show.id))
                .accessibilityIdentifier("discovery-save-\(show.id)")
        }
        .padding(12)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 12))
    }

    private func search() {
        load(.search(query.trimmingCharacters(in: .whitespacesAndNewlines)))
    }

    private func load(_ request: DiscoveryRequest, force: Bool = false) {
        requestTask?.cancel()
        genre = "All"
        language = "All"
        message = nil
        requestTask = Task {
            if offline {
                await store.load(request, force: force) { request in
                    let data = Data("""
                    [{"show":{"id":990001,"name":"CI Discovery Show","language":"English","genres":["Drama"],"premiered":"2025-01-01","rating":{"average":8.0},"network":null,"webChannel":null}}]
                    """.utf8)
                    if case .search = request { return try DiscoveryClient.decode(data, request: request) }
                    return []
                }
            } else {
                await store.load(request, force: force)
            }
        }
    }

    private func save(_ show: DiscoveryShow) {
        guard let context = libraryContainer?.mainContext else { return }
        do {
            let added = try DiscoveryLibrary.save(show, in: context)
            saved.insert(show.id)
            message = added ? "Saved to My Library with TVmaze source link." : "Already in My Library."
        } catch {
            message = error.localizedDescription
        }
    }
}
