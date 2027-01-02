import CoreText
import Foundation
import ImageIO

/// A portable SVG document with embedded protected PNGs. Each full frame is written
/// immediately to avoid keeping a second copy of a long recording in memory.
enum GuideDemo {
    private static func xml(_ text: String) -> String {
        let valid = text.unicodeScalars.filter { scalar in
            switch scalar.value {
            case 9, 10, 13, 0x20...0xD7FF, 0xE000...0xFFFD, 0x10000...0x10FFFF: true
            default: false
            }
        }
        return String(valid).replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;").replacingOccurrences(of: "'", with: "&apos;")
    }

    /// Line breaks work without foreignObject, browser fonts or external stylesheets.
    static func lines(_ value: String, size: CGFloat, width: CGFloat) -> [String] {
        let copy = value.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        let font = CTFontCreateWithName("HelveticaNeue" as CFString, size, nil)
        let attributed = NSAttributedString(string: copy, attributes: [.init(kCTFontAttributeName as String): font])
        let setter = CTTypesetterCreateWithAttributedString(attributed)
        var answer = [String]()
        var offset = 0
        while offset < attributed.length {
            let count = max(1, CTTypesetterSuggestLineBreak(setter, offset, width))
            answer.append((copy as NSString).substring(with: NSRange(location: offset, length: count)))
            offset += count
        }
        return answer
    }

    static func render(
        _ guide: StepGuide, edit: Edit, terms: [String], file: URL, progress: @escaping @Sendable (Double) -> Void
    ) async throws {
        let language = guide.language.flatMap(InterfaceLanguage.init(rawValue:)) ?? .current
        let rows = guide.steps
        let frames = GuideFrames(edit: edit, edge: 1440, terms: terms)
        let title = lines(guide.title, size: 27, width: 800)
        let instructions = rows.map { lines($0.text, size: 23, width: 1000) }
        let heading = title.enumerated().map { i, line in
            "<text x=\"38\" y=\"\(49 + i * 32)\" font-size=\"27\" font-weight=\"600\">\(xml(line))</text>"
        }.joined()
        let top = 84 + 32 * max(0, title.count - 1)
        let bottom = top + 635
        let height = bottom + 140 + 30 * max(1, instructions.map(\.count).max() ?? 0)
        func control(_ action: String, _ label: String, x: Int, width: Int) -> String {
            """
            <g id="\(action)" role="button" tabindex="0" transform="translate(\(x) \(height - 72))">
              <rect class="button" width="\(width)" height="46" rx="12"/>
              <text x="\(width / 2)" y="30" text-anchor="middle">\(xml(language.string(label)))</text>
            </g>
            """
        }
        let opening = """
            <svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink"
                 viewBox="0 0 1200 \(height)" width="100%" height="100%" xml:lang="\(xml(language.resolved))" data-pause="\(xml(language.string("Pause")))">
            <title>\(xml(guide.title))</title>
            <style>
            text { fill:#f7f6ff; font-family:system-ui,sans-serif }
            g[role=button] { cursor:pointer; font-size:19px; user-select:none }
            g[role=button] text { pointer-events:none }
            .button { fill:#383548 }
            .hot { fill:#151520; fill-opacity:.1; stroke:#7bfada; stroke-width:4 }
            g[role=button]:hover rect, g[role=button]:focus rect { fill:#684fd3; stroke:#fff; stroke-width:3 }
            g[aria-disabled=true] { opacity:.4; cursor:default }
            #play[aria-pressed=true] rect { fill:#684fd3 }
            </style>
            <rect width="1200" height="\(height)" fill="#18181e" rx="26"/>
            \(heading)
            <rect x="38" y="\(top - 13)" width="1124" height="4" rx="2" fill="#3c394e"/>
            <rect x="38" y="\(top)" width="1124" height="635" rx="15" fill="#0e0e12"/>
            \(control("back", "Previous step", x: 38, width: 194))
            \(control("next", "Next step", x: 244, width: 194))
            \(control("play", "Auto-play", x: 774, width: 188))
            \(control("restart", "Restart", x: 974, width: 188))
            """
        try Data(opening.utf8).write(to: file, options: .withoutOverwriting)
        let handle = try FileHandle(forWritingTo: file)
        defer { try? handle.close() }
        try handle.seekToEnd()
        let positions = Dictionary(uniqueKeysWithValues: rows.enumerated().map { ($0.element.id, $0.offset) })
        for (index, step) in rows.enumerated() {
            try Task.checkCancellation()
            let png = try await frames.png(for: step, stepNumber: index + 1, branded: guide.useBrand == true)
            try autoreleasepool {
                guard let source = CGImageSourceCreateWithData(png as CFData, nil),
                    let info = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
                    let width = info[kCGImagePropertyPixelWidth] as? CGFloat,
                    let imageHeight = info[kCGImagePropertyPixelHeight] as? CGFloat,
                    width > 0, imageHeight > 0
                else { throw CocoaError(.fileReadCorruptFile) }
                let factor = min(1124 / width, 635 / imageHeight)
                let w = width * factor
                let h = imageHeight * factor
                let x = (1200 - w) / 2
                let y = CGFloat(top) + (635 - h) / 2
                let heading = String(format: language.string("Step %d"), index + 1)
                let hidden = index == 0 ? "inline" : "none"
                let caption = instructions[index].enumerated().map { line, text in
                    "<text x=\"38\" y=\"\(bottom + 48 + line * 30)\" font-size=\"23\">\(xml(text))</text>"
                }.joined()
                let prefix = """
                    <g class="slide" display="\(hidden)" aria-label="\(xml(heading))">
                    <text x="1162" y="49" font-size="20" text-anchor="end">\(xml(heading)) / \(rows.count)</text>
                    <rect x="38" y="\(top - 13)" width="\(1124 * (index + 1) / rows.count)" height="4" rx="2" fill="#a998ff"/>
                    \(caption)
                    <image x="\(x)" y="\(y)" width="\(w)" height="\(h)" xlink:href="data:image/png;base64,
                    """
                try handle.write(contentsOf: Data(prefix.utf8))
                try handle.write(contentsOf: png.base64EncodedData())
                try handle.write(contentsOf: Data("\"/>".utf8))
                for link in step.targets(in: rows) {
                    guard let target = positions[link.destination] else { continue }
                    let point = step.displayPoint(link.point)
                    let cx = min(1126, max(74, x + w * point.x))
                    let cy = min(CGFloat(bottom - 30), max(CGFloat(top + 30), y + h * point.y))
                    let label = String(format: language.string("Step %d"), target + 1)
                    let hot = """
                        <g role="button" tabindex="0" data-target="\(target)" transform="translate(\(cx) \(cy))" aria-label="\(xml(label))">
                         <title>\(xml(label))</title>
                         <rect class="hot" x="-33" y="-27" width="66" height="54" rx="16"/>
                         <circle cx="26" cy="-20" r="15" fill="#5140bb"/>
                         <text x="26" y="-15" font-size="16" text-anchor="middle">\(target+1)</text>
                        </g>
                        """
                    try handle.write(contentsOf: Data(hot.utf8))
                }
                try handle.write(contentsOf: Data("</g>".utf8))
            }
            progress(Double(index + 1) / Double(rows.count + 1))
        }
        try handle.write(contentsOf: Data(controls.utf8))
    }

