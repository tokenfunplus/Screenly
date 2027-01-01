import AppKit
import ScreenlyCore
import SwiftUI

extension RenderDelivery {
    static func batch(
        edit: Edit, platforms: Set<DeliveryPlatform>, options: DeliveryOptions,
        directory: URL, subtitles: Bool
    ) -> [RenderDelivery] {
        let file = edit.source.deletingPathExtension().lastPathComponent
        var jobs = [RenderDelivery]()
        for platform in DeliveryPlatform.allCases where platforms.contains(platform) {
            let output = platform.version(of: edit)
            let base = directory.appendingPathComponent(file + " - " + platform.rawValue)
            for ext in subtitles && !output.subtitles.isEmpty ? ["mp4", "srt"] : ["mp4"] {
                jobs.append(
                    RenderDelivery(edit: output, ext: ext, url: base.appendingPathExtension(ext), options: options))
            }
        }
        return jobs
    }
}

struct PlatformDelivery: View {
    @ObservedObject var studio: Studio
    let edit: Edit
    let options: DeliveryOptions
    @State private var selected = Set(DeliveryPlatform.allCases)
    @State private var subtitles = false
    @State private var failed = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(L("Export for platforms")).font(.title2.bold())
            Text(
                L(
                    "Use current MP4 settings. Shorts selects up to 60 seconds around recorded actions. Each batch gets a new folder."
                )
            )
            .foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
            ForEach(DeliveryPlatform.allCases, id: \.self) { platform in
                HStack {
                    Toggle(
                        L(platform.rawValue),
                        isOn: Binding(
                            get: { selected.contains(platform) },
                            set: { on in
                                if on { selected.insert(platform) } else { selected.remove(platform) }
                            }))
                    Spacer()
                    Text(verbatim: platform.aspect.rawValue).foregroundStyle(Color.lavender)
                    Text(clockText(platform.version(of: edit).outputDuration)).monospacedDigit().frame(width: 80)
                }
            }
            Text(L("Tall videos pair the full screen with a close-up when the source is wide."))
                .font(.callout).foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
            if !edit.subtitles.isEmpty { Toggle(L("Include SRT per platform"), isOn: $subtitles) }
            if failed { Text(L("Cannot create export folder. Choose another location.")).foregroundStyle(.orange) }
            HStack {
                Button(L("Cancel")) { dismiss() }.keyboardShortcut(.cancelAction)
                Spacer()
                Button(L("Export selected…")) { chooseFolder() }.keyboardShortcut(.defaultAction).disabled(
                    selected.isEmpty)
            }
        }.padding(24).frame(width: 460).preferredColorScheme(.dark)
    }

    private func chooseFolder() {
        let picker = NSOpenPanel()
        picker.canChooseFiles = false
        picker.canChooseDirectories = true
        picker.canCreateDirectories = true
        guard picker.runModal() == .OK, let root = picker.url else { return }
        let folder = root.appendingPathComponent("Screenly - " + String(UUID().uuidString.prefix(8)), isDirectory: true)
        let jobs = RenderDelivery.batch(
            edit: edit, platforms: selected, options: options, directory: folder, subtitles: subtitles)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
            dismiss()
            studio.deliver(jobs, queued: false)
        } catch { failed = true }
    }
}
