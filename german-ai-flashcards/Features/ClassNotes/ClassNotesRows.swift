//
//  ClassNotesRows.swift
//  german-ai-flashcards
//
//  The Deutschkurs list rows and the help sheet, shared with Android: a course, an entry, a
//  handout, the text of an open homework item. They read `ClassCourseFacts` / `ClassEntryFacts` /
//  `ClassMaterialFacts`, which the SwiftData models and Android's course records both adopt; the
//  counts that need a fetch come in from the screen (iOS's convenience inits are in
//  ClassNotesRows+Platform.swift).
//

import SwiftUI

/// One course: its kind, who teaches it or what it is for, and how much it has produced.
struct ClassCourseRow: View {
    let course: any ClassCourseFacts
    var entryCount: Int
    var openHomeworkCount: Int
    /// Cards in the course's own deck (none shown at 0).
    var deckCardCount: Int = 0

    @Environment(\.appTheme) var appTheme

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: course.kind.systemImage)
                .font(.title3)
                .foregroundStyle(ClassNotesTile.tint)
                .frame(width: 32, height: 32)
                .background(ClassNotesTile.tint.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: appTheme.innerRadius(8)))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(course.courseName)
                    .font(.body)
                    .lineLimit(1)
                Text(course.subtitleLine)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                HStack(spacing: 8) {
                    Text("\(entryCount) \(entryCount == 1 ? "entry" : "entries")")
                    if openHomeworkCount > 0 {
                        Label("\(openHomeworkCount)", decorativeSystemImage: "checklist")
                            .labelStyle(.titleAndIcon)
                    }
                    if deckCardCount > 0 {
                        Label("\(deckCardCount)", decorativeSystemImage: "rectangle.stack.fill")
                            .labelStyle(.titleAndIcon)
                    }
                    if let week = course.currentWeekLabel {
                        Text(week)
                    }
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(.vertical, 2)
    }
}

/// One entry in a list: the day, its title, and what it holds, as small pills.
struct ClassEntryRow: View {
    let entry: any ClassEntryFacts
    /// `displayTitle`: the title, else "Woche N", else the date.
    var title: String
    /// The course's name, on lists that mix courses.
    var courseName: String? = nil
    var materialCount: Int = 0

    @Environment(\.appTheme) var appTheme

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(.body)
                    .lineLimit(1)
                Spacer()
                Text(entry.dateLine)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if let courseName {
                Text(courseName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            let parts = entry.summaryParts(materialCount: materialCount)
            if !parts.isEmpty {
                WrapLayout(spacing: 6) {
                    ForEach(parts, id: \.self) { part in
                        Text(part)
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(part == "Hausaufgabe" ? ClassNotesTile.tint : .secondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(ThemeSystemColor.tertiaryFill, in: appTheme.pillShape)
                    }
                }
            }
        }
        .padding(.vertical, 2)
    }
}

/// One handout in a list: where it came from, what it's called, how long it is.
struct ClassMaterialRow: View {
    let material: any ClassMaterialFacts
    /// On the all-handouts list: the entry's day ("Mo., 21. Sept.") in place of the added date,
    /// after its course's name.
    var entryDateLine: String? = nil
    var courseName: String? = nil
    /// The vocab deck this handout is read with, shown as a line under the title.
    var pairedDeckName: String? = nil

    @Environment(\.appTheme) var appTheme

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: material.sourceKind.systemImage)
                .font(.title3)
                .foregroundStyle(.tint)
                .frame(width: 32, height: 32)
                .background(Color.accentColor.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: appTheme.innerRadius(8)))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(material.title)
                    .font(.body)
                    .lineLimit(1)
                if let pairedDeckName {
                    Label(pairedDeckName, decorativeSystemImage: "rectangle.stack")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                HStack(spacing: 8) {
                    if let entryDateLine {
                        if let courseName { Text(courseName) }
                        Text(entryDateLine)
                    } else {
                        Text(material.createdAt.formatted(date: .abbreviated, time: .omitted))
                    }
                    Text("\(material.wordCount) Wörter")
                    let lookups = material.lookups.count
                    if lookups > 0 {
                        Label("\(lookups)", decorativeSystemImage: "character.book.closed.fill")
                            .labelStyle(.titleAndIcon)
                    }
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(.vertical, 2)
    }
}

/// An open homework item's text: the assignment, and when it's due or which class set it.
struct ClassHomeworkDetails: View {
    let entry: any ClassEntryFacts
    /// The course's name, on lists that mix courses.
    var courseName: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(entry.homework.trimmingCharacters(in: .whitespacesAndNewlines))
                .font(.body)
                .foregroundStyle(.primary)
                .multilineTextAlignment(.leading)
                .lineLimit(3)
            HStack(spacing: 6) {
                if let courseName {
                    Text(courseName)
                }
                if let due = entry.homeworkDue {
                    Text("Due \(due.formatted(date: .abbreviated, time: .omitted))")
                        .foregroundStyle(entry.homeworkIsOverdue ? .red : .secondary)
                } else {
                    Text("From \(entry.dateLine)")
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }
}

// MARK: - Help

struct ClassNotesHelpSheet: View {
    @Environment(\.dismiss) var dismiss
    @Environment(\.appTheme) var appTheme

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("A companion to a class you take elsewhere: a university course, a private tutor, an evening class. The app keeps what the class produced, so the words and grammar you meet in class are the ones you practise here.")
                        .font(.body)
                    point("person.3.fill", BilingualLabel.text("Kurse · Courses"),
                          "One per class you attend. A semester course with dates labels its entries by week; a tutor is a string of sessions with a goal.")
                    point("square.and.pencil", BilingualLabel.text("Einträge · Entries"),
                          "One per class: the grammar covered, the topics, the new words, your notes, and the homework. Homework stays on the front page until you tick it off.")
                    point("doc.text.viewfinder", "Handouts", Self.handoutsHelp)
                    point("rectangle.stack.fill", BilingualLabel.text("Kursdeck · Class deck"),
                          "Each course builds one flashcard deck from the words you log and save. Study it here or under Library ▸ Decks.")
                }
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background {
                if appTheme != .klar { ThemedBackground().ignoresSafeArea() }
            }
            .navigationTitle("How it works")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func point(_ symbol: String, _ title: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(ClassNotesTile.tint)
                .frame(width: 28)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.subheadline.weight(.semibold))
                Text(text).font(.subheadline).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
