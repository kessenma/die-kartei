//
//  WritingCannedTutor.swift
//  german-ai-flashcards
//
//  DEBUG builds: a stand-in tutor for the Schreiben check, so the whole flow (status, results,
//  apply, hand-off) can be driven where no model runs (the iOS simulator, a fresh emulator). Turned
//  on by the `schreiben.debugCanned` default (a launch argument on iOS). Moved out of
//  WritingCheckRunner.swift unchanged; Foundation only (DieKarteiCore).
//

import Foundation

#if DEBUG
/// Fixture answers for the simulator. Marks every third German sentence as a one-word fix
/// (the first word's last letter swapped), the sixth as unsure, the rest right.
@MainActor
final class WritingCannedTutor: WritingTutor {
    var modelID: String { "debug/canned" }
    static let launchKey = "schreiben.debugCanned"
    static var isRequested: Bool { SharedDefaults.store.bool(forKey: launchKey) }

    func prepare() async -> String? { nil }

    func reply(system: String, user: String, maxTokens: Int) async throws -> String {
        try? await Task.sleep(for: .milliseconds(300))
        if system.hasPrefix(WritingTutorCheck.commentSystem.prefix(30)) {
            return "Clear and well ordered; keep an eye on the Dativ after mit and bei."
        }
        if user.contains("STRUGGLE:") {
            return "STRUGGLE: mixing up dem and den after mit ; dativ\nSTRUGGLE: remembering noun genders ; artikel"
        }
        var out: [String] = []
        for line in user.components(separatedBy: .newlines) {
            guard let dot = line.firstIndex(of: "."), let n = Int(line[line.startIndex..<dot]) else { continue }
            let sentence = line[line.index(after: dot)...].trimmingCharacters(in: .whitespaces)
            switch n % 3 {
            case 0:
                out.append("\(n): unsicher ; - ; not sure about this one ; -")
            case 2:
                var words = sentence.split(separator: " ").map(String.init)
                if words.count >= 3, words[2].count > 2 {
                    words[2] = String(words[2].dropLast()) + (words[2].hasSuffix("e") ? "en" : "e")
                }
                out.append("\(n): falsch ; \(words.joined(separator: " ")) ; ending after the preposition ; dativ")
            default:
                out.append("\(n): richtig ; - ; - ; -")
            }
        }
        return out.joined(separator: "\n")
    }
}
#endif
