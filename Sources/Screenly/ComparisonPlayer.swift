import AVKit
import ScreenlyCore
import SwiftUI

struct ComparisonPlayer: View {
    let pair: CutComparison
    @Environment(\.dismiss) private var dismiss
    @State private var after = false
    @State private var player = AVPlayer()
    @State private var loading = false
    @State private var failed = false

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                Text(L("Compare this cut")).font(.title2.bold())
                Spacer()
                Button(L("Done")) { dismiss() }.keyboardShortcut(.cancelAction)
            }
            Picker(L("Compare this cut"), selection: $after) {
                Text(L("Before cut") + " · " + clockText(pair.before.outputDuration)).tag(false)
                Text(L("After cut") + " · " + clockText(pair.after.outputDuration)).tag(true)
            }.pickerStyle(.segmented).labelsHidden()
            VideoPlayer(player: player).frame(width: 600, height: 338)
                .overlay {
                    if loading { ProgressView() }
                    if failed { Text(L("Preview failed. Try another movie.")) }
                }
            Button(L("Replay")) {
                player.seek(to: .zero)
                player.play()
            }.disabled(loading || failed)
        }.padding(22).preferredColorScheme(.dark)
            .task(id: after) {
                player.pause()
                player.replaceCurrentItem(with: nil)
                loading = true
                failed = false
                do {
                    let item = try await Renderer.playerItem(for: after ? pair.after : pair.before)
                    try Task.checkCancellation()
                    player.replaceCurrentItem(with: item)
                    player.play()
                } catch {
                    guard !Task.isCancelled else { return }
                    failed = true
                }
                loading = false
            }
            .onDisappear {
                player.pause()
                player.replaceCurrentItem(with: nil)
            }
    }
}
