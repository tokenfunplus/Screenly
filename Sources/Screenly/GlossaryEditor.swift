import ScreenlyCore
import SwiftUI

struct GlossaryEditor: View {
    @ObservedObject var editor: Editor
    @State private var expanded = false
    @State private var name = ""
    @State private var aliases = ""
    @State private var pronunciation = ""

    private var terms: [GlossaryTerm] { editor.project.glossary ?? [] }

    var body: some View {
        DisclosureGroup(L("Terms and pronunciation"), isExpanded: $expanded) {
            VStack(alignment: .leading, spacing: 10) {
                Text(L("This project uses these spellings for transcription and readings for new Cove narration."))
                    .font(.callout).foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
                ForEach(terms.indices, id: \.self) { i in
                    let term = terms[i]
                    HStack {
                        Button {
                            name = term.name
                            aliases = term.variants.joined(separator: ", ")
                            pronunciation = term.pronunciation
                        } label: {
                            VStack(alignment: .leading) {
                                Text(verbatim: term.name).bold()
                                Text(
                                    verbatim: ([term.variants.joined(separator: ", "), term.pronunciation].filter {
                                        !$0.isEmpty
                                    }).joined(separator: " · ")
                                )
                                .foregroundStyle(Color.muted)
                            }
                        }.buttonStyle(.plain)
                        Spacer()
                        Button {
                            editor.project.glossary?.remove(at: i)
                        } label: {
                            Image(systemName: "trash").accessibilityLabel(L("Remove term"))
                        }.buttonStyle(.plain)
                    }
                }
                TextField(L("Correct spelling"), text: $name)
                TextField(L("Misheard variants, comma separated"), text: $aliases)
                TextField(L("Pronunciation for Cove (optional)"), text: $pronunciation)
                Button(L("Save term")) {
                    let term = GlossaryTerm(
                        name: name,
                        variants: aliases.components(separatedBy: CharacterSet(charactersIn: ",\u{FF0C}\u{3001}")),
                        pronunciation: pronunciation)
                    editor.project.glossary =
                        terms.filter { $0.name.caseInsensitiveCompare(term.name) != .orderedSame } + [term]
                    name = ""
                    aliases = ""
                    pronunciation = ""
                }.disabled(
                    name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || name.count > 100
                        || aliases.count > 500 || pronunciation.count > 160)
                Button(L("Correct existing captions")) {
                    editor.pause()
                    editor.project.correctTranscript()
                }.disabled(terms.isEmpty || editor.edit.captions.isEmpty)
            }.padding(.top, 8)
        }
    }
}
