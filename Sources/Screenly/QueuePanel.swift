import ScreenlyCore
import SwiftUI

struct QueuePanel: View {
    @ObservedObject var studio: Studio
    @State private var stopping = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Label(L("Export queue"), systemImage: "tray.full").font(.title2.bold())
                Spacer()
                Text("\(studio.deliveries.count)").font(.headline.monospacedDigit())
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(Color.surface, in: Capsule())
            }
            if let failure = studio.deliveryFailure {
                HStack(alignment: .top) {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                    Text(verbatim: failure).lineLimit(4).textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Button {
                        studio.deliveryFailure = nil
                    } label: {
                        Image(systemName: "xmark").accessibilityLabel(L("Close"))
                    }.buttonStyle(.plain)
                }.padding(12).background(.orange.opacity(0.09), in: RoundedRectangle(cornerRadius: 12))
            }
            if studio.deliveries.isEmpty {
                ContentUnavailableView {
                    Label(L("No pending exports"), systemImage: "tray")
                } description: {
                    Text(L("Choose Add to queue in Export to save a version here."))
                }.frame(height: 160)
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(studio.deliveries) { entry in
                            row(entry, active: studio.backgroundJob == entry.id)
                        }
                    }.padding(.trailing, 8)
                }
                .frame(height: min(300, CGFloat(studio.deliveries.count) * 98 + 38))
                Label {
                    Text(
                        L(
                            "The queue stores edits and captions on this Mac. If privacy masks change, remove the old version and add it again."
                        )
                    )
                    .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "lock.shield")
                }.font(.callout).foregroundStyle(Color.muted)
            }
            Divider()
            HStack {
                Button(L("Close")) { studio.panel = nil }.keyboardShortcut(.cancelAction)
                Spacer()
                if studio.backgroundJob != nil {
                    Button {
                        stopping = true
                        studio.stopQueue()
                    } label: {
                        Label(stopping ? L("Stopping…") : L("Stop queue"), systemImage: "stop.fill")
                    }.disabled(stopping)
                } else if !studio.deliveries.isEmpty {
                    Button {
                        studio.startQueue()
                    } label: {
                        Label(
                            studio.deliveryFailure == nil ? L("Run queue") : L("Retry queue"), systemImage: "play.fill")
                    }.buttonStyle(CapsuleButton(fill: .highlight)).keyboardShortcut(.defaultAction)
                        .disabled(studio.running || studio.phase != .idle)
                }
            }.buttonStyle(CapsuleButton())
        }
        .padding(24).frame(width: 540)
        .onChange(of: studio.backgroundJob) { _, job in
            if job == nil { stopping = false }
        }
    }

    private func row(_ entry: RenderDelivery, active: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Text(verbatim: entry.ext.uppercased())
                    .font(.caption.bold().monospaced()).foregroundStyle(Color.lavender)
                    .frame(width: 42, height: 42).background(Color.surface, in: RoundedRectangle(cornerRadius: 11))
                VStack(alignment: .leading, spacing: 3) {
                    Text(verbatim: entry.url.lastPathComponent).font(.headline)
                        .lineLimit(1).truncationMode(.middle)
                    Text(verbatim: entry.url.deletingLastPathComponent().path)
                        .lineLimit(1).truncationMode(.middle).font(.caption).foregroundStyle(Color.muted)
                    Text(verbatim: entry.edit.source.lastPathComponent + "  ·  " + clockText(entry.edit.outputDuration))
                        .lineLimit(1).truncationMode(.middle).font(.caption).foregroundStyle(Color.muted)
                }
                Spacer(minLength: 0)
                if !active {
                    Button {
                        studio.redirect(entry)
                    } label: {
                        Image(systemName: "folder").accessibilityLabel(L("Change destination…"))
                    }.disabled(studio.backgroundJob != nil).help(L("Change destination…"))
                    Button {
                        studio.deliveryFailure = nil
                        studio.deliveries.removeAll { $0.id == entry.id }
                    } label: {
                        Image(systemName: "trash").accessibilityLabel(L("Remove from queue"))
                    }.help(L("Remove from queue"))
                }
            }.buttonStyle(.borderless)
            if active {
                HStack {
                    ProgressView(value: studio.backgroundProgress).accessibilityLabel(L("Export"))
                    Text(studio.backgroundProgress, format: .percent.precision(.fractionLength(0)))
                    if let eta = studio.backgroundETA {
                        Text(localizedFormat("About %@ left", clockText(eta))).foregroundStyle(Color.muted)
                    }
                }.font(.caption.monospacedDigit())
            }
        }.padding(12)
            .background(active ? Color.highlight.opacity(0.08) : Color.surface, in: RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12).strokeBorder(active ? Color.highlight.opacity(0.5) : Color.hairline))
    }
}
