import Foundation
import NaturalLanguage

// Sanity check, not a measurement: can Apple's built-in German contextual embedding
// (NLContextualEmbedding, mean-pooled) find the right German passage for a learner's question,
// asked in German and asked in English? Passages are short rule statements of the kind a
// teacher's slide or the app's own lessons carry.

let passages: [(String, String)] = [
    ("seit", "Mit „seit“ sagt man, wie lange etwas schon dauert. Es steht mit dem Dativ: Ich wohne seit einem Jahr in Berlin."),
    ("vor", "Mit „vor“ sagt man, wann etwas in der Vergangenheit passiert ist: Ich bin vor einem Jahr nach Berlin gekommen."),
    ("weil", "Nach „weil“ steht das Verb am Ende des Satzes: Ich bleibe zu Hause, weil ich krank bin."),
    ("denn", "Nach „denn“ bleibt das Verb auf Position zwei: Ich bleibe zu Hause, denn ich bin krank."),
    ("wechsel", "Wechselpräpositionen: Auf die Frage „Wohin?“ steht der Akkusativ, auf die Frage „Wo?“ der Dativ."),
    ("perfekt-sein", "Verben der Bewegung und der Zustandsänderung bilden das Perfekt mit „sein“: Ich bin gefahren, er ist eingeschlafen."),
    ("trennbar", "Bei trennbaren Verben steht die Vorsilbe am Satzende: Ich stehe um sieben Uhr auf."),
    ("kein", "Nomen ohne Artikel oder mit „ein“ verneint man mit „kein“: Ich habe kein Auto."),
    ("nicht", "Verben, Adjektive und Nomen mit bestimmtem Artikel verneint man mit „nicht“: Ich kaufe das Auto nicht."),
    ("dativ-verben", "Einige Verben haben immer ein Dativobjekt: helfen, danken, gefallen, gehören. Ich helfe dem Mann."),
    ("komparativ", "Den Komparativ bildet man mit -er, und man vergleicht mit „als“: Berlin ist größer als Hamburg."),
    ("modal", "Nach einem Modalverb steht das zweite Verb im Infinitiv am Satzende: Ich muss heute lange arbeiten."),
]

let queries: [(String, String, String)] = [
    ("seit", "de", "Wann benutze ich seit und wann vor?"),
    ("seit", "en", "How do I say how long I have been living somewhere?"),
    ("vor", "en", "How do I say that something happened a year ago?"),
    ("weil", "de", "Wo steht das Verb in einem Satz mit weil?"),
    ("weil", "en", "Where does the verb go after weil?"),
    ("denn", "en", "What is the word order after denn?"),
    ("wechsel", "de", "Wann nehme ich Akkusativ und wann Dativ nach in, auf, an?"),
    ("wechsel", "en", "When do two-way prepositions take the accusative?"),
    ("perfekt-sein", "de", "Welche Verben brauchen sein im Perfekt?"),
    ("perfekt-sein", "en", "Which verbs use sein instead of haben in the past tense?"),
    ("trennbar", "en", "Where does the prefix of a separable verb go?"),
    ("kein", "de", "Wann sage ich kein und wann nicht?"),
    ("kein", "en", "How do I negate a noun that has no article?"),
    ("dativ-verben", "en", "Which verbs always take the dative?"),
    ("komparativ", "en", "How do I compare two things?"),
    ("modal", "en", "Where does the second verb go with müssen or können?"),
]

func cosine(_ a: [Double], _ b: [Double]) -> Double {
    var dot = 0.0, na = 0.0, nb = 0.0
    for i in 0..<min(a.count, b.count) { dot += a[i] * b[i]; na += a[i] * a[i]; nb += b[i] * b[i] }
    return dot / (sqrt(na) * sqrt(nb) + 1e-12)
}

func meanPooled(_ emb: NLContextualEmbedding, _ text: String, language: NLLanguage) -> [Double]? {
    guard let r = try? emb.embeddingResult(for: text, language: language) else { return nil }
    var sum = [Double](repeating: 0, count: emb.dimension)
    var n = 0
    r.enumerateTokenVectors(in: text.startIndex..<text.endIndex) { v, _ in
        for i in 0..<min(v.count, sum.count) { sum[i] += v[i] }
        n += 1
        return true
    }
    guard n > 0 else { return nil }
    return sum.map { $0 / Double(n) }
}

// Baseline with no model at all: shared lowercase word stems (first 5 letters), stop words out.
let stop: Set<String> = ["der", "die", "das", "und", "ich", "man", "mit", "ein", "eine", "the", "a", "do", "i", "how", "to", "of",
                         "in", "ist", "es", "wann", "wo", "when", "where", "does", "what", "is", "that", "say", "go", "which",
                         "nach", "auf", "am", "dem", "den", "einem", "steht", "oder", "or", "an", "after", "with", "use"]
func stems(_ s: String) -> Set<String> {
    Set(s.lowercased().components(separatedBy: CharacterSet.letters.inverted)
        .filter { $0.count > 2 && !stop.contains($0) }.map { String($0.prefix(5)) })
}
func lexical(_ q: String, _ p: String) -> Double {
    let a = stems(q), b = stems(p)
    return Double(a.intersection(b).count) / Double(max(1, a.count))
}

guard let emb = NLContextualEmbedding(language: .german) else { print("no German contextual embedding"); exit(1) }
if !emb.hasAvailableAssets { print("assets not on this Mac"); exit(1) }
try emb.load()
print("model:", emb.modelIdentifier, "dim", emb.dimension, "languages", emb.languages.count, "scripts", emb.scripts.map(\.rawValue))

let pv = passages.map { meanPooled(emb, $0.1, language: .german)! }
var hits: [String: (emb: Int, lex: Int, n: Int)] = ["de": (0, 0, 0), "en": (0, 0, 0)]
for (gold, lang, q) in queries {
    let qv = meanPooled(emb, q, language: lang == "de" ? .german : .english)!
    let ranked = passages.indices.map { (passages[$0].0, cosine(qv, pv[$0])) }.sorted { $0.1 > $1.1 }
    let lexRanked = passages.map { ($0.0, lexical(q, $0.1)) }.sorted { $0.1 > $1.1 }
    let embRank = ranked.firstIndex { $0.0 == gold }! + 1
    let lexTop = lexRanked[0].1 > 0 && lexRanked[0].0 == gold && (lexRanked.count < 2 || lexRanked[1].1 < lexRanked[0].1)
    var h = hits[lang]!
    h.n += 1
    if embRank == 1 { h.emb += 1 }
    if lexTop { h.lex += 1 }
    hits[lang] = h
    print(String(format: "[%@] gold %-12@ emb rank %d (top: %@ %.3f, gold margin over 2nd shown below) lexical %@ · %@",
                 lang, gold as NSString, embRank, ranked[0].0 as NSString, ranked[0].1, lexTop ? "hit" : "miss", q as NSString))
}
for lang in ["de", "en"] {
    let h = hits[lang]!
    print("\(lang) questions: embedding top-1 \(h.emb)/\(h.n) · word-stem overlap top-1 \(h.lex)/\(h.n)")
}
let all = pv.indices.flatMap { i in pv.indices.filter { $0 > i }.map { cosine(pv[i], pv[$0]) } }
print(String(format: "passage-to-passage cosine: min %.3f mean %.3f max %.3f (how much room the space leaves)",
             all.min()!, all.reduce(0, +) / Double(all.count), all.max()!))