    // The executable section is constant. No captured or model-generated text enters the script.
    static let controls = """
        <script><![CDATA[
        (() => {
          const slides = Array.from(document.querySelectorAll('.slide'));
          const back = document.getElementById('back');
          const next = document.getElementById('next');
          const play = document.getElementById('play');
          const playLabel = play.querySelector('text');
          const playText = playLabel.textContent;
          let i = 0, timer, trail = [];
          function stop() {
            clearInterval(timer);
            timer = null;
            play.setAttribute('aria-pressed','false');
            playLabel.textContent = playText;
          }
          function show(to) {
            slides[i].setAttribute('display','none');
            i = to;
            slides[i].setAttribute('display','inline');
            back.setAttribute('aria-disabled', String(!trail.length));
            next.setAttribute('aria-disabled', String(i === slides.length - 1));
            if (i === slides.length - 1) stop();
          }
          function jump(to) {
            if (to >= 0 && to < slides.length && to !== i) {
              trail.push(i);
              show(to);
            }
          }
          function activate(node) {
            const wasPlaying = Boolean(timer);
            stop();
            if (node === back && trail.length) show(trail.pop());
            if (node === next) jump(i+1);
            if (node.id === 'restart') { trail = []; show(0); }
            if (node.hasAttribute('data-target')) { jump(Number(node.getAttribute('data-target'))); next.focus(); }
            if (node === play && !wasPlaying && slides.length > 1) {
              if (i === slides.length - 1) { trail = []; show(0); }
              play.setAttribute('aria-pressed','true');
              playLabel.textContent = document.documentElement.getAttribute('data-pause');
              timer = setInterval(() => jump(i+1), 5000);
            }
          }
          document.querySelectorAll('g[role=button]').forEach(node => {
            node.addEventListener('click', () => activate(node));
            node.addEventListener('keydown', event => {
              if (event.key === 'Enter' || event.key === ' ') { event.preventDefault(); activate(node); }
            });
          });
          document.addEventListener('keydown', event => {
            if (event.key === 'ArrowRight') activate(next);
            if (event.key === 'ArrowLeft') activate(back);
          });
          stop(); show(0);
        })();
        ]]></script>
        </svg>
        """
}
