import Foundation

/// Suggest source frames without reading the movie or asking a model to invent actions.
public enum GuidePlanner {
    private struct Moment {
        let time: Double
        var point: CGPoint?
        var shortcut: String?
        var marked = false
    }

    private static let limit = 40

    public static func steps(for edit: Edit) -> [GuideStep] {
        let spans = edit.kept
        guard !spans.isEmpty, edit.outputDuration.isFinite, edit.outputDuration > 0 else { return [] }
        var moments = (edit.capture?.markers ?? []).map { Moment(time: $0, marked: true) }
        for click in edit.clicks where (0...1).contains(click.x) && (0...1).contains(click.y) {
            moments.append(Moment(time: click.time, point: CGPoint(x: click.x, y: click.y)))
        }
        if edit.style.showShortcuts != false {
            // Accept only the Command combinations produced by the recorder, never arbitrary project text.
            for cue in edit.capture?.shortcuts ?? []
            where cue.end > cue.start && cue.text.wholeMatch(of: #/⌃?⌥?⇧?⌘[A-Z↩]/#) != nil {
                moments.append(Moment(time: cue.start, shortcut: cue.text))
            }
        }

        var actions = [Moment]()
        let visible = moments.filter { span(at: $0.time, in: spans) != nil }
        for action in visible.sorted(by: { $0.time < $1.time }) {
            if let last = actions.last, action.time - last.time < 0.45,
                let range = span(at: action.time, in: spans), last.time >= range.start
            {
                let i = actions.count - 1
                if action.time - last.time < 0.08 {
                    actions[i].point = last.point ?? action.point
                    actions[i].shortcut = last.shortcut ?? action.shortcut
                    actions[i].marked = last.marked || action.marked
                    continue
                }
                if let a = last.point, let b = action.point, hypot(a.x - b.x, a.y - b.y) < 0.02 { continue }
            }
            actions.append(action)
        }
        if actions.isEmpty && edit.style.showCaptions {
            // Each visible part of a caption can seed a step, even when a cut removed its midpoint.
            for cue in edit.captions where cue.start < cue.end {
                var index = spans.lowerIndex { $0.end > cue.start }
                while index < spans.count && spans[index].start < cue.end {
                    let start = max(spans[index].start, cue.start)
                    let end = min(spans[index].end, cue.end)
                    if !cue.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        actions.append(Moment(time: (start + end) / 2))
                    }
                    index += 1
                }
            }
            actions.sort { $0.time < $1.time }
        }
        if actions.isEmpty {
            // Sample imported footage evenly on the edited clock, including speed changes.
            let count = max(1, Int(min(Double(limit), ceil(edit.outputDuration / 8))))
            actions = (0..<count).map { i in
                Moment(time: edit.sourceTime(at: (Double(i) + 0.5) / Double(count) * edit.outputDuration))
            }
        }

        if actions.count > limit {
            let markers = actions.filter(\.marked)
            if markers.count >= limit {
                actions = spread(markers, count: limit)
            } else {
                let others = actions.filter { !$0.marked }
                actions = (markers + spread(others, count: limit - markers.count)).sorted { $0.time < $1.time }
            }
        }
        return actions.compactMap { draft($0, edit: edit, spans: spans) }
    }

    /// The editor supplies a source timestamp. Never move a manually chosen frame across a cut.
    public static func step(at time: Double, in edit: Edit) -> GuideStep? {
        draft(Moment(time: time), edit: edit, spans: edit.kept)
    }

    private static func spread(_ moments: [Moment], count: Int) -> [Moment] {
        guard count > 1 else { return [moments[moments.count / 2]] }
        return (0..<count).map { moments[$0 * (moments.count - 1) / (count - 1)] }
    }

    private static func span(at time: Double, in spans: [TimeSpan]) -> TimeSpan? {
        let i = spans.lowerIndex { $0.end > time }
        guard i < spans.count, spans[i].start <= time else { return nil }
        return spans[i]
    }

    private static func draft(_ moment: Moment, edit: Edit, spans: [TimeSpan]) -> GuideStep? {
        guard let range = span(at: moment.time, in: spans) else { return nil }
        // Capture before mouse-down changes the window or dismisses the menu.
        let time = moment.point == nil ? moment.time : max(range.start, moment.time - 0.06)
        let text: String
        if let shortcut = moment.shortcut {
            text = localizedFormat("Press %@.", shortcut)
        } else if edit.style.showCaptions,
            let cue = edit.captions.first(where: { $0.start <= moment.time && moment.time < $0.end }),
            let words = caption(cue, in: range)
        {
            text = words
        } else if moment.point != nil {
            text = L("Click the highlighted control.")
        } else if moment.marked {
            // A presenter may finish the instruction just before placing the marker.
            // Never borrow narration across a cut or replace a click's control label.
            let recent =
                edit.style.showCaptions
                ? edit.captions.last {
                    $0.start < $0.end && $0.end > range.start && $0.end <= moment.time
                        && moment.time - $0.end <= 2
                } : nil
            text = recent.flatMap { caption($0, in: range) } ?? L("Review the highlighted moment.")
        } else {
            text = L("Follow the example shown here.")
        }
        return GuideStep(time: time, point: moment.point, text: text)
    }

    private static func caption(_ cue: Caption, in span: TimeSpan) -> String? {
        guard !FrameReview.sensitive(cue.text, terms: []) else { return nil }
        let text: String
        if cue.start >= span.start && cue.end <= span.end {
            text = cue.text
        } else {
            // Estimated timing cannot prove that a word next to a cut was kept.
            guard let words = cue.alignedWords else { return nil }
            text = TimedWord.joined(words.filter { $0.start >= span.start && $0.end <= span.end })
        }
        let line = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        guard !line.isEmpty, !FrameReview.sensitive(line, terms: []) else { return nil }
        return String(line.prefix(320))
    }
}
