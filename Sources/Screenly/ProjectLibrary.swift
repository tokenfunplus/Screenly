import AVFoundation
import ScreenlyCore
import SwiftUI

/// A lazy, memory-only thumbnail. No frame files are written to the project.
struct MovieStill: View {
    let url: URL
    let seconds: Double
    var width = 300
    @State private var picture: CGImage?

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                Color.card
                if let picture {
                    Image(decorative: picture, scale: 1).resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: geometry.size.width, height: geometry.size.height)
                }
            }.clipped()
        }
        .task(id: StillID(url: url, seconds: seconds, width: width)) {
            picture = nil
            let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
            generator.maximumSize = CGSize(width: width, height: width)
            generator.appliesPreferredTrackTransform = true
            generator.requestedTimeToleranceBefore = CMTime(seconds: 0.2, preferredTimescale: 600)
            generator.requestedTimeToleranceAfter = CMTime(seconds: 0.2, preferredTimescale: 600)
            do {
                let result = try await generator.image(at: CMTime(seconds: seconds, preferredTimescale: 600))
                if !Task.isCancelled { picture = result.image }
            } catch {
                // A missing still does not prevent opening the movie.
            }
        }
        .accessibilityHidden(true)
    }

    private struct StillID: Equatable {
        var url: URL
        var seconds: Double
        var width: Int
    }
}

struct ProjectLibrary: View {
    @ObservedObject var studio: Studio
    @State private var projects = [LibraryProject]()
    @State private var query = ""
    @State private var loading = true
    @State private var organize: LibraryProject?
    @State private var section = Shelf.all
    @State private var sortByName = false

