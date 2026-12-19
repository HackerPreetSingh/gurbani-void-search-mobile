// Transcribes audio files with Apple's SpeechTranscriber (SpeechAnalyzer, macOS 26+), on-device.
//   xcrun swift transcribe.swift <locale> <file.wav>...      e.g. pa-IN, hi-IN
// Prints: <file name>\t<transcript>   (the model is downloaded once if missing)
// ALTS=1 in the environment: also prints up to 3 whole-sentence alternatives (\t, || between),
// built like the app does (segment k-th alternatives joined; see AppleSpeechPlugin.swift).
import AVFoundation
import Foundation
import Speech

let args = Array(CommandLine.arguments.dropFirst())
guard args.count >= 2 else {
  print("usage: transcribe.swift <locale> <files>...")
  exit(1)
}

guard #available(macOS 26.0, *) else {
  print("needs macOS 26+")
  exit(1)
}

guard let locale = await SpeechTranscriber.supportedLocale(equivalentTo: Locale(identifier: args[0])) else {
  print("locale not supported: \(args[0])")
  exit(1)
}

let alts = ProcessInfo.processInfo.environment["ALTS"] == "1"

/// Same as PunjabiSession.sentenceAlternatives in the plugin. [segments]: per final segment
/// [main text] + Apple's alternatives (alternatives[0] repeats the main text).
func sentenceAlternatives(_ segments: [[String]]) -> [String] {
  func norm(_ s: String) -> String {
    s.lowercased().filter { $0.isLetter || $0 == " " }.split(separator: " ").joined(separator: " ")
  }
  var seen: Set<String> = [norm(segments.map { $0[0] }.joined())]
  var out: [String] = []
  for k in 2...4 {
    let s = segments.map { $0.count > k ? $0[k] : $0[0] }.joined()
    if seen.insert(norm(s)).inserted { out.append(s.trimmingCharacters(in: .whitespaces)) }
  }
  return out
}

func makeTranscriber() -> SpeechTranscriber {
  SpeechTranscriber(
    locale: locale, transcriptionOptions: [], reportingOptions: alts ? [.alternativeTranscriptions] : [],
    attributeOptions: [])
}

// Model download (once).
do {
  if let request = try await AssetInventory.assetInstallationRequest(supporting: [makeTranscriber()]) {
    FileHandle.standardError.write("downloading \(locale.identifier) model…\n".data(using: .utf8)!)
    try await request.downloadAndInstall()
  }
} catch {
  print("model install failed: \(error)")
  exit(1)
}

for path in args.dropFirst() {
  let url = URL(fileURLWithPath: path)
  do {
    let transcriber = makeTranscriber()
    let analyzer = SpeechAnalyzer(modules: [transcriber])
    let file = try AVAudioFile(forReading: url)
    // Final segments; per segment its alternatives (first = the main text).
    async let segments: [[String]] = transcriber.results.reduce(into: []) { acc, r in
      if r.isFinal { acc.append([String(r.text.characters)] + r.alternatives.map { String($0.characters) }) }
    }
    try await analyzer.start(inputAudioFile: file, finishAfterFile: true)
    let segs = try await segments
    let t = segs.map { $0[0] }.joined()
    var line = "\(url.deletingPathExtension().lastPathComponent)\t\(t.trimmingCharacters(in: .whitespacesAndNewlines))"
    if alts { line += "\t" + sentenceAlternatives(segs).joined(separator: " || ") }
    print(line)
  } catch {
    print("\(url.lastPathComponent)\tERROR \(error)")
  }
}
