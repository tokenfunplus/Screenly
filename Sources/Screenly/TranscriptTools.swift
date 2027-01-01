import ScreenlyCore
import SwiftUI

struct TranscriptTools: View {
    @ObservedObject var editor: Editor
    @State private var search = ""
    @State private var replacement = ""
    @State private var openLine: Int?
    private var cues: [Caption] { editor.project.edit.captions }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(L("Edit transcript"), systemImage: "text.cursor").font(.headline)
            if cues.isEmpty {
                Text(L("Generate captions before editing the transcript."))
                    .foregroundStyle(Color.muted)
                Button(L("Go to Captions")) { editor.tab = 1 }.buttonStyle(CapsuleButton())
            } else {
                Text(
                    L(
                        "Select a word to adjust its timing. Cut removes both video and audio. Review the result before export."
                    )
                )
                .foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
                TextField(L("Search transcript"), text: $search).textFieldStyle(.roundedBorder)
                let matches = cues.indices.filter {
                    search.isEmpty || cues[$0].text.localizedCaseInsensitiveContains(search)
                }
                if matches.isEmpty {
                    Text(L("No matches")).foregroundStyle(Color.muted)
                }
                if !search.isEmpty && !matches.isEmpty {
                    TextField(L("Replacement"), text: $replacement)
                    Button(L("Correct all matches")) {
                        var project = editor.project
                        project.correctMatches(search, with: replacement)
                        editor.project = project
                        search = ""
                        replacement = ""
                    }.disabled(replacement.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                LazyVStack(alignment: .leading, spacing: 10) {
                    ForEach(matches, id: \.self) { index in
                        if cues.indices.contains(index) {
                            let cue = cues[index]
                            let expanded = (openLine ?? matches.first) == index
                            VStack(alignment: .leading, spacing: 8) {
                                Button {
                                    openLine = index
                                    editor.pause()
                                    editor.seek(editor.edit.outputTime(at: cue.start))
                                } label: {
                                    HStack {
                                        Text(clockText(cue.start)).foregroundStyle(Color.lavender)
                                            .monospacedDigit()
                                        if editor.edit.outputTime(at: cue.end) <= editor.edit.outputTime(at: cue.start)
                                        {
                                            Image(systemName: "scissors")
                                        }
                                        Spacer()
                                        Image(systemName: expanded ? "chevron.down" : "chevron.right")
                                    }
                                    .contentShape(Rectangle())
                                }.buttonStyle(.plain)
                                if expanded {
                                    WordEditor(editor: editor, line: index, cue: cue)
                                        .id(index)
                                    if editor.project.canJoinCaption(at: index) {
                                        Button(L("Join next caption")) {
                                            editor.pause()
                                            editor.project.joinCaption(at: index)
                                        }.buttonStyle(CapsuleButton())
                                    }
                                } else {
                                    Button {
                                        openLine = index
                                        editor.pause()
                                        editor.seek(editor.edit.outputTime(at: cue.start))
                                    } label: {
                                        Text(verbatim: cue.text)
                                            .lineLimit(3).multilineTextAlignment(.leading)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                    }.buttonStyle(.plain)
                                }
                            }
                            .padding(12)
                            .background(Color.card, in: .rect(cornerRadius: 10))
                        }
                    }
                }
            }
        }
        .onChange(of: search) { _, _ in openLine = nil }
        .onChange(of: editor.file) { _, _ in
            openLine = nil
            search = ""
        }
    }
}

