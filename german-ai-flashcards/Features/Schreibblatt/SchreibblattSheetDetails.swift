//
//  SchreibblattSheetDetails.swift
//  german-ai-flashcards
//
//  A sheet on a phone (and on the Mac): what the sheet is, Fertig, and the ways on once it is
//  done. The iPad writes on the sheet itself (`SchreibblattSheetView`); a phone has no page to
//  write on, so the sheet is shared as a PDF and written on paper, and this is the screen.
//  Shared with Android, whose sheet screen is this list too. The footer under the sheet's
//  numbers differs per platform (`shareFooter`, `SchreibblattSheetDetails+Platform.swift`).
//

import SwiftUI

struct SchreibblattSheetDetails: View {
    let sheet: any SchreibblattSheetFacts
    /// "Teil 4 von 5" when there is a part to write after this finished one.
    let nextPartLabel: String?
    /// Finished, with no part left to write.
    let setIsDone: Bool
    /// The words still have flashcards, and there is a player to show them in.
    let canPractice: Bool
    let onFinish: () -> Void
    let onOpenNext: () -> Void
    let onCelebrate: () -> Void
    let onPractice: () -> Void
    let onReopen: () -> Void
    let onWriteAgain: () -> Void

    var body: some View {
        let layout = sheet.layout
        List {
            Section {
                LabeledContent("Wörter", value: "\(layout.wordCount)")
                LabeledContent("Wiederholungen", value: "\(sheet.repetitions)")
                LabeledContent("Seiten", value: sheet.canExport ? "\(layout.pageCount)"
                               : sheet.format.arrangement.isSingle ? "Einzeln" : "Endlos")
                LabeledContent("Format", value: sheet.format.title)
                if sheet.isPart {
                    LabeledContent("Teil", value: "\(sheet.partIndex + 1) von \(sheet.partCount)")
                }
            } header: {
                Text("Das Blatt").themedSectionHeader()
            } footer: {
                Text(Self.shareFooter(canExport: sheet.canExport, isSingle: sheet.format.arrangement.isSingle))
            }
            .themedListRow()

            Section {
                if let finishedAt = sheet.finishedAt {
                    Label("Fertig · \(finishedAt.formatted(.dateTime.day().month(.abbreviated)))",
                          decorativeSystemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                    if let nextPartLabel {
                        Button(action: onOpenNext) {
                            Label("Weiter: \(nextPartLabel)", decorativeSystemImage: "arrow.right.circle.fill")
                        }
                    } else if setIsDone {
                        Button(action: onCelebrate) {
                            Label("Abschließen · Finish", decorativeSystemImage: "flag.checkered")
                        }
                    }
                    if canPractice {
                        Button(action: onPractice) {
                            Label(sheet.isPart ? "Karten üben…" : "Karten üben", decorativeSystemImage: "rectangle.on.rectangle.angled")
                        }
                    }
                    Button("Wieder öffnen", action: onReopen)
                    Button("Nochmal schreiben", action: onWriteAgain)
                } else {
                    Button(action: onFinish) {
                        Label("Fertig", decorativeSystemImage: "checkmark.circle")
                    }
                }
            } footer: {
                Text(sheet.isFinished
                     ? (canPractice
                        ? "Done. Practice these words as flashcards, open the sheet again to keep writing, or start a blank copy to do the drill again."
                        : "Done. Open it again to keep writing, or start a blank copy to do the drill again.")
                     : "Written it out on paper? Mark it done so your list shows it.")
            }
            .themedListRow()

            Section {
                ForEach(sheet.words) { word in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(word.german).font(.body.weight(.medium))
                        Text(word.english).font(.caption).foregroundStyle(.secondary)
                    }
                }
            } header: {
                Text("Vorlage").themedSectionHeader()
            }
            .themedListRow()
        }
        .themedListScreen()
    }
}
