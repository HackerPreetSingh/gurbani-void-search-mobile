// Settings screen, moved out of About (2026-12-30).
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../app/app_restart.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/database/database_download_notifier.dart';
import '../../../core/database/user_data_migration.dart';
import '../../../core/di/core_providers.dart';
import '../../backup/data/backup_file.dart';
import '../../backup/data/user_backup.dart';
import '../../calendar/presentation/calendar_reminders_notifier.dart';
import '../../../core/widgets/big_text_layout.dart';
import '../../search/data/whisper_speech_service.dart';
import '../../reminders/data/reminder_scheduler.dart';
import '../../reminders/domain/daily_reminders.dart';
import '../../reminders/presentation/daily_reminders_notifier.dart';
import '../../search/presentation/providers/voice_model_download_provider.dart';
import '../../settings/presentation/display_settings_notifier.dart';
import '../../settings/presentation/voice_engine_notifier.dart';

/// Settings (About → gear icon, user's wish 2026-12-30): the app's settings that used to sit at the top of
/// About. Same rows and cards as before, in sections. About keeps the guide, web/iPhone access, feedback,
/// credits and version.
class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  bool _backupBusy = false; // export / import running

  @override
  Widget build(BuildContext context) {
    final isBold = watchAppTextBold(ref);
    final themeMode = ref.watch(themeModeSettingsProvider).value ?? ThemeMode.light;
    final isDark = themeMode == ThemeMode.dark;
    final cs = Theme.of(context).colorScheme;
    final cardColor = isDark ? cs.surfaceContainer : cs.surfaceContainerLowest;
    final tintedCard = isDark ? cs.surfaceContainer : cs.primaryContainer.withValues(alpha: 0.45);

    Widget section(String title) => Padding(
      padding: const EdgeInsets.only(left: 4, top: 20, bottom: 8),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 14,
          letterSpacing: 0.3,
          color: cs.primary,
          fontWeight: isBold ? strongBoldWeight : FontWeight.bold,
        ),
      ),
    );

    Widget tinted(List<Widget> children) => Card(
      color: tintedCard,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: cs.outlineVariant),
      ),
      child: Column(children: children),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 32),
            children: [
              section('Appearance'),
              tinted([
                ListTile(
                  leading: Icon(Icons.format_bold, size: 28, color: cs.primary),
                  title: Text(
                    'Text Weight',
                    style: TextStyle(fontSize: 16, fontWeight: isBold ? strongBoldWeight : FontWeight.bold),
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'For the app\'s own text (tabs, lists, Tracker, About and Settings). Gurbani has its own Normal / Bold in the reading settings (gear icon).',
                          style: TextStyle(fontSize: 13, fontWeight: isBold ? boldWeight : FontWeight.normal),
                        ),
                        const SizedBox(height: 8),
                        SegmentedButton<TextBoldness>(
                          showSelectedIcon: false,
                          segments: [
                            for (final level in TextBoldness.values)
                              ButtonSegment(
                                value: level,
                                label: Text(level.label, style: TextStyle(fontWeight: level.weight)),
                              ),
                          ],
                          selected: {ref.watch(textBoldnessProvider).value ?? TextBoldness.normal},
                          onSelectionChanged: (s) => ref.read(textBoldnessProvider.notifier).setLevel(s.first),
                        ),
                      ],
                    ),
                  ),
                ),
                const Divider(height: 1),
                AdaptiveSwitchListTile(
                  secondary: Icon(
                    isDark ? Icons.nights_stay : Icons.wb_sunny_outlined,
                    size: 28,
                    color: isDark ? cs.secondary : cs.primary,
                  ),
                  title: Text(
                    'Night Mode (Dark Theme)',
                    style: TextStyle(fontSize: 16, fontWeight: isBold ? strongBoldWeight : FontWeight.bold),
                  ),
                  subtitle: Text(
                    'Switch to dark colors for comfortable reading in low light / night.',
                    style: TextStyle(fontSize: 13, fontWeight: isBold ? boldWeight : FontWeight.normal),
                  ),
                  value: isDark,
                  onChanged: (_) {
                    ref.read(themeModeSettingsProvider.notifier).toggleThemeMode();
                  },
                ),
              ]),
              if (ReminderScheduler.isSupported) ...[
                section('Reminders'),
                tinted([_buildRemindersTile(cs, isBold)]),
              ],
              if (WhisperSpeechService.isSupportedPlatform) ...[
                section('Voice Search'),
                tinted([_buildVoiceEngineTile(cs, isBold)]),
              ],
              if (!kIsWeb) section('Offline Data'),
              // Not on the web: there the databases can't be downloaded from here.
              if (!kIsWeb)
                Card(
                  color: cardColor,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: cs.outlineVariant),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    // Title beside the icon, the text over the full width, the button always below it
                    // (beside the text it left only 1-2 words per line on narrow phones).
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.cloud_download_outlined, color: cs.primary, size: 28),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Text(
                                'Gurbani Databases (offline)',
                                style: TextStyle(fontSize: 16, fontWeight: isBold ? boldWeight : FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Shabads (Sri Guru Granth Sahib Ji, Dasam Granth, Vaaran…) and Nitnem Banis, '
                          'about 330 MB. Download them again to get the latest corrections.',
                          style: TextStyle(
                            fontSize: 13,
                            color: cs.onSurfaceVariant,
                            fontWeight: isBold ? boldWeight : FontWeight.normal,
                          ),
                        ),
                        const SizedBox(height: 10),
                        ElevatedButton(
                          onPressed: () => _showDownloadDialog(context),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: cs.primary,
                            foregroundColor: cs.onPrimary,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                          ),
                          child: Text(
                            'Download again',
                            style: TextStyle(fontWeight: isBold ? strongBoldWeight : FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              if (!kIsWeb) ...[
                const SizedBox(height: 12),
                Card(
                  color: cardColor,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: cs.outlineVariant),
                  ),
                  child: ListTile(
                    leading: Icon(Icons.delete_outline, color: cs.error, size: 28),
                    title: Text(
                      'Remove Offline Data',
                      style: TextStyle(fontSize: 16, fontWeight: isBold ? boldWeight : FontWeight.w600),
                    ),
                    subtitle: Text(
                      'Frees about 330 MB (the Shabads and Nitnem databases), plus about 264 MB if Offline Voice '
                      'is downloaded. Settings, history, Trackers and Prakarans are kept.',
                      style: TextStyle(
                        fontSize: 13,
                        color: cs.onSurfaceVariant,
                        fontWeight: isBold ? boldWeight : FontWeight.normal,
                      ),
                    ),
                    onTap: _confirmRemoveDownloadedData,
                  ),
                ),
              ],
              section('Your Data'),
              _buildBackupCard(cs, cardColor, isBold),
            ],
          ),
        ),
      ),
    );
  }

  void _showDownloadDialog(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: Container(
            decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(20)),
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'Download Gurbani Databases',
                        style: TextStyle(fontSize: 18, fontWeight: appWeight(FontWeight.bold)),
                      ),
                    ),
                    IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
                  ],
                ),
                const Divider(),
                const SizedBox(height: 16),
                const _ManualDownloadView(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Offline (Whisper) vs online (Google / Apple) voice search.
  Widget _buildVoiceEngineTile(ColorScheme cs, bool isBold) {
    final engine = ref.watch(voiceEngineProvider).value;
    final modelReady = ref.watch(whisperModelReadyProvider).value ?? false;
    final isWhisper = engine == VoiceEngine.whisper;
    final isAndroid = defaultTargetPlatform == TargetPlatform.android;
    // iOS/macOS 26+: Apple's own Punjabi recognizer, on the device.
    final applePunjabi = !isAndroid && (ref.watch(applePunjabiVoiceProvider).value ?? false);
    final onlineName = isAndroid ? 'Google' : 'Apple';
    final status = !isWhisper
        ? (isAndroid && modelReady
              ? 'Off: using Google voice recognition. Without internet, offline voice search is used automatically.'
              : applePunjabi
              ? "Off: using Apple's Punjabi voice recognition, on this device (Apple downloads it once)."
              : 'Off: using $onlineName voice recognition (needs internet).')
        : modelReady
        ? 'Recognises your voice on this device. No internet needed.'
        : 'Offline voice is not downloaded yet, so $onlineName voice recognition is used for now.';
    return Column(
      children: [
        AdaptiveSwitchListTile(
          secondary: Icon(isWhisper ? Icons.mic : Icons.mic_none, size: 28, color: cs.primary),
          title: Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Offline Voice Search',
                style: TextStyle(fontSize: 16, fontWeight: isBold ? strongBoldWeight : FontWeight.bold),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(color: cs.secondary, borderRadius: BorderRadius.circular(6)),
                child: Text(
                  'BETA',
                  style: TextStyle(fontSize: 10, fontWeight: appWeight(FontWeight.bold), color: cs.onSecondary),
                ),
              ),
            ],
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(status, style: TextStyle(fontSize: 13, fontWeight: isBold ? boldWeight : FontWeight.normal)),
              const SizedBox(height: 6),
              // The Beta note is always bold and boxed, so it stands out.
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(color: cs.secondaryContainer, borderRadius: BorderRadius.circular(8)),
                child: Text(
                  'Beta: offline voice search is slower and may sometimes mishear. '
                  '${applePunjabi ? "Apple's Punjabi voice recognition" : 'Online voice search'} is more reliable.',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: cs.onSecondaryContainer),
                ),
              ),
            ],
          ),
          value: isWhisper,
          onChanged: engine == null ? null : (on) => _onVoiceSwitch(on, modelReady),
        ),
        _buildVoiceModelRow(cs, modelReady, isWhisper),
      ],
    );
  }

  /// The switch only turns on once offline voice is on the phone: without it,
  /// turning on asks first (Beta warning) and downloads; it turns on when done.
  void _onVoiceSwitch(bool on, bool modelReady) {
    final engine = ref.read(voiceEngineProvider.notifier);
    final download = ref.read(voiceModelDownloadProvider.notifier);
    final action = voiceSwitchAction(on: on, modelReady: modelReady, download: ref.read(voiceModelDownloadProvider));
    switch (action) {
      case VoiceSwitchAction.turnOff:
        engine.setEngine(VoiceEngine.system);
      case VoiceSwitchAction.turnOn:
        engine.setEngine(VoiceEngine.whisper);
      case VoiceSwitchAction.alreadyDownloading:
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Offline voice is downloading. It turns on when the download is complete.')),
        );
      case VoiceSwitchAction.continueDownload:
        download.download(turnOnWhenDone: true);
      case VoiceSwitchAction.askThenDownload:
        _confirmDownloadVoiceModel(download);
    }
    ref.invalidate(whisperModelReadyProvider);
  }

  /// One switch for all daily Path reminders (Amritvela, Sukhmani, Rehras, Sohila).
  Widget _buildRemindersTile(ColorScheme cs, bool isBold) {
    final on = ref.watch(dailyRemindersProvider).value ?? false;
    final exact = on ? (ref.watch(reminderExactProvider).value ?? true) : true;
    final small = TextStyle(fontSize: 13, fontWeight: isBold ? boldWeight : FontWeight.normal);
    final times = [
      for (final s in DailyReminders.slots)
        '${TimeOfDay(hour: s.hour, minute: s.minute).format(context)} ${s.baniName}',
    ].join(' · ');
    return Column(
      children: [
        AdaptiveSwitchListTile(
          secondary: Icon(on ? Icons.notifications_active : Icons.notifications_none, size: 28, color: cs.primary),
          title: Text(
            'Daily Path Reminders',
            style: TextStyle(fontSize: 16, fontWeight: isBold ? strongBoldWeight : FontWeight.bold),
          ),
          subtitle: Text('A gentle reminder with a Tukk of Gurbani: $times. Tap it to open the Bani.', style: small),
          value: on,
          onChanged: (value) async {
            final messenger = ScaffoldMessenger.of(context);
            final problem = await ref.read(dailyRemindersProvider.notifier).setEnabled(value);
            if (problem != null) {
              messenger.showSnackBar(SnackBar(content: Text(problem)));
            } else if (value) {
              messenger.showSnackBar(const SnackBar(content: Text('Daily Path reminders are on 🙏')));
            }
          },
        ),
        if (on && !exact)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Reminders may come a few minutes late. To get them at the exact time, allow "Alarms & reminders".',
                  style: small.copyWith(color: cs.onSurfaceVariant),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => ref.read(dailyRemindersProvider.notifier).requestExactTiming(),
                    child: const Text('Allow exact time'),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  /// Download / pause / delete the offline voice model (264 MB, one time).
  Widget _buildVoiceModelRow(ColorScheme cs, bool modelReady, bool isWhisper) {
    final dl = ref.watch(voiceModelDownloadProvider);
    final notifier = ref.read(voiceModelDownloadProvider.notifier);
    const sizeMb = AppConstants.voiceModelBytes ~/ 1000000;
    final small = TextStyle(fontSize: 13, color: cs.onSurfaceVariant);

    // Text on its own full-width line, button below it: side by side, a long
    // message squeezed into a narrow column (one character per line on phones).
    Widget stacked(String text, Widget button, {Widget? extra}) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(text, style: small),
        if (extra != null) ...[const SizedBox(height: 6), extra],
        Align(alignment: Alignment.centerRight, child: button),
      ],
    );

    final Widget body;
    if (dl.isDownloading) {
      final done = dl.received ~/ 1000000;
      body = stacked(
        'Downloading offline voice… ${(dl.progress * 100).round()}%  ($done / $sizeMb MB)',
        TextButton(onPressed: notifier.cancel, child: const Text('Pause')),
        extra: LinearProgressIndicator(value: dl.progress),
      );
    } else if (modelReady) {
      body = stacked(
        'Offline voice downloaded ($sizeMb MB).',
        TextButton(onPressed: () => _confirmDeleteVoiceModel(notifier), child: const Text('Delete')),
      );
    } else if (dl.message != null) {
      // Paused or failed: already agreed to the download, so no warning again.
      final paused = dl.status != VoiceModelDownloadStatus.failed;
      body = stacked(
        dl.message!,
        TextButton(
          style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
          onPressed: notifier.download,
          child: Text(paused ? 'Continue' : 'Try again'),
        ),
      );
    } else if (isWhisper) {
      // Switch turned on earlier without downloading (older app versions).
      body = stacked(
        'Offline voice is not downloaded. One-time download, needs internet.',
        TextButton(
          style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
          onPressed: () => _confirmDownloadVoiceModel(notifier),
          child: const Text('Download ($sizeMb MB)'),
        ),
      );
    } else {
      // Beta: turning the switch on asks first and downloads (see the switch).
      return const SizedBox.shrink();
    }
    return Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 12), child: body);
  }

  /// Beta warning before the offline voice download; Cancel is the main button.
  /// Download anyway starts it; offline voice search turns on when it is done.
  Future<void> _confirmDownloadVoiceModel(VoiceModelDownloadNotifier notifier) async {
    const sizeMb = AppConstants.voiceModelBytes ~/ 1000000;
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Download offline voice (Beta)?'),
        content: Text(
          'Offline voice search is still in Beta: it is slower and may sometimes mishear.\n\n'
          'Online voice search works better and needs no download.\n\n'
          'This downloads $sizeMb MB. Offline voice search turns on when the download is complete.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Download anyway')),
          FilledButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        ],
      ),
    );
    if (yes == true) notifier.download(turnOnWhenDone: true);
  }

  /// Deletes both downloaded databases (~330 MB) and the offline voice model (~264 MB, if downloaded).
  Future<void> _confirmRemoveDownloadedData() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove offline data?'),
        content: const Text(
          'This deletes the Shabads database (about 270 MB), the Nitnem database (about 60 MB) '
          'and the offline voice (about 264 MB, if downloaded).\n\n'
          'Your settings, search history, Trackers and Prakarans are kept.\n\n'
          'To use the app again, download the Gurbani databases again (needs internet).',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Remove')),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    await ref.read(voiceModelDownloadProvider.notifier).deleteModel();
    await ref.read(databaseDownloadProvider.notifier).removeDownloadedDatabases();
    messenger.showSnackBar(
      const SnackBar(content: Text('Offline data removed. Download the Gurbani databases again to use the app.')),
    );
  }

  // ------------------------------------------------------------ Backup & Restore

  /// Export / Import of the user's own data as one file (docs/flows/app/backup_restore.md).
  Widget _buildBackupCard(ColorScheme cs, Color cardColor, bool isBold) {
    final isAndroid = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    final textStyle = TextStyle(
      fontSize: 13,
      color: cs.onSurfaceVariant,
      fontWeight: isBold ? boldWeight : FontWeight.normal,
    );
    return Card(
      color: cardColor,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: cs.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.settings_backup_restore, color: cs.primary, size: 28),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    'Backup & Restore',
                    style: TextStyle(fontSize: 16, fontWeight: isBold ? boldWeight : FontWeight.w600),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Save your Trackers, Prakarans, history and settings (tab order, Bani order, text sizes…) '
              'in one file. Keep it in Google Drive, WhatsApp or email, and import it after reinstalling '
              '${kIsWeb ? 'or on your phone' : 'or on a new phone'}.',
              style: textStyle,
            ),
            if (isAndroid) ...[
              const SizedBox(height: 4),
              Text(
                'Android also keeps a copy in your Google account (if Google backup is on in the phone\'s '
                'settings) and brings it back by itself when you install the app again.',
                style: textStyle,
              ),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                Builder(
                  // Its own context: the share menu on iPad points at this button.
                  builder: (buttonContext) => FilledButton.icon(
                    onPressed: _backupBusy ? null : () => _exportBackup(buttonContext),
                    icon: const Icon(Icons.upload_file),
                    label: Text(
                      'Export backup',
                      style: TextStyle(fontWeight: isBold ? strongBoldWeight : FontWeight.bold),
                    ),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: _backupBusy ? null : _importBackup,
                  icon: const Icon(Icons.restore),
                  label: Text(
                    'Import backup',
                    style: TextStyle(fontWeight: isBold ? strongBoldWeight : FontWeight.bold),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _exportBackup(BuildContext buttonContext) async {
    final messenger = ScaffoldMessenger.of(context);
    final box = buttonContext.findRenderObject() as RenderBox?;
    final origin = box == null || !box.hasSize ? null : box.localToGlobal(Offset.zero) & box.size;
    setState(() => _backupBusy = true);
    try {
      await ref.read(userDataReadyProvider.future);
      final now = DateTime.now();
      final text = await UserBackup.export(ref.read(userTrackerDatabaseProvider), now: now);
      final result = await saveBackupFile(backupFileName(now), text, origin: origin);
      if (result == BackupSaveResult.cancelled) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            kIsWeb
                ? 'Backup downloaded (${backupFileName(now)}). Keep it somewhere safe.'
                : 'Backup made: ${backupFileName(now)}. Keep it somewhere safe (e.g. Google Drive).',
          ),
        ),
      );
    } catch (e) {
      print('${AppConstants.logTag} BACKUP: export failed: $e');
      messenger.showSnackBar(const SnackBar(content: Text('Could not make the backup. Please try again.')));
    } finally {
      if (mounted) setState(() => _backupBusy = false);
    }
  }

  Future<void> _importBackup() async {
    final String? text;
    try {
      text = await pickBackupFile();
    } catch (e) {
      print('${AppConstants.logTag} BACKUP: picking a file failed: $e');
      if (mounted) await _backupMessage('Could not open the file', 'Please try again, or choose another file.');
      return;
    }
    if (text == null || !mounted) return; // cancelled

    final BackupFile backup;
    try {
      backup = UserBackup.parse(text);
    } on BackupException catch (e) {
      await _backupMessage('Not a backup', e.message);
      return;
    }
    if (!mounted) return;

    final made = backup.createdAt == null
        ? ''
        : ' made on ${DateFormat('d MMM yyyy, HH:mm').format(backup.createdAt!)}';
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restore this backup?'),
        content: SingleChildScrollView(
          child: Text(
            'Backup$made:\n'
            '${backup.summary.lines.map((l) => '• $l').join('\n')}\n\n'
            'This replaces the Trackers, Prakarans, history and settings on this '
            '${kIsWeb ? 'browser' : 'device'} with the ones in the backup. '
            'The Gurbani databases are not changed.',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Restore')),
        ],
      ),
    );
    if (yes != true || !mounted) return;

    setState(() => _backupBusy = true);
    try {
      await ref.read(userDataReadyProvider.future);
      await UserBackup.import(ref.read(userTrackerDatabaseProvider), backup);
      // The restored reminder choices may differ: clear this device's schedule; after the
      // reload the app schedules them again from the restored choices.
      if (ReminderScheduler.isSupported) {
        try {
          await ref.read(reminderSchedulerProvider).cancelAll();
          await ref.read(calendarReminderSchedulerProvider).cancelAll();
        } catch (e) {
          print('${AppConstants.logTag} BACKUP: cancelling reminders failed: $e');
        }
      }
    } on BackupException catch (e) {
      print('${AppConstants.logTag} BACKUP: import failed: $e');
      if (mounted) {
        setState(() => _backupBusy = false);
        await _backupMessage('Could not restore', 'This backup could not be restored. Nothing was changed.');
      }
      return;
    }
    if (!mounted) return;
    await _backupMessage('Backup restored 🙏', 'The app now reloads with your Trackers, Prakarans and settings.');
    // Fresh start of the whole app, so every screen reads the restored data.
    if (mounted) AppRestart.restart(context);
  }

  Future<void> _backupMessage(String title, String message) => showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(child: Text(message)),
      actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
    ),
  );

  Future<void> _confirmDeleteVoiceModel(VoiceModelDownloadNotifier notifier) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete offline voice?'),
        content: const Text(
          'This frees about 264 MB. Voice search will use online recognition until you download it again.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    if (yes == true) await notifier.deleteModel();
  }
}

