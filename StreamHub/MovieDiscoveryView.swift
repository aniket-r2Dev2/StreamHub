import SwiftUI
import SwiftData

struct MovieDiscoveryView: View {
    let libraryContainer: ModelContainer?
    @State private var query = ""
    @State private var results: [MovieResult] = []
    @State private var savedLinks: Set<String> = []
    @State private var task: Task<Void, Never>?
    @State private var loading = false
    @State private var submitted = false
    @State private var message: String?
    @State private var fetchedAt: Date?
    @State private var generation = UUID()

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("MOVIES").font(.caption.weight(.semibold)).tracking(2).foregroundStyle(.secondary)
            Text("Find your next movie.").font(.largeTitle.bold())
            Text("Search Wikidata film titles. No API key required.").foregroundStyle(.secondary)
            HStack {
                TextField("Movie title", text: $query)
                    .textFieldStyle(.roundedBorder)
                    .accessibilityIdentifier("movie-query")
                    .onSubmit { search() }
                Button("Search") { search() }
                    .buttonStyle(.borderedProminent)
                    .disabled(loading || MovieDiscovery.cleanQuery(query) == nil)
                    .accessibilityIdentifier("movie-search")
                if loading { ProgressView().controlSize(.small) }
            }
            Text("Only directly classified films among the first 15 matches are shown. Metadata links are not playback or availability information.")
                .font(.caption).foregroundStyle(.secondary)
            if let fetchedAt {
                Text("Fetched: \(fetchedAt.formatted(date: .abbreviated, time: .shortened))")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if let message { Text(message.uiDisplay).font(.callout).foregroundStyle(.secondary) }
            if results.isEmpty {
                ContentUnavailableView(loading ? "Searching" : submitted ? "No movie results" : "Search for a film",
                                       systemImage: "film",
                                       description: Text("Try a specific title or alternate spelling. Coverage is incomplete."))
                    .frame(maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 10) {
                        ForEach(results) { movie in
                            HStack(alignment: .top, spacing: 12) {
                                Image(systemName: "film").font(.title2).foregroundStyle(Color.accentColor)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(movie.title.uiDisplay).font(.headline).accessibilityIdentifier("movie-title-\(movie.id)")
                                    if let description = movie.description {
                                        Text(description.uiDisplay).font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                                Spacer()
                                Link("Source", destination: movie.sourceURL)
                                Button(savedLinks.contains(movie.sourceURL.absoluteString) ? "Saved" : "Save to library") {
                                    save(movie)
                                }
                                .disabled(libraryContainer == nil || savedLinks.contains(movie.sourceURL.absoluteString))
                                .accessibilityIdentifier("movie-save-\(movie.id)")
                            }
                            .padding(12)
                            .background(.quaternary, in: RoundedRectangle(cornerRadius: 12))
                        }
                    }
                }
            }
            HStack {
                Link("Data: Wikidata", destination: URL(string: "https://www.wikidata.org/")!)
                Link("CC0", destination: URL(string: "https://creativecommons.org/publicdomain/zero/1.0/")!)
                Spacer()
                Text("Search terms and IP address go to Wikidata.").font(.caption)
            }.font(.caption).foregroundStyle(.secondary)
        }
        .padding(24)
        .onAppear { reloadSaved() }
        .onDisappear { generation = UUID(); task?.cancel(); loading = false }
    }

    private func search() {
        guard !loading, let text = MovieDiscovery.cleanQuery(query) else { return }
        task?.cancel()
        let token = UUID()
        generation = token
        loading = true
        submitted = true
        results = []
        fetchedAt = nil
        message = nil
        task = Task {
            defer { if generation == token { loading = false } }
            do {
                let found: [MovieResult]
                if ProcessInfo.processInfo.arguments.contains("--offline-ui-tests") {
                    found = [MovieResult(id: "Q999999999", title: "CI Discovery\u{2014}Movie", description: "Test\u{2014}film")]
                } else {
                    found = try await MovieDiscovery.search(text)
                }
                try Task.checkCancellation()
                guard generation == token else { return }
                results = found
                fetchedAt = Date()
            } catch is CancellationError {
                return
            } catch {
                guard generation == token else { return }
                message = error.localizedDescription
            }
        }
    }

    private func reloadSaved() {
        guard let context = libraryContainer?.mainContext else { return }
        do { savedLinks = Set(try context.fetch(FetchDescriptor<LibraryItem>()).compactMap(\.link)) }
        catch { message = "Could not load saved movies." }
    }
    private func save(_ movie: MovieResult) {
        guard let context = libraryContainer?.mainContext else { return }
        do {
            let added = try MovieDiscovery.save(movie, in: context)
            reloadSaved()
            message = added ? "Movie saved to My Library." : "Already in My Library."
        } catch { message = error.localizedDescription }
    }
}
