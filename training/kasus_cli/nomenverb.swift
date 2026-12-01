//
//  nomenverb.swift
//  kasus-cli
//
//  `audit-nomenverb [file] [--golden]`: the noun + verb pairs through the app's own gate
//  (NomenVerbCheck), entry by entry and as a list, plus the planted errors. Without a file it
//  reads the bundled Resources/nomen_verb.json. `--golden` prints the NomenVerbFixtures.golden
//  row to paste. docs/NOMEN_VERB.md ▸ The pipeline.
//

import Foundation

func auditNomenVerb(_ args: [String] = []) {
    let lexicon = AppKasusLexicon()
    let planted = NomenVerbFixtures.verifyPlanted(lexicon: lexicon)
    for line in planted.lines where !line.hasPrefix("ok") { print(line) }
    print("planted errors: \(planted.allCaught ? "all caught" : "NOT all caught")")

    let url = args.first(where: { !$0.hasPrefix("--") }).map { URL(fileURLWithPath: $0) }
        ?? Bundle.main.url(forResource: "nomen_verb", withExtension: "json")
    guard let url, let data = try? Data(contentsOf: url) else {
        print("audit-nomenverb: no list to audit (pass a file, or merge one into Resources/nomen_verb.json)")
        exit(planted.allCaught ? 0 : 1)
    }
    let file: NomenVerbFile
    do { file = try JSONDecoder().decode(NomenVerbFile.self, from: data) } catch {
        fail("\(url.lastPathComponent) doesn't decode: \(error)")
    }
    var failed = 0
    for entry in file.entries {
        let result = NomenVerbCheck.run(entry, lexicon: lexicon)
        if !result.passes {
            failed += 1
            print("FAIL \(entry.id): \(result.errors.joined(separator: " | "))")
        }
        for warning in result.warnings { warn("  warning \(entry.id): \(warning)") }
    }
    let composition = NomenVerbCheck.composition(file.entries)
    for problem in composition { print("FAIL composition: \(problem.line)") }
    if args.contains("--golden") {
        let g = NomenVerbFixtures.golden(of: file.entries)
        print("    static let golden: Golden? = Golden(entries: \(g.entries), b1: \(g.b1), b2: \(g.b2), funktionsverbgefuege: \(g.funktionsverbgefuege))")
    }
    print("audit-nomenverb: \(file.entries.count - failed)/\(file.entries.count) pass · composition \(composition.isEmpty ? "OK" : "\(composition.count) problem(s)")")
    if failed > 0 || !composition.isEmpty || !planted.allCaught { exit(1) }
}