    private enum Shelf: Equatable {
        case all, favorites
        case collection(String)
        case tag(String)
    }
    private var collections: [String] {
        Set(projects.map(\.filing.collection).filter { !$0.isEmpty }).sorted()
    }
    private var tags: [String] { Set(projects.flatMap(\.filing.tags)).sorted() }
    private var filtered: [LibraryProject] {
        let results = projects.filter { item in
            guard item.matches(query) else { return false }
            switch section {
            case .all: return true
            case .favorites: return item.filing.favorite
            case .collection(let value): return item.filing.collection == value
            case .tag(let value): return item.filing.tags.contains(value)
            }
        }
        if sortByName {
            return results.sorted {
                $0.entry.movie.lastPathComponent.localizedStandardCompare($1.entry.movie.lastPathComponent)
                    == .orderedAscending
            }
        }
        return results
    }
    private var heading: String {
        switch section {
        case .all: L("Projects")
        case .favorites: L("Favorites")
        case .collection(let name), .tag(let name): name
        }
    }
    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                Button {
                    studio.home()
                } label: {
                    Label(L("New recording"), systemImage: "record.circle")
                }.buttonStyle(CapsuleButton(fill: .highlight, large: true))
                sidebarAction("Open movie", "film", studio.chooseVideo)
                sidebarAction("Restore archive", "shippingbox", studio.openArchive)
                Divider().padding(.vertical, 6)
                ScrollView {
                    VStack(alignment: .leading, spacing: 4) {
                        shelf(.all, "rectangle.grid.2x2", L("Projects"))
                        shelf(.favorites, "star", L("Favorites"))
                        if !collections.isEmpty {
                            category("Collections")
                            ForEach(collections, id: \.self) { name in shelf(.collection(name), "folder", name) }
                        }
                        if !tags.isEmpty {
                            category("Tags")
                            ForEach(tags, id: \.self) { name in shelf(.tag(name), "number", name) }
                        }
                    }
                }
                Divider()
                sidebarAction("Export queue", "tray.full") { studio.present(.queue) }
                sidebarAction("Show in Finder", "folder", studio.showFolder)
            }.padding(16).frame(width: 218).background(Color.card)
            Divider()
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 12) {
                    Text(verbatim: heading).lineLimit(1).font(.system(size: 25, weight: .bold, design: .rounded))
                    Spacer()
                    HStack {
                        Image(systemName: "magnifyingglass").foregroundStyle(Color.muted)
                        TextField(L("Search projects, steps and transcripts"), text: $query).textFieldStyle(.plain)
                        if !query.isEmpty {
                            Button {
                                query = ""
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                            }.buttonStyle(.plain)
                                .accessibilityLabel(L("Clear search"))
                        }
                    }.padding(.horizontal, 12).frame(width: 288, height: 34)
                        .background(Color.card, in: .rect(cornerRadius: 10))
                        .overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(Color.hairline) }
                    Menu {
                        Picker(L("Sort by"), selection: $sortByName) {
                            Text(L("Recent")).tag(false)
                            Text(L("Name")).tag(true)
                        }
                    } label: {
                        Image(systemName: "arrow.up.arrow.down")
                    }.menuStyle(.borderlessButton).fixedSize().accessibilityLabel(L("Sort by"))
                }
                RecoveryPanel(studio: studio)
                if loading {
                    ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if filtered.isEmpty {
                    ContentUnavailableView {
                        Label(
                            L(projects.isEmpty ? "Create your first tutorial" : "No projects found"),
                            systemImage: "film.stack")
                    } description: {
                        Text(L("Record or open a movie to start a project."))
                    } actions: {
                        if projects.isEmpty {
                            Button(L("New recording")) { studio.home() }.buttonStyle(CapsuleButton(fill: .highlight))
                        } else {
                            Button(L("All projects")) {
                                section = .all
                                query = ""
                            }
                        }
                    }
                } else {
                    ScrollView {
                        LazyVGrid(
                            columns: [GridItem(.adaptive(minimum: 236, maximum: 366), spacing: 18, alignment: .top)],
                            alignment: .leading, spacing: 18
                        ) {
                            ForEach(filtered) { item in card(item) }
                        }.padding(2)
                    }
                }
            }.padding(26).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .sheet(item: $organize) { item in
            OrganizeProject(filing: item.filing, collections: collections) { filing in save(filing, for: item) }
        }
        .task {
            let task = Task.detached(priority: .userInitiated) { try LibraryProject.recent(in: ProjectStore.folder()) }
            defer { loading = false }
            do {
                projects = try await withTaskCancellationHandler(
                    operation: { try await task.value }, onCancel: { task.cancel() })
            } catch { if !Task.isCancelled { studio.issue = error.localizedDescription } }
        }
    }

    private func category(_ name: String) -> some View {
        Text(L(name)).font(.subheadline.weight(.semibold)).foregroundStyle(Color.muted).padding(.top, 17).padding(
            .leading, 12)
    }
    private func sidebarAction(_ name: String, _ icon: String, _ run: @escaping () -> Void) -> some View {
        Button(action: run) {
            Label(L(name), systemImage: icon).frame(maxWidth: .infinity, minHeight: 30, alignment: .leading)
                .padding(.horizontal, 10).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
    private func shelf(_ value: Shelf, _ icon: String, _ name: String) -> some View {
        Button {
            section = value
        } label: {
            HStack(spacing: 9) {
                Image(systemName: icon).frame(width: 19)
                Text(verbatim: name).lineLimit(1)
                Spacer(minLength: 0)
                if value == .all { Text(verbatim: String(projects.count)).font(.callout.monospacedDigit()) }
            }.padding(10).contentShape(Rectangle())
        }.buttonStyle(.plain).foregroundStyle(section == value ? Color.lavender : .primary)
            .background(section == value ? Color.highlight.opacity(0.12) : .clear, in: .rect(cornerRadius: 9))
            .accessibilityAddTraits(section == value ? .isSelected : [])
    }

    private func save(_ filing: Filing, for item: LibraryProject) {
        guard let index = projects.firstIndex(where: { $0.id == item.id }) else { return }
        do {
            try filing.save(for: item.id)
            projects[index].filing = filing
            if case .collection(let name) = section, !collections.contains(name) { section = .all }
            if case .tag(let tag) = section, !tags.contains(tag) { section = .all }
        } catch { studio.issue = error.localizedDescription }
    }

    private func card(_ item: LibraryProject) -> some View {
        let entry = item.entry
        let name = entry.movie.deletingPathExtension().lastPathComponent
        return VStack(alignment: .leading, spacing: 0) {
            Button {
                studio.open(entry.movie)
            } label: {
                LibraryCover(entry: entry)
                    .aspectRatio(16 / 9, contentMode: .fit)
                    .overlay(alignment: .bottomTrailing) {
                        Text(clockText(entry.duration)).font(.caption.monospacedDigit()).padding(5)
                            .foregroundStyle(.white).background(.black.opacity(0.72), in: .rect(cornerRadius: 6))
                            .padding(9)
                    }
            }.buttonStyle(.plain).disabled(!entry.current).accessibilityLabel(Text(verbatim: name))
            HStack(spacing: 9) {
                VStack(alignment: .leading, spacing: 6) {
                    Button {
                        studio.open(entry.movie)
                    } label: {
                        Text(verbatim: name).font(.headline).lineLimit(1).truncationMode(.middle)
                    }.buttonStyle(.plain).disabled(!entry.current)
                    if entry.current {
                        HStack(spacing: 6) {
                            Text(entry.modified, format: .dateTime.month().day().hour().minute())
                            if item.stepCount > 0 {
                                Text("·")
                                Text(localizedFormat("%d steps", item.stepCount))
                            }
                        }.font(.caption).foregroundStyle(Color.muted).lineLimit(1)
                    } else {
                        Text(L("Original moved or modified")).font(.caption).foregroundStyle(.orange)
                    }
                }
                Spacer(minLength: 0)
                Button {
                    var copy = item.filing
                    copy.favorite.toggle()
                    save(copy, for: item)
                } label: {
                    Image(systemName: item.filing.favorite ? "star.fill" : "star").foregroundStyle(
                        item.filing.favorite ? Color.lavender : .muted)
                }
                .buttonStyle(.plain).help(L("Favorites")).accessibilityLabel(L("Favorites"))
                Menu {
                    Button(L("Organize")) { organize = item }
                    Button(L("Show in Finder")) { NSWorkspace.shared.activateFileViewerSelecting([entry.movie]) }
                        .disabled(!entry.current)
                } label: {
                    Image(systemName: "ellipsis")
                }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                    .accessibilityLabel(L("Organize"))
            }.padding(14)
        }.background(Color.card).clipShape(.rect(cornerRadius: 14))
            .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(Color.hairline).allowsHitTesting(false) }
    }
}

