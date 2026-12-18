// Transcribes audio files with Apple's SpeechTranscriber (SpeechAnalyzer, macOS 26+), on-device.
//   xcrun swift transcribe.swift <locale> <file.wav>...      e.g. pa-IN, hi-IN
// Prints: <file name>\t<transcript>   (the model is downloaded once if missing)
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

func makeTranscriber() -> SpeechTranscriber {
  SpeechTranscriber(locale: locale, transcriptionOptions: [], reportingOptions: [], attributeOptions: [])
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
    async let text: String = transcriber.results.reduce(into: "") { acc, r in
      if r.isFinal { acc += String(r.text.characters) }
    }
    try await analyzer.start(inputAudioFile: file, finishAfterFile: true)
    let t = try await text
    print("\(url.deletingPathExtension().lastPathComponent)\t\(t.trimmingCharacters(in: .whitespacesAndNewlines))")
  } catch {
    print("\(url.lastPathComponent)\tERROR \(error)")
  }
}
