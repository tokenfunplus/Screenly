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
    @Environment(\.dismiss) private var dismiss
    @State private var projects = [ProjectEntry]()
    @State private var query = ""
    @State private var loading = true
    @State private var failure: String?

    private var filtered: [ProjectEntry] {
        projects.filter { query.isEmpty || $0.movie.lastPathComponent.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Label(L("Projects"), systemImage: "rectangle.stack")
                    .font(.title2.weight(.semibold))
                Spacer()
                TextField(L("Search projects"), text: $query)
                    .textFieldStyle(.roundedBorder).frame(width: 220)
                Button(L("Close")) { dismiss() }.keyboardShortcut(.cancelAction)
            }
            Divider()
            if loading {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if filtered.isEmpty {
                ContentUnavailableView {
                    Label(L("No projects found"), systemImage: "film.stack")
                } description: {
                    Text(failure ?? L("Record or open a movie to start a project."))
                }
            } else {
                ScrollView {
                    LazyVGrid(columns: [.init(.adaptive(minimum: 190), spacing: 14)], spacing: 18) {
                        ForEach(filtered) { item in
                            Button {
                                dismiss()
                                studio.open(item.movie)
                            } label: {
                                VStack(alignment: .leading, spacing: 7) {
                                    Group {
                                        if item.current {
                                            MovieStill(url: item.movie, seconds: min(1, item.duration / 2))
                                        } else {
                                            Color.card.overlay(Image(systemName: "questionmark.folder").font(.title))
                                        }
                                    }
                                    .aspectRatio(16 / 9, contentMode: .fit)
                                    .clipShape(.rect(cornerRadius: 8))
                                    .overlay(alignment: .bottomTrailing) {
                                        Text(clockText(item.duration))
                                            .font(.caption.monospacedDigit()).padding(4)
                                            .background(.black.opacity(0.7), in: .rect(cornerRadius: 5))
                                            .padding(6)
                                    }
                                    Text(verbatim: item.movie.deletingPathExtension().lastPathComponent)
                                        .lineLimit(1).truncationMode(.middle).font(.headline)
                                    if item.current {
                                        Text(item.modified, format: .dateTime.month().day().hour().minute())
                                            .font(.caption).foregroundStyle(Color.muted)
                                    } else {
                                        Text(L("Original moved or modified")).font(.caption).foregroundStyle(.orange)
                                    }
                                }
                            }
                            .buttonStyle(.plain).disabled(!item.current)
                            .help(item.movie.lastPathComponent)
                        }
                    }.padding(3)
                }
            }
        }
        .padding(24).frame(width: 740, height: 520)
        .preferredColorScheme(.dark)
        .task {
            do {
                let entries = try await Task.detached(priority: .userInitiated) {
                    try ProjectStore.recent(in: ProjectStore.folder())
                }.value
                projects = entries
            } catch { failure = error.localizedDescription }
            loading = false
        }
    }
}
