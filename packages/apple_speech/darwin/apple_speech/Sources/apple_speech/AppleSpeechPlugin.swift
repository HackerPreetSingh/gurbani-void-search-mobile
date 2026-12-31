import AVFoundation
import Foundation
import Speech

#if os(OSX)
  import FlutterMacOS
#else
  import Flutter
#endif

/// Channel "gurbani/apple_speech": isSupported, isModelInstalled, installModel, start, stop, cancel.
/// Events "gurbani/apple_speech/events": {type: text|done|error, text, final, message, info,
/// alternates (done only: up to 3 other whole-sentence guesses)}.
/// start({recordTo: path}) also saves the audio fed to the recognizer as WAV (testing).
public class AppleSpeechPlugin: NSObject, FlutterPlugin, FlutterStreamHandler {
  private var sink: FlutterEventSink?
  private var session: AnyObject?

  public static func register(with registrar: FlutterPluginRegistrar) {
    #if os(OSX)
      let messenger = registrar.messenger
    #else
      let messenger = registrar.messenger()
    #endif
    let instance = AppleSpeechPlugin()
    let channel = FlutterMethodChannel(name: "gurbani/apple_speech", binaryMessenger: messenger)
    registrar.addMethodCallDelegate(instance, channel: channel)
    FlutterEventChannel(name: "gurbani/apple_speech/events", binaryMessenger: messenger).setStreamHandler(instance)
  }

  public func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    sink = events
    return nil
  }

  public func onCancel(withArguments arguments: Any?) -> FlutterError? {
    sink = nil
    return nil
  }

  private func emit(_ event: [String: Any]) {
    DispatchQueue.main.async { self.sink?(event) }
  }

  private static func fail(_ code: String, _ error: Error) -> FlutterError {
    FlutterError(code: code, message: String(describing: error), details: nil)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard #available(iOS 26.0, macOS 26.0, *) else {
      if call.method == "isSupported" || call.method == "isModelInstalled" {
        result(false)
      } else {
        result(FlutterError(code: "unsupported", message: "Needs iOS 26 / macOS 26 or newer", details: nil))
      }
      return
    }
    switch call.method {
    case "isSupported":
      Task { @MainActor in result(await PunjabiSession.locale() != nil) }
    case "isModelInstalled":
      Task { @MainActor in result(await PunjabiSession.isInstalled()) }
    case "installModel":
      Task { @MainActor in
        do {
          try await PunjabiSession.install()
          result(nil)
        } catch {
          result(Self.fail("model", error))
        }
      }
    case "start":
      Task { @MainActor in
        await (self.session as? PunjabiSession)?.cancel()
        let recordTo = (call.arguments as? [String: Any])?["recordTo"] as? String
        let s = PunjabiSession(emit: { [weak self] in self?.emit($0) }, recordTo: recordTo)
        self.session = s
        do {
          try await s.start()
          result(nil)
        } catch {
          await s.cancel()
          self.session = nil
          result(Self.fail("start", error))
        }
      }
    case "stop":
      Task { @MainActor in
        let s = self.session as? PunjabiSession
        self.session = nil
        await s?.stop()
        result(nil)
      }
    case "cancel":
      Task { @MainActor in
        let s = self.session as? PunjabiSession
        self.session = nil
        await s?.cancel()
        result(nil)
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }
}

enum PunjabiSpeechError: Error {
  case notSupported, noAudioFormat, noConverter, microphoneDenied
}

/// One listening session: microphone → (converted to the model's format) → SpeechAnalyzer
/// with a Punjabi SpeechTranscriber. Text = everything Apple has finalized + its current guess.
@available(iOS 26.0, macOS 26.0, *)
final class PunjabiSession {
  static func locale() async -> Locale? {
    await SpeechTranscriber.supportedLocale(equivalentTo: Locale(identifier: "pa-IN"))
  }

  static func makeTranscriber(_ locale: Locale) -> SpeechTranscriber {
    // fastResults: words stream while speaking (without it they came in one burst after
    // 3-5 s or only at stop, so the pause-to-stop timer could not work).
    // alternativeTranscriptions: other guesses per phrase, matched too (live cases 19 -> 20/21 at #1).
    SpeechTranscriber(
      locale: locale, transcriptionOptions: [],
      reportingOptions: [.volatileResults, .fastResults, .alternativeTranscriptions], attributeOptions: [])
  }

