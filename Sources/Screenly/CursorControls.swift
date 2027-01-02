import ScreenlyCore
import SwiftUI

struct CursorControls: View {
    @ObservedObject var editor: Editor
    private func setting<T>(_ key: WritableKeyPath<CursorStyle, T>) -> Binding<T> {
        Binding {
            (editor.project.edit.style.cursor ?? CursorStyle())[keyPath: key]
        } set: { value in
            var settings = editor.project.edit.style.cursor ?? CursorStyle()
            settings[keyPath: key] = value
            editor.project.edit.style.cursor = settings
        }
    }
    var body: some View {
        if editor.edit.capture?.independentCursor == true {
            DisclosureGroup {
                Picker(L("Shape"), selection: setting(\.shape)) {
                    ForEach(CursorStyle.Shape.allCases, id: \.self) { shape in
                        Text(L(shape.rawValue)).tag(shape)
                    }
                }
                Picker(L("Cursor color"), selection: setting(\.color)) {
                    ForEach(PointerColor.allCases, id: \.self) { color in
                        Text(L(color.rawValue)).tag(color)
                    }
                }
                Picker(L("Click animation"), selection: setting(\.feedback)) {
                    ForEach(CursorStyle.Feedback.allCases, id: \.self) { feedback in
                        Text(L(feedback.rawValue)).tag(feedback)
                    }
                }.disabled(!editor.edit.style.showClicks)
                HStack {
                    Text(L("Cursor size"))
                    Slider(value: setting(\.scale), in: 0.5...3, step: 0.1).accessibilityLabel(L("Cursor size"))
                    Text(String(format: "%.1f×", setting(\.scale).wrappedValue)).monospacedDigit()
                }
                HStack {
                    Text(L("Smoothing"))
                    Slider(value: setting(\.smoothing), in: 0...1, step: 0.05).accessibilityLabel(L("Smoothing"))
                }
                Toggle(L("Hide idle cursor"), isOn: setting(\.hideIdle))
                Toggle(L("Magnify under cursor"), isOn: setting(\.magnify))
            } label: {
                Label(L("Cursor layer"), systemImage: "cursorarrow").font(.headline)
            }.disabled(editor.edit.motion.isEmpty)
        }
    }
}
