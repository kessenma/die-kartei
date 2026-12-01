import Foundation

// Shared with the Android app (DieKarteiCore/core_files.txt). Moved out of StudyStory.swift.

// MARK: - Genre

/// Optional story flavor; each maps to a prompt instruction. E-Mail/Brief doubles as
/// Schreiben-exam format exposure. Raw values are stable identifiers persisted on saved
/// stories — never rename an existing one; only append new cases.
enum StoryGenre: String, CaseIterable, Codable, Identifiable {
    case alltag = "Alltag"
    case dialog = "Dialog"
    case brief = "E-Mail"
    case krimi = "Krimi"
    case maerchen = "Märchen"
    case abenteuer = "Abenteuer"
    case romanze = "Romanze"
    case scifi = "SciFi"
    case comedy = "Comedy"
    case tagebuch = "Tagebuch"
    case fabel = "Fabel"
    /// A short radio news report: with Dialog, the two text types DLI tests listening on
    /// (a conversation and a broadcast). Appended last so stored raw values never shift.
    case nachrichten = "Nachrichten"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .alltag: "Everyday scene"
        case .dialog: "Dialogue"
        case .brief: "E-Mail exchange"
        case .krimi: "Mini mystery"
        case .maerchen: "Fairy tale"
        case .abenteuer: "Adventure"
        case .romanze: "Romance"
        case .scifi: "Sci-fi"
        case .comedy: "Comedy"
        case .tagebuch: "Diary entry"
        case .fabel: "Fable"
        case .nachrichten: "News report"
        }
    }

    /// True for formats where each line/turn is spoken by a named person — these get the
    /// speaker-prefix instruction and drive two-voice playback in listening mode.
    var hasNamedSpeakers: Bool {
        self == .dialog || self == .brief
    }

    var promptInstruction: String {
        switch self {
        case .alltag:
            "Schreibe eine Alltagsgeschichte: eine realistische Szene aus dem täglichen Leben."
        case .dialog:
            "Schreibe die Geschichte überwiegend als Dialog zwischen zwei Personen mit deutschen Vornamen. Beginne JEDE Sprechzeile mit dem Namen der sprechenden Person und einem Doppelpunkt, z. B. „Lena: Hallo, wie geht es dir?“ — genau eine Sprechzeile pro Zeile."
        case .brief:
            "Schreibe die Geschichte als kurzen E-Mail-Wechsel zwischen zwei Personen mit deutschen Vornamen, mit Anrede und Gruß. Beginne JEDE Nachricht mit dem Namen des Absenders und einem Doppelpunkt, z. B. „Kyle: Liebe Marie, …“."
        case .krimi:
            "Schreibe eine kleine Krimi-Geschichte mit einem Rätsel, das sich am Ende auflöst."
        case .maerchen:
            "Schreibe die Geschichte im Stil eines kurzen Märchens."
        case .abenteuer:
            "Schreibe eine spannende Abenteuergeschichte mit einer Reise oder einer mutigen Aufgabe."
        case .romanze:
            "Schreibe eine leichte, warmherzige Liebesgeschichte über zwei Menschen, die sich näherkommen."
        case .scifi:
            "Schreibe eine kurze Science-Fiction-Geschichte in der Zukunft oder im Weltraum, mit einer einfachen, klaren Idee."
        case .comedy:
            "Schreibe eine humorvolle, lustige Geschichte mit einem komischen Missverständnis oder einer witzigen Situation."
        case .tagebuch:
            "Schreibe die Geschichte als persönlichen Tagebucheintrag in der Ich-Form, mit Datum und ehrlichen Gedanken."
        case .fabel:
            "Schreibe eine kurze Fabel mit sprechenden Tieren und einer klaren Moral am Ende."
        case .nachrichten:
            "Schreibe die Geschichte als kurze Radiomeldung: sachlich, in der dritten Person, ohne wörtliche Rede. Sag, wer was wann und wo getan hat, und am Ende, wie es weitergeht."
        }
    }
}