  /// Up to 3 whole-sentence alternatives. [segments]: per final segment [main text] + Apple's
  /// alternatives (alternatives[0] repeats the main text); guess k uses each segment's k-th
  /// alternative. Same as tool/apple_speech/transcribe.swift.
  static func sentenceAlternatives(_ segments: [[String]]) -> [String] {
    guard !segments.isEmpty else { return [] }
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

  static func isInstalled() async -> Bool {
    guard let locale = await locale() else { return false }
    return await AssetInventory.status(forModules: [makeTranscriber(locale)]) == .installed
  }

  static func install() async throws {
    guard let locale = await locale() else { throw PunjabiSpeechError.notSupported }
    if let request = try await AssetInventory.assetInstallationRequest(supporting: [makeTranscriber(locale)]) {
      try await request.downloadAndInstall()
    }
  }

  private let emit: ([String: Any]) -> Void
  private let engine = AVAudioEngine()
  private var analyzer: SpeechAnalyzer?
  private var input: AsyncStream<AnalyzerInput>.Continuation?
  private var resultsTask: Task<Void, Never>?
  private var finalText = ""
  private var finalSegments: [[String]] = []
  private var guessText = ""
  private var micRunning = false
  private let recordTo: String?
  private var recording: AVAudioFile?
  private var info = ""

  init(emit: @escaping ([String: Any]) -> Void, recordTo: String? = nil) {
    self.emit = emit
    self.recordTo = recordTo
  }

  private var text: String { (finalText + guessText).trimmingCharacters(in: .whitespacesAndNewlines) }

  private static func microphoneAllowed() async -> Bool {
    #if os(iOS)
      return await AVAudioApplication.requestRecordPermission()
    #else
      switch AVCaptureDevice.authorizationStatus(for: .audio) {
      case .authorized: return true
      case .notDetermined: return await AVCaptureDevice.requestAccess(for: .audio)
      default: return false
      }
    #endif
  }

  func start() async throws {
    guard await Self.microphoneAllowed() else { throw PunjabiSpeechError.microphoneDenied }
    guard let locale = await Self.locale() else { throw PunjabiSpeechError.notSupported }
    try await Self.install()
    let transcriber = Self.makeTranscriber(locale)
    let analyzer = SpeechAnalyzer(modules: [transcriber])
    self.analyzer = analyzer
    guard let format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [transcriber]) else {
      throw PunjabiSpeechError.noAudioFormat
    }
    let (stream, continuation) = AsyncStream.makeStream(of: AnalyzerInput.self)
    input = continuation

    resultsTask = Task { @MainActor [weak self] in
      do {
        for try await r in transcriber.results {
          guard let self else { return }
          let piece = String(r.text.characters)
          if r.isFinal {
            self.finalText += piece
            self.finalSegments.append([piece] + r.alternatives.map { String($0.characters) })
            self.guessText = ""
          } else {
            self.guessText = piece
          }
          self.emit(["type": "text", "text": self.text, "final": r.isFinal])
        }
      } catch {
        self?.emit(["type": "error", "message": String(describing: error)])
      }
    }
    try await analyzer.start(inputSequence: stream)

    #if os(iOS)
      let audio = AVAudioSession.sharedInstance()
      try audio.setCategory(.record, mode: .measurement, options: .duckOthers)
      try audio.setActive(true, options: .notifyOthersOnDeactivation)
    #endif
    let node = engine.inputNode
    let micFormat = node.outputFormat(forBus: 0)
    guard let converter = AVAudioConverter(from: micFormat, to: format) else { throw PunjabiSpeechError.noConverter }
    info = "mic \(Int(micFormat.sampleRate))Hz \(micFormat.channelCount)ch -> \(Int(format.sampleRate))Hz \(format.channelCount)ch"
    if let recordTo {
      recording = try? AVAudioFile(
        forWriting: URL(fileURLWithPath: recordTo), settings: format.settings,
        commonFormat: format.commonFormat, interleaved: format.isInterleaved)
    }
    let recording = self.recording
    node.installTap(onBus: 0, bufferSize: 4096, format: micFormat) { buffer, _ in
      let capacity = AVAudioFrameCount(Double(buffer.frameLength) * format.sampleRate / micFormat.sampleRate) + 16
      guard let out = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: capacity) else { return }
      var fed = false
      var error: NSError?
      converter.convert(to: out, error: &error) { _, status in
        if fed {
          status.pointee = .noDataNow
          return nil
        }
        fed = true
        status.pointee = .haveData
        return buffer
      }
      if error == nil, out.frameLength > 0 {
        try? recording?.write(from: out)
        continuation.yield(AnalyzerInput(buffer: out))
      }
    }
    engine.prepare()
    try engine.start()
    micRunning = true
  }

  private func stopMic() {
    if micRunning {
      engine.inputNode.removeTap(onBus: 0)
      engine.stop()
      micRunning = false
    }
    recording = nil  // closes the WAV file
    #if os(iOS)
      try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    #endif
  }

  /// Ends the input; Apple finalizes what it heard, then "done" carries the full text.
  func stop() async {
    stopMic()
    input?.finish()
    try? await analyzer?.finalizeAndFinishThroughEndOfInput()
    await resultsTask?.value
    // Alternatives only describe finalized text; skip them if a guess was never finalized.
    let alternates = guessText.isEmpty ? Self.sentenceAlternatives(finalSegments) : []
    emit(["type": "done", "text": text, "info": info, "alternates": alternates])
  }

  func cancel() async {
    stopMic()
    input?.finish()
    await analyzer?.cancelAndFinishNow()
    resultsTask?.cancel()
  }
}