private struct WordEditor: View {
    @ObservedObject var editor: Editor
    let line: Int
    let cue: Caption
    @State private var selected: Int?
    @State private var correction = ""
    @State private var words = [TimedWord]()
    @State private var estimated = true

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if estimated {
                Text(L("Estimated word boundaries. Adjust them before cutting."))
                    .font(.caption).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
            }
            WordWrap {
                ForEach(words.indices, id: \.self) { index in
                    let word = words[index]
                    let removed = editor.project.isRemoved(word)
                    Button {
                        selected = index
                        correction = word.text.trimmingCharacters(in: .whitespacesAndNewlines)
                        select(word)
                    } label: {
                        Text(verbatim: word.text.trimmingCharacters(in: .whitespacesAndNewlines))
                            .strikethrough(removed)
                            .foregroundStyle(removed ? Color.record : .white)
                            .lineLimit(2)
                            .padding(.horizontal, 6).padding(.vertical, 4)
                            .background(
                                index == selected ? Color.highlight : Color.white.opacity(0.09),
                                in: .rect(cornerRadius: 5))
                    }.buttonStyle(.plain)
                }
            }
            if let selected, words.indices.contains(selected) {
                let word = words[selected]
                let removed = editor.project.isRemoved(word)
                let span = TimeSpan(start: word.start, end: word.end)
                HStack {
                    TextField(L("Correction"), text: $correction)
                        .textFieldStyle(.roundedBorder)
                        .onSubmit { applyCorrection(selected) }
                    Button(L("Apply")) { applyCorrection(selected) }
                        .disabled(correction.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                HStack {
                    adjust(start: true, value: word.start, word: word, at: selected)
                    Spacer()
                    adjust(start: false, value: word.end, word: word, at: selected)
                }.disabled(removed)
                HStack(spacing: 8) {
                    Button(removed ? L("Restore word") : L("Cut word")) {
                        if removed { editor.project.restoreRange(span) } else { editor.deleteRange(span) }
                    }.buttonStyle(CapsuleButton(fill: removed ? .highlight : .record))
                    if selected + 1 < words.count {
                        Button(L("Split line")) {
                            editor.project.splitCaption(at: line, after: selected)
                            self.selected = nil
                        }.buttonStyle(CapsuleButton())
                    }
                }
            }
        }
        .onChange(of: cue, initial: true) { old, next in
            let aligned = next.alignedWords
            estimated = aligned == nil
            words = aligned ?? TimedWord.estimate(next)
            if old.text != next.text { selected = nil }
        }
    }

    private func adjust(start: Bool, value: Double, word: TimedWord, at index: Int) -> some View {
        Stepper {
            Text(String(format: "%.2f s", value)).monospacedDigit().font(.caption)
        } onIncrement: {
            move(start, by: 0.02, word: word, at: index)
        } onDecrement: {
            move(start, by: -0.02, word: word, at: index)
        }
        .fixedSize()
        .accessibilityLabel(start ? L("Word start") : L("Word end"))
    }

    private func applyCorrection(_ index: Int) {
        editor.project.correctWord(in: line, index: index, text: correction)
    }

    private func select(_ word: TimedWord) {
        editor.pause()
        editor.selection = .init(start: word.start, end: word.end)
        editor.seek(editor.edit.outputTime(at: word.start))
    }

    private func move(_ start: Bool, by delta: Double, word: TimedWord, at index: Int) {
        editor.project.retimeWord(
            in: line, index: index, start: word.start + (start ? delta : 0),
            end: word.end + (start ? 0 : delta))
        if editor.project.edit.captions.indices.contains(line) {
            let updated = editor.project.edit.captions[line].timedWords
            if updated.indices.contains(index) { select(updated[index]) }
        }
    }
}

/// Wrap selectable words at their natural width, including CJK tokens.
private struct WordWrap: Layout {
    private func positions(_ subviews: Subviews, width: CGFloat) -> ([CGRect], CGFloat) {
        var rectangles = [CGRect]()
        var x: CGFloat = 0
        var y: CGFloat = 0
        var bottom: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.init(width: width, height: nil))
            if x > 0 && x + size.width > width {
                y = bottom + 4
                x = 0
            }
            rectangles.append(CGRect(x: x, y: y, width: min(size.width, width), height: size.height))
            x += size.width + 4
            bottom = max(bottom, y + size.height)
        }
        return (rectangles, bottom)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? 250
        return CGSize(width: width, height: positions(subviews, width: width).1)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let frames = positions(subviews, width: bounds.width).0
        for (view, frame) in zip(subviews, frames) {
            view.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                anchor: .topLeading, proposal: .init(frame.size))
        }
    }
}
