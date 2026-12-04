import SwiftUI
import SwiftData
import AppKit

private enum LibraryTab: String, CaseIterable, Identifiable {
    case watchlist = "Watchlist"
    case watched = "Watched"
    case bookmarks = "Bookmarks"
    case history = "History"
    var id: String { rawValue }
}

struct PersonalLibraryView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \LibraryItem.createdAt, order: .reverse) private var items: [LibraryItem]
    @State private var events: [LibraryEvent] = []
    @State private var tab: LibraryTab = .watchlist
    @State private var search = ""
    @State private var showAdd = false
    @State private var editing: LibraryItem?
    @State private var deleting: LibraryItem?
    @State private var showClearHistory = false
    @State private var showImport = false
    @State private var backupText = ""
    @State private var message: String?
    @State private var error: String?

    private var counts: LibraryStatistics { LibraryStatistics(items: items) }
    private var visibleItems: [LibraryItem] {
        items.filter { item in
            let matches = search.isEmpty || item.title.localizedStandardContains(search)
            switch tab {
            case .watchlist: return matches && item.type != .bookmark && item.watchedAt == nil
            case .watched: return matches && item.type != .bookmark && item.watchedAt != nil
            case .bookmarks: return matches && item.type == .bookmark
            case .history: return false
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 5) {
                    Text("MY LIBRARY").font(.caption.weight(.semibold)).tracking(2).foregroundStyle(.secondary)
                    Text("Your watchlist.").font(.largeTitle.bold())
                    Text("Private to this Mac. Mark titles watched yourself.").foregroundStyle(.secondary)
                }
                Spacer()
                Menu {
                    Button("Copy library backup as JSON") { exportBackup() }
                    Button("Import library backup…") { backupText = ""; showImport = true }
                    Button("Clear activity history…", role: .destructive) { showClearHistory = true }
                } label: { Label("Library options", systemImage: "ellipsis.circle") }
                Button { showAdd = true } label: { Label("Add title", systemImage: "plus") }
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("library-add")
            }
            HStack(spacing: 12) {
                statistic("To watch", count: counts.watchlist, icon: "clock")
                statistic("Watched", count: counts.watched, icon: "checkmark.circle")
                statistic("Bookmarks", count: counts.bookmarks, icon: "bookmark")
            }
            HStack(spacing: 4) {
                ForEach(LibraryTab.allCases) { item in
                    Button {
                        tab = item
                        if item == .history { reloadHistory() }
                    } label: {
                        Text(item.rawValue)
                            .font(.callout.weight(tab == item ? .semibold : .regular))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(
                                tab == item ? Color.accentColor.opacity(0.16) : Color.clear,
                                in: RoundedRectangle(cornerRadius: 7)
                            )
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(item.rawValue)
                    .accessibilityAddTraits(tab == item ? .isSelected : [])
                    .accessibilityIdentifier("library-tab-\(item.rawValue.lowercased())")
                }
            }
            .padding(4)
            .background(.quaternary, in: RoundedRectangle(cornerRadius: 10))
            if let message {
                Text(message.uiDisplay).font(.caption).foregroundStyle(.secondary)
            }
            if tab == .history {
                history
            } else {
                TextField("Search saved titles", text: $search).textFieldStyle(.roundedBorder)
                if visibleItems.isEmpty {
                    ContentUnavailableView("No saved titles", systemImage: "bookmark",
                                           description: Text("Add a title or bookmark to get started."))
                        .frame(maxHeight: .infinity)
                } else {
                    List {
                        ForEach(visibleItems) { item in
                            HStack(spacing: 10) {
                                Image(systemName: item.type.icon).font(.title2).foregroundStyle(Color.accentColor)
                                    .frame(width: 36)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(item.title.uiDisplay).font(.headline)
                                    Text(item.type.title + (item.watchedAt == nil ? "" : " · Watched"))
                                        .font(.caption).foregroundStyle(.secondary)
                                    if let link = item.link, let host = URL(string: link)?.host {
                                        Text(host.uiDisplay).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                                    }
                                }
                                Spacer()
                                if item.link != nil {
                                    Button { openLink(item) } label: { Image(systemName: "arrow.up.right.square") }
                                        .help("Open saved link in browser")
                                        .accessibilityLabel("Open \(item.title) in browser".uiDisplay)
                                }
                                if item.type != .bookmark {
                                    Button(item.watchedAt == nil ? "Mark watched" : "Mark unwatched") {
                                        perform { try LibraryRepository.toggleWatched(item, in: context) }
                                    }
                                    .accessibilityIdentifier("library-toggle-watched")
                                }
                                Button { editing = item } label: { Image(systemName: "pencil") }
                                    .accessibilityLabel("Edit \(item.title)".uiDisplay)
                                Button(role: .destructive) { deleting = item } label: { Image(systemName: "trash") }
                                    .accessibilityLabel("Delete \(item.title)".uiDisplay)
                            }
                            .buttonStyle(.borderless)
                            .padding(.vertical, 6)
                        }
                    }
                    .listStyle(.inset)
                }
            }
        }
        .padding(26)
        .sheet(isPresented: $showAdd) {
            LibraryEditor { title, kind, link in
                try LibraryRepository.add(title: title, kind: kind, link: link, in: context)
                tab = kind == .bookmark ? .bookmarks : .watchlist
                search = ""
            }
        }
        .sheet(item: $editing) { item in
            LibraryEditor(item: item) { title, _, link in
                try LibraryRepository.edit(item, title: title, link: link, in: context)
            }
        }
        .sheet(isPresented: $showImport) {
            VStack(alignment: .leading, spacing: 12) {
                Text("Import library backup").font(.title2.bold())
                Text("Paste exported JSON. Existing entries are kept; only new IDs are imported.").font(.caption)
                TextEditor(text: $backupText).frame(minHeight: 180).border(Color.secondary)
                HStack {
                    Spacer()
                    Button("Cancel") { showImport = false }
                    Button("Import") {
                        do {
                            let count = try LibraryRepository.importBackup(backupText, in: context)
                            message = "Imported \(count) new entries."
                            if tab == .history { reloadHistory() }
                            backupText = ""
                            showImport = false
                        } catch {
                            showImport = false
                            backupText = ""
                            self.error = error.localizedDescription
                        }
                    }
                    .disabled(backupText.isEmpty)
                }
            }.padding(22).frame(width: 520)
        }
        .confirmationDialog("Delete saved title and its activity?", isPresented: Binding(
            get: { deleting != nil }, set: { if !$0 { deleting = nil } })) {
            Button("Delete", role: .destructive) {
                if let item = deleting { perform { try LibraryRepository.remove(item, in: context) } }
                deleting = nil
            }
            Button("Cancel", role: .cancel) { deleting = nil }
        }
        .confirmationDialog("Clear all library activity? Watched status is kept.", isPresented: $showClearHistory) {
            Button("Clear history", role: .destructive) {
                perform { try LibraryRepository.clearHistory(in: context) }
                reloadHistory()
            }
            Button("Cancel", role: .cancel) {}
        }
        .alert("Library error", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("OK", role: .cancel) { error = nil }
        } message: { Text((error ?? "").uiDisplay) }
    }

    private func statistic(_ title: String, count: Int, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(title, systemImage: icon).font(.caption).foregroundStyle(.secondary)
            Text(count.formatted()).font(.title.bold()).monospacedDigit()
        }
        .padding(14).frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 12))
    }

    private var history: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("\(events.count) activity entries")
                .font(.caption).foregroundStyle(.secondary)
                .accessibilityIdentifier("library-history-count")
            if events.isEmpty {
                ContentUnavailableView("No activity yet", systemImage: "clock",
                                       description: Text("Mark a title watched or open a saved link."))
                    .frame(maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(events) { event in
                            HStack(alignment: .top, spacing: 10) {
                                Image(systemName: "clock").foregroundStyle(.secondary)
                                    .accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text((items.first { $0.id == event.itemID }?.title ?? "Saved title").uiDisplay)
                                        .font(.headline)
                                    Text(event.label)
                                        .font(.callout)
                                        .accessibilityIdentifier("library-history-action-\(event.action)")
                                    Text(event.date.formatted(date: .abbreviated, time: .shortened))
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                            }
                            .padding(10)
                            Divider()
                        }
                    }
                }
            }
        }
    }

    private func reloadHistory() {
        perform {
            events = try context.fetch(FetchDescriptor<LibraryEvent>(sortBy: [SortDescriptor(\.date, order: .reverse)]))
        }
    }

    private func perform(_ operation: () throws -> Void) {
        do { try operation() }
        catch { self.error = error.localizedDescription }
    }

    private func exportBackup() {
        perform {
            let text = try LibraryRepository.export(in: context)
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)
            message = "Backup copied. Save it as a JSON file somewhere private."
        }
    }

    private func openLink(_ item: LibraryItem) {
        guard let link = item.link, let url = PlatformURL.validated(link) else { return }
        // Do not inject scripts, read provider history or infer viewing time.
        perform {
            try LibraryRepository.recordLinkRequest(item, in: context)
            NSWorkspace.shared.open(url)
        }
    }
}

