// Lists the speech locales Apple supports on this Mac (no permission needed).
import Foundation
import Speech

let want = ["pa", "hi", "ur", "en-IN"]
func pick(_ ids: [String]) -> [String] { ids.filter { id in want.contains { id.hasPrefix($0) } }.sorted() }

let classic = SFSpeechRecognizer.supportedLocales().map { $0.identifier }
print("SFSpeechRecognizer (\(classic.count) locales):", pick(classic))
for id in ["pa-IN", "pa_IN", "hi-IN"] {
  let r = SFSpeechRecognizer(locale: Locale(identifier: id))
  print("  \(id): available=\(r?.isAvailable ?? false) onDevice=\(r?.supportsOnDeviceRecognition ?? false)")
}

if #available(macOS 26.0, *) {
  let sem = DispatchSemaphore(value: 0)
  Task {
    let st = await SpeechTranscriber.supportedLocales.map { $0.identifier(.bcp47) }
    print("SpeechTranscriber (\(st.count) locales):", pick(st))
    let dt = await DictationTranscriber.supportedLocales.map { $0.identifier(.bcp47) }
    print("DictationTranscriber (\(dt.count) locales):", pick(dt))
    sem.signal()
  }
  sem.wait()
}
