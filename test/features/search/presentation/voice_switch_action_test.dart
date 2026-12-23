import 'package:flutter_test/flutter_test.dart';
import 'package:gurbani_voice_search/features/search/presentation/providers/voice_model_download_provider.dart';

/// About → Offline Voice Search switch: it only turns on once offline voice is
/// on the phone; otherwise it asks first and downloads.
void main() {
  const idle = VoiceModelDownloadState();
  const downloading = VoiceModelDownloadState(status: VoiceModelDownloadStatus.downloading);
  const paused = VoiceModelDownloadState(message: 'Download paused.');
  const failed = VoiceModelDownloadState(status: VoiceModelDownloadStatus.failed, message: 'Download failed.');

  VoiceSwitchAction tap(bool on, bool ready, VoiceModelDownloadState dl) =>
      voiceSwitchAction(on: on, modelReady: ready, download: dl);

  test('off always turns off', () {
    for (final dl in [idle, downloading, paused, failed]) {
      expect(tap(false, false, dl), VoiceSwitchAction.turnOff);
      expect(tap(false, true, dl), VoiceSwitchAction.turnOff);
    }
  });

  test('downloaded: turns on straight away, no question', () {
    expect(tap(true, true, idle), VoiceSwitchAction.turnOn);
  });

  test('not downloaded: asks first (Cancel leaves it off)', () {
    expect(tap(true, false, idle), VoiceSwitchAction.askThenDownload);
  });

  test('downloading: stays off until done', () {
    expect(tap(true, false, downloading), VoiceSwitchAction.alreadyDownloading);
  });

  test('paused or failed: continues without asking again', () {
    expect(tap(true, false, paused), VoiceSwitchAction.continueDownload);
    expect(tap(true, false, failed), VoiceSwitchAction.continueDownload);
  });
}
