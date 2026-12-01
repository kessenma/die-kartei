//
//  NomenVerbFixtures.swift
//  german-ai-flashcards
//
//  The golden numbers for the bundled noun + verb pairs and one planted error per rejecting
//  `nv.*` code (each fixture has exactly one thing wrong). `kasus-cli audit-nomenverb` and
//  NomenVerbCheckTests run them: a change to the list that moves a number shows up here, and so
//  does a rule that stops catching its planted error.
//

#if DEBUG
import Foundation

nonisolated enum NomenVerbFixtures {

    struct Golden: Hashable {
        let entries: Int
        let b1: Int
        let b2: Int
        let funktionsverbgefuege: Int
    }

    /// What `Resources/nomen_verb.json` must come out as. Nil until the first list is merged
    /// (`nomen_verb_review.py --merge` prints the row to paste).
    static let golden: Golden? = nil

    /// A good entry every planted error starts from.
    static let good = NomenVerbEntry(
        id: "entscheidung-treffen", noun: "Entscheidung", genus: "die", chunk: "eine Entscheidung",
        verb: "treffen", reflexive: false, object: nil, level: "B1", type: .kollokation,
        english: "to make a decision", traps: ["machen", "nehmen"], alternatives: ["fällen"],
        plainVerb: "entscheiden",
        forms: NomenVerbForms(thirdSingular: "trifft", praeteritum: "traf", partizip: "getroffen", auxiliary: "haben"),
        example: NomenVerbExample(text: "Wir haben eine Entscheidung getroffen.", source: "fixture"),
        attested: 10)

    /// One entry per rejecting code, each wrong in exactly that way.
    static var planted: [(NomenVerbCheckCode, NomenVerbEntry)] {
        func with(_ change: (inout NomenVerbEntry) -> Void) -> NomenVerbEntry {
            var e = good
            change(&e)
            return e
        }
        return [
            (.id, with { $0.id = "Entscheidung treffen" }),
            (.level, with { $0.level = "C1" }),
            (.nounUnknown, with { $0.noun = "schnell" }),
            (.nounGenus, with { $0.genus = "der" }),
            (.chunkNoun, with { $0.chunk = "eine Wahl" }),
            (.verbUnknown, with { $0.verb = "Entscheidung" }),
            (.trapNone, with { $0.traps = [] }),
            (.trapIsAlternative, with { $0.traps = ["machen", "fällen"] }),
            (.object, with { $0.object = NomenVerbObject(prep: "über", case: "gen") }),
            (.forms, with { $0.forms.auxiliary = "werden" }),
            (.exampleMissingNoun, with { $0.example = NomenVerbExample(text: "Wir haben uns getroffen.", source: "fixture") }),
            (.exampleMissingVerbForm, with { $0.example = NomenVerbExample(text: "Die Entscheidung ist gefallen.", source: "fixture") }),
            (.englishEmpty, with { $0.english = " " }),
            (.plainVerbUnknown, with { $0.plainVerb = "Entscheidung" }),
        ]
    }

    /// Two entries with one id, and a list with one level: the composition codes.
    static var plantedComposition: [(NomenVerbCheckCode, [NomenVerbEntry])] {
        var second = good
        second.chunk = "die Entscheidung"
        var b2 = good
        b2.id = "zur-verfuegung-stellen"
        b2.level = "B2"
        b2.verb = "stellen"
        b2.chunk = "zur Verfügung"
        var stellen = (0..<20).map { i -> NomenVerbEntry in
            var e = b2
            e.id = "stellen-\(String(repeating: "x", count: i + 1))"
            e.chunk = "zur Verfügung \(i)"
            return e
        }
        stellen.append(good)
        return [
            (.duplicate, [good, second, b2]),
            (.compositionLevels, [good]),
            (.compositionVerbShare, stellen),
        ]
    }

    /// The planted errors through the gate: one line each, and whether every one was caught.
    static func verifyPlanted(lexicon: some KasusLexicon) -> (lines: [String], allCaught: Bool) {
        var lines: [String] = []
        var ok = true
        let goodResult = NomenVerbCheck.run(good, lexicon: lexicon)
        if !goodResult.passes {
            ok = false
            lines.append("FAIL the good fixture is rejected: \(goodResult.errors.joined(separator: " | "))")
        }
        for (code, entry) in planted {
            let codes = NomenVerbCheck.run(entry, lexicon: lexicon).codes
            let caught = codes.contains(code)
            ok = ok && caught
            lines.append("\(caught ? "ok  " : "MISS") \(code.rawValue)\(caught ? "" : " (got \(codes.map(\.rawValue)))")")
        }
        for (code, entries) in plantedComposition {
            let caught = NomenVerbCheck.composition(entries).contains { $0.code == code }
            ok = ok && caught
            lines.append("\(caught ? "ok  " : "MISS") \(code.rawValue)")
        }
        return (lines, ok)
    }

    static func golden(of entries: [NomenVerbEntry]) -> Golden {
        Golden(entries: entries.count,
               b1: entries.filter { $0.level == "B1" }.count,
               b2: entries.filter { $0.level == "B2" }.count,
               funktionsverbgefuege: entries.filter { $0.type == .funktionsverbgefuege }.count)
    }
}
#endif