class _ManualDownloadView extends ConsumerWidget {
  const _ManualDownloadView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final downloadState = ref.watch(databaseDownloadProvider);
    final downloadNotifier = ref.read(databaseDownloadProvider.notifier);
    final cs = Theme.of(context).colorScheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (downloadState.status == DownloadStatus.downloading) ...[
          Icon(Icons.downloading, size: 48, color: cs.primary),
          const SizedBox(height: 16),
          LinearProgressIndicator(value: downloadState.progress),
          const SizedBox(height: 8),
          Text(downloadState.progressLabel),
        ] else if (downloadState.status == DownloadStatus.idle || downloadState.status == DownloadStatus.error) ...[
          Icon(Icons.cloud_download, size: 48, color: cs.primary),
          const SizedBox(height: 16),
          const Text(
            'Downloads the latest Shabads database (about 270 MB) and Nitnem database (about 60 MB) '
            'and replaces the ones on this phone. Your settings, history, Trackers and Prakarans are kept.\n\n'
            'Use Wi-Fi if you can.',
            textAlign: TextAlign.center,
          ),
          if (downloadState.status == DownloadStatus.error)
            Padding(
              padding: const EdgeInsets.only(top: 8.0),
              child: Text(
                'Error: ${downloadState.errorMessage}',
                style: const TextStyle(color: Colors.red, fontSize: 12),
              ),
            ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: () => downloadNotifier.downloadDatabase(),
            style: ElevatedButton.styleFrom(backgroundColor: cs.primary, foregroundColor: cs.onPrimary),
            child: const Text('Download (about 330 MB)'),
          ),
        ] else if (downloadState.status == DownloadStatus.success) ...[
          const Icon(Icons.check_circle, size: 48, color: Colors.green),
          const SizedBox(height: 16),
          const Text('The Shabads and Nitnem databases are up to date.', textAlign: TextAlign.center),
          const SizedBox(height: 24),
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
        ],
      ],
    );
  }
}