/// Generate a protected thumbnail only when the card scrolls into view.
private struct LibraryCover: View {
    let entry: ProjectEntry
    @State private var image: NSImage?
    var body: some View {
        Color.surface.overlay {
            if let image {
                Image(nsImage: image).resizable().scaledToFit()
            } else {
                Image(systemName: entry.current ? "film" : "questionmark.folder").font(.title).foregroundStyle(
                    Color.muted)
            }
        }.task(id: entry.id) {
            guard entry.current else { return }
            let input = entry
            do {
                let project = try await Task.detached(priority: .utility) {
                    try Project.load(from: input.id, movie: input.movie, duration: input.duration)
                }.value
                try Task.checkCancellation()
                let edit = project.timeline(pauses: [])
                let time = edit.sourceTime(at: min(1, edit.outputDuration / 2))
                let frame = GuideStep(time: time, text: "")
                let data = try await GuideFrames(edit: edit, edge: 520).png(for: frame, annotated: false)
                try Task.checkCancellation()
                image = NSImage(data: data)
            } catch { image = nil }
        }
    }
}

private struct OrganizeProject: View {
    @Environment(\.dismiss) var dismiss
    @State var filing: Filing
    let collections: [String]
    var save: (Filing) -> Void
    @State private var tags = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(L("Organize")).font(.title2.bold())
            HStack {
                TextField(L("Collection"), text: $filing.collection)
                if !collections.isEmpty {
                    Menu(L("Collections")) {
                        ForEach(collections, id: \.self) { name in Button(name) { filing.collection = name } }
                    }.fixedSize()
                }
            }
            TextField(L("Tags separated by commas"), text: $tags)
            Toggle(L("Favorites"), isOn: $filing.favorite)
            HStack {
                Button(L("Cancel")) { dismiss() }.keyboardShortcut(.cancelAction)
                Spacer()
                Button(L("Save")) {
                    filing.update(collection: filing.collection, tags: tags)
                    save(filing)
                    dismiss()
                }.keyboardShortcut(.defaultAction)
            }
        }.textFieldStyle(.roundedBorder).padding(24).frame(width: 425).onAppear {
            tags = filing.tags.joined(separator: ", ")
        }
    }
}
