import Foundation
import NaturalLanguage
import Speech

// 1. Embeddings
let w = NLEmbedding.wordEmbedding(for: .german)
print("wordEmbedding de:", w != nil, w?.dimension ?? 0, "vocab", w?.vocabularySize ?? 0)
let s = NLEmbedding.sentenceEmbedding(for: .german)
print("sentenceEmbedding de:", s != nil, s?.dimension ?? 0)
if let w {
  for word in ["Wohnung", "Montag", "links", "Bewerbung", "kaufen"] {
    let n = w.neighbors(for: word.lowercased(), maximumCount: 6).map { "\($0.0)(\(String(format: "%.2f", $0.1)))" }
    print(" ", word, "→", n.joined(separator: ", "))
  }
}
if let s {
  func d(_ a: String, _ b: String) -> String { String(format: "%.3f", s.distance(between: a, and: b, distanceType: .cosine)) }
  print("  sent dist same-meaning:", d("Der Zug hat Verspätung.", "Die Bahn kommt zu spät."))
  print("  sent dist unrelated   :", d("Der Zug hat Verspätung.", "Ich esse gern Käse."))
  print("  sent dist wrong detail:", d("Anna kauft ein Fahrrad für ihren Bruder.", "Anna verkauft das Fahrrad von ihrem Bruder."))
}
let ctx = NLContextualEmbedding(language: .german)
print("contextualEmbedding de:", ctx != nil, ctx?.dimension ?? 0, "assets:", ctx?.hasAvailableAssets ?? false, ctx?.modelIdentifier ?? "")

// 2. Tagger schemes for German
print("tagSchemes de word:", NLTagger.availableTagSchemes(for: .word, language: .german).map(\.rawValue))

// 3. Speech
if #available(macOS 26.0, *) {
  let sem = DispatchSemaphore(value: 0)
  Task {
    let sup = await SpeechTranscriber.supportedLocales.map { $0.identifier(.bcp47) }.sorted()
    print("SpeechTranscriber supported:", sup.count, "de:", sup.filter { $0.hasPrefix("de") })
    let inst = await SpeechTranscriber.installedLocales.map { $0.identifier(.bcp47) }.sorted()
    print("SpeechTranscriber installed de:", inst.filter { $0.hasPrefix("de") })
    let dsup = await DictationTranscriber.supportedLocales.map { $0.identifier(.bcp47) }.sorted()
    print("DictationTranscriber de:", dsup.filter { $0.hasPrefix("de") })
    sem.signal()
  }
  sem.wait()
}
let r = SFSpeechRecognizer(locale: Locale(identifier: "de-DE"))
print("SFSpeechRecognizer de-DE:", r != nil, "onDevice:", r?.supportsOnDeviceRecognition ?? false)
