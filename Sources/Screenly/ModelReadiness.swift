import ScreenlyCore
import SwiftUI

struct ModelReadiness: View {
    @ObservedObject var cove: CoveSession
    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 7) {
            row("Writing", true, cove.chatModels.count)
            row("Transcription", cove.transcriptionGranted, cove.speechModels.count)
            row("Narration", cove.voiceGranted, cove.voices.count)
            row("Vision", cove.visionGranted, cove.vision.count)
            row("Word timing", cove.timingGranted, cove.timing.count)
            row("Image generation", cove.imageGranted, cove.images.count)
        }.padding(14).frame(maxWidth: .infinity, alignment: .leading).background(
            Color.card, in: .rect(cornerRadius: 10))
    }

    private func row(_ key: String, _ granted: Bool, _ count: Int) -> some View {
        GridRow {
            Image(systemName: count > 0 ? "checkmark.circle.fill" : granted ? "arrow.down.circle" : "lock.circle")
                .foregroundStyle(count > 0 ? Color.lavender : Color.muted)
            Text(L(key))
            Text(
                count > 0
                    ? localizedFormat("%d available", count)
                    : L(granted ? "Install in Cove" : "Check pairing permissions")
            )
            .font(.callout).foregroundStyle(Color.muted)
        }
    }
}