private struct LibraryEditor: View {
    @Environment(\.dismiss) private var dismiss
    let item: LibraryItem?
    let onSave: (String, LibraryKind, String?) throws -> Void
    @State private var title: String
    @State private var kind: LibraryKind
    @State private var link: String
    @State private var error: String?

    init(item: LibraryItem? = nil, onSave: @escaping (String, LibraryKind, String?) throws -> Void) {
        self.item = item
        self.onSave = onSave
        _title = State(initialValue: item?.title ?? "")
        _kind = State(initialValue: item?.type ?? .movie)
        _link = State(initialValue: item?.link ?? "")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(item == nil ? "Add to library" : "Edit saved title").font(.title2.bold())
            TextField("Title", text: $title).accessibilityIdentifier("library-title")
            Picker("Type", selection: $kind) {
                ForEach(LibraryKind.allCases) { type in Text(type.title).tag(type) }
            }.disabled(item != nil)
            TextField(kind == .bookmark ? "HTTPS link (required)" : "HTTPS link (optional)", text: $link)
                .accessibilityIdentifier("library-link")
            Text("Use official links. Avoid links containing private tokens.").font(.caption).foregroundStyle(.secondary)
            if let error { Text(error.uiDisplay).foregroundStyle(.red).font(.caption) }
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Save") {
                    do { try onSave(title, kind, link); dismiss() }
                    catch { self.error = error.localizedDescription }
                }
                .keyboardShortcut(.defaultAction)
                .accessibilityIdentifier("library-save")
                .disabled((try? LibraryRepository.validate(title: title, kind: kind, link: link)) == nil)
            }
        }
        .padding(22).frame(width: 440)
    }
}
