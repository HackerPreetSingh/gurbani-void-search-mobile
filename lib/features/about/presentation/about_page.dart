import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';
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

class AboutPage extends ConsumerStatefulWidget {
  const AboutPage({super.key});

  @override
  ConsumerState<AboutPage> createState() => _AboutPageState();
}

class _AboutPageState extends ConsumerState<AboutPage> {
  int _expandedIndex = -1; // Default all features closed by default
  bool _backupBusy = false; // export / import running
  final Future<PackageInfo> _packageInfo = PackageInfo.fromPlatform();
  bool _isPunjabiLanguage = false; // Language toggle for walkthrough

  static const Map<String, Map<String, String>> _walkthroughEnglish = {
    "search": {
      "title": "1. Shabad Search & Custom Keyboard",
      "description":
          "Search Sri Guru Granth Sahib Ji, Dasam Bani, the Vaaran of Bhai Gurdas Ji and Bhai Gurdas Singh Ji, the Bani of Bhai Nand Lal Ji and Amrit Keertan. "
          "Once the Gurbani databases are downloaded (see the top of this page), search works without internet; the web version searches online.\n\n"
          "• Choose What to Search: The filter icon at the top of the Search tab searches All (default) or only one: Sri Guru Granth Sahib Ji, Dasam Bani, Bhai Gurdas Ji Vaaran, Bhai Gurdas Singh Ji Vaaran, Bhai Nand Lal Ji or Amrit Keertan.\n"
          "• Gurmukhi First-Letter Search: Type the first letters of words in Gurmukhi (e.g. type 'ਸਸਗ' to find 'ਸੁਣਿਐ ਸਤੁ ਸੰਤੋਖੁ ਗਿਆਨੁ').\n"
          "• Phonetic English Search: Type first letters using English/Roman characters (e.g. type 'kejjb' to find 'ਕਿਨਕਾ ਏਕ ਜਿਸੁ ਜੀਅ ਬਸਾਵੈ').\n"
          "• Middle-of-Tukk Search: You don't have to start from the beginning! Enter continuous word initials starting from anywhere in a Tukk (e.g. 'sgepjc' will find 'ਚਰਨ ਸਰਨ ਗੁਰ ਏਕ ਪੈਂਡਾ ਜਾਇ ਚਲ').\n"
          "• In-App Custom Keyboard: Tap the keyboard icon in the top-right corner of the Search tab to open the keyboard menu and switch seamlessly between Punjabi (Gurmukhi) and English phonetic keyboard layouts.\n"
          "• Search History: Tap the clock icon next to the search bar to view your recent searches and reload them with a single tap.\n"
          "• Voice Search: Tap the mic and recite a Tukk; the app finds the Shabad. Offline voice (Beta, slower): turn on Offline Voice Search in About; after a one-time download it also works without internet.",
    },
    "reading": {
      "title": "2. Reading Shabads & Display Controls",
      "description":
          "Enjoy a peaceful, respectful, and customizable reading experience when viewing any Shabad.\n\n"
          "• Display Settings Menu: Tap the gear icon (⚙️) in the top-right bar while reading a Shabad to choose Gurbani Text Normal or Bold, and to toggle the Gurmukhi Tukk, Punjabi meanings, English meanings, English Transliteration, Hindi text, Vishrams (colored pauses), and Larivaar (continuous text). You can read in Hindi or English transliteration only by switching Gurmukhi off; at least one of the three stays on.\n"
          "• Vishram Pauses: When enabled, main pauses are highlighted in Orange and secondary pauses in Green to guide proper Gurbani recitation, in the Gurmukhi Tukk and in the Hindi transliteration.\n"
          "• Pinch-to-Zoom: Pinch anywhere on the reading screen with two fingers to enlarge or reduce all the texts on screen together (Gurmukhi, transliteration and meanings). The gear icon still sets each text on its own.\n"
          "• Shabad Navigation: Tap the left or right floating arrows at the bottom of the screen to jump directly to the previous or next Shabad in the original scripture.\n"
          "• Save to Folders: Tap the folder icon in the top-right bar to save the entire Shabad or the exact highlighted Tukk into your custom Prakaran folders.\n"
          "• Copy & Share: Tap the share icon in the top bar to copy the whole Shabad (Gurbani Tukks only, without meanings) or to share what is on the screen as a picture, e.g. on WhatsApp. Works for Banis and Angs too.\n"
          "• Copy one Tukk: Press and hold any Gurbani Tukk, then tap 'Copy Tukk'.",
    },
    "prakaran": {
      "title": "3. Prakarans (Custom Shabad Folders)",
      "description":
          "Organize Gurbani Shabads for special events, programs, or daily contemplation.\n\n"
          "• Instant Access: Tap the folder icon on the top-left of the Search tab. There are two tabs: 'Collections' (ready-made folders) and 'My Prakarans' (your own folders).\n"
          "• Create Occasion Folders: Build personal folders (e.g. 'Anand Karaj', 'Morning Routine', 'Gurpurab Keertan', 'Sukhmani Sahib Tukks') with the new-folder button, and save Shabads into them from any Shabad (folder icon).\n"
          "• Folders inside Folders: Open a folder and tap the new-folder icon at the top to make a folder inside it.\n"
          "• Your Own Order: Press and hold a folder or a Shabad and drag it up or down.\n"
          "• Rename & Delete: Tap the pencil to rename a folder. Swipe a folder or a Shabad to the left to delete it.\n"
          "• Exact Tukk Highlighting: Tapping any saved entry inside a folder automatically opens the Shabad and scrolls straight to the exact Tukk you saved.\n"
          "• Collections: Ready-made folders for Gurpurabs, Shaheedi Purabs, festivals, Sangrand, life events (Anand Karaj, Antim Ardas…), themes and Kirtan Topics (ਕੀਰਤਨ ਪ੍ਰਕਰਣ). They update by themselves when new Shabads are added. The first time (and after an update) setting them up takes a few seconds.",
    },
    "nitnem": {
      "title": "4. Nitnem & Banis (Daily Routine)",
      "description":
          "Read the daily Banis, grouped like a Gutka Sahib, in your own order.\n\n"
          "• Groups: Nitnem (Amritvela, Evening & Night), Popular Banis, Dasam Bani, Life events, Seasons, more Banis from Sri Guru Granth Sahib, Vaaran and Bhagat Bani. Tap a group's title to open or close it.\n"
          "• List or Boxes: Use the buttons at the top of the Banis tab to show the Banis as a list or as coloured boxes.\n"
          "• Bani Names in English: Tap 'ਪੰ | EN' at the top of the Banis tab to show the Bani names in Gurmukhi or English.\n"
          "• My Order: The third button shows one list. Hold and drag any Bani up or down to match your personal daily Maryada; this order is used everywhere.\n"
          "• Next / Previous Bani: The arrows at the bottom of a Bani (and the 'Next' button at its end) open the next or previous Bani in your order.\n"
          "• Jump to any Pauri: Tap the list icon in any Bani to jump straight to a Pauri, Chhand or section (Sukhmani Sahib: its 24 Ashtapadis, with dark blue Saloks; it reopens where you left off).\n"
          "• Full Customization: Enjoy Vishrams, Larivaar mode, Punjabi/English meanings, and 2-finger Pinch-to-Zoom across all Banis.",
    },
    "sggs": {
      "title": "5. Whole Sri Guru Granth Sahib Ji (1430 Angs)",
      "description":
          "Read the entire holy scripture Ang-by-Ang directly inside the app.\n\n"
          "• Convenient Access: Sri Guru Granth Sahib Ji is in the Banis tab, under Popular Banis.\n"
          "• Continue Reading: It opens at the last Ang you read.\n"
          "• Turning Angs: Swipe left or right, or use the arrows at the bottom, to go to the next or previous Ang (Ang 1 to Ang 1430).\n"
          "• Direct Ang Jump: Tap the 'Ang X / 1430' button at the bottom, type any Ang number (e.g. 500), and jump there instantly.\n"
          "• Reading Options: Fully supports Pinch-to-Zoom, Larivaar script, Vishrams, and translations.",
    },
    "tracker": {
      "title": "6. Nitnem Tracker (Spiritual Progress)",
      "description":
          "Set, track, and manage your spiritual progress with detailed live analytics.\n\n"
          "• Goal Templates: Setup progress trackers for Mool Mantar Jaap, Waheguru Simran, Bani counts, or Sehaj Path.\n"
          "• Flexible Units: Log progress in Raw Units, Maalas (1 Maala = 108 units), or Angs.\n"
          "• Fixed or Infinite Duration: Set a specific deadline date or choose 'No End Date' for continuous daily tracking.\n"
          "• Past Date Logging: Forgot to record yesterday's progress? Select past dates in the calendar to back-log entries accurately.\n"
          "• Live Analytics & Trends: View progress bars, daily averages, required daily targets, and color-coded status badges (Ahead, On Track, Behind).\n"
          "• Goal Management: Tap any goal card for detailed history logs, or swipe left on a goal card to delete it.",
    },
    "reminders": {
      "title": "7. Daily Path Reminders",
      "description":
          "Gentle reminders through the day, each with a different Tukk of Gurbani.\n\n"
          "• 4:00 AM, Amritvela: Japji Sahib\n"
          "• 4:00 PM: Sukhmani Sahib\n"
          "• 7:00 PM: Rehras Sahib\n"
          "• 10:00 PM: Sohila Sahib\n"
          "• Tap a reminder to open its Bani straight away.\n"
          "• The first time you open the app, it asks whether you want them.\n"
          "• Turn them on or off with 'Daily Path Reminders' at the top of this page.",
    },
    "hukamnama": {
      "title": "8. Daily Hukamnama",
      "description":
          "Read the daily Hukamnama of Sri Harmandir Sahib, Sri Amritsar, in the Hukamnama tab.\n\n"
          "• Any Day: Use the arrows for the previous or next day, or tap the date to choose any day back to 2002.\n"
          "• Without Internet: The last 30 days are kept on your phone (only the date and the Shabads), so they open offline too.\n"
          "• Same Settings: Meanings, transliteration, Vishrams and text size follow your Display Settings (gear icon). Pull down to refresh.",
    },
    "calendar": {
      "title": "9. Nanakshahi Calendar (SGPC Jantri)",
      "description":
          "The Calendar tab shows the Nanakshahi calendar of the SGPC Jantri, with both dates.\n\n"
          "• Today: It opens at today, with today's Nanakshahi date (e.g. ੧੨ ਪੋਹ ੫੫੮ · 12 Poh 558) and the next Gurpurabs and historic days.\n"
          "• Months: Scroll up or down through the Nanakshahi months. Each month shows Sangrand, Puranmashi, Masya and its days; tap a day to see what falls on it.\n"
          "• Colours: Gurpurabs orange, historic days dark blue, Bhagat Sahiban green, other days grey.\n"
          "• Reminders (phones): Tap the bell for a reminder 2 days before and on the day: Off (default), Gurpurabs only, or Gurpurabs, historic days and Bhagat Sahiban.\n"
          "• Every Year: The calendar is updated from the new SGPC Jantri and downloads by itself.",
    },
    "backup": {
      "title": "10. Backup & Restore",
      "description":
          "Keep your Trackers, Prakarans, history and settings (tab order, Bani order, text sizes, reminders) safe.\n\n"
          "• Export backup: 'Backup & Restore' near the top of this page makes one small file. Save it to Google Drive, send it to yourself on WhatsApp or by email.\n"
          "• Import backup: After reinstalling, on a new phone or in the browser, tap 'Import backup' and choose that file. It replaces the data on this device; the app then reloads.\n"
          "• Automatic (Android): If Google backup is on in your phone's settings, Android also keeps a copy and brings it back by itself when you install the app again.\n"
          "• The Gurbani databases are not in the backup: download them again in the app.",
    },
    "settings": {
      "title": "11. Tabs & Settings on this Page",
      "description":
          "Make the app your own.\n\n"
          "• Your Own Tab Order: Press and hold any tab at the bottom (Search, Banis, Tracker, Calendar, Hukamnama, About) and drag it to another place. On a computer the tabs are on the left side.\n"
          "• More Tabs: When not all tabs fit on the screen, swipe the bottom bar sideways, or tap the small arrow at its edge.\n"
          "• Text Weight: Normal or Bold for the app's own text (tabs, lists, this page). Gurbani has its own Normal / Bold in the reading settings (gear icon).\n"
          "• Night Mode: Dark colours for reading in low light.\n"
          "• Daily Path Reminders and Offline Voice Search (phones): turn them on or off at the top of this page.\n"
          "• Gurbani Databases (phones): 'Download again' gets the latest corrections (about 330 MB). 'Remove Offline Data' frees that space, plus 264 MB if Offline Voice is downloaded; your own data stays.",
    },
  };

  static const Map<String, Map<String, String>> _walkthroughPunjabi = {
    "search": {
      "title": "੧. ਸ਼ਬਦ ਖੋਜ ਅਤੇ ਕਸਟਮ ਕੀਬੋਰਡ",
      "description":
          "ਸ੍ਰੀ ਗੁਰੂ ਗ੍ਰੰਥ ਸਾਹਿਬ ਜੀ, ਦਸਮ ਬਾਣੀ, ਭਾਈ ਗੁਰਦਾਸ ਜੀ ਅਤੇ ਭਾਈ ਗੁਰਦਾਸ ਸਿੰਘ ਜੀ ਦੀਆਂ ਵਾਰਾਂ, ਭਾਈ ਨੰਦ ਲਾਲ ਜੀ ਦੀ ਬਾਣੀ ਅਤੇ ਅੰਮ੍ਰਿਤ ਕੀਰਤਨ ਵਿੱਚ ਖੋਜ ਕਰੋ। ਗੁਰਬਾਣੀ ਡਾਟਾਬੇਸ ਇੱਕ ਵਾਰ ਡਾਊਨਲੋਡ ਹੋਣ ਤੋਂ ਬਾਅਦ (ਇਸ ਪੰਨੇ ਦੇ ਉੱਪਰ) ਖੋਜ ਬਿਨਾਂ ਇੰਟਰਨੈੱਟ ਵੀ ਹੁੰਦੀ ਹੈ; ਵੈੱਬ ਵਾਲਾ ਰੂਪ ਇੰਟਰਨੈੱਟ ਰਾਹੀਂ ਖੋਜਦਾ ਹੈ। Search ਟੈਬ ਦੇ ਉੱਪਰ ਫਿਲਟਰ ਆਈਕਨ ਨਾਲ ਸਾਰੇ ਸਰੋਤਾਂ (ਸ਼ੁਰੂ ਵਿੱਚ) ਜਾਂ ਸਿਰਫ਼ ਇੱਕ ਵਿੱਚ ਖੋਜ ਚੁਣੋ: ਸ੍ਰੀ ਗੁਰੂ ਗ੍ਰੰਥ ਸਾਹਿਬ ਜੀ, ਦਸਮ ਬਾਣੀ, ਭਾਈ ਗੁਰਦਾਸ ਜੀ ਦੀਆਂ ਵਾਰਾਂ, ਭਾਈ ਗੁਰਦਾਸ ਸਿੰਘ ਜੀ ਦੀਆਂ ਵਾਰਾਂ, ਭਾਈ ਨੰਦ ਲਾਲ ਜੀ ਜਾਂ ਅੰਮ੍ਰਿਤ ਕੀਰਤਨ। ਪੰਜਾਬੀ ਦੇ ਪਹਿਲੇ ਅੱਖਰਾਂ (ਜਿਵੇਂ: 'ਸਸਗ' ਨਾਲ 'ਸੁਣਿਐ ਸਤੁ ਸੰਤੋਖੁ ਗਿਆਨੁ') ਜਾਂ ਅੰਗਰੇਜ਼ੀ ਫੋਨੇਟਿਕ ਅੱਖਰਾਂ (ਜਿਵੇਂ: 'kejjb' ਨਾਲ 'ਕਿਨਕਾ ਏਕ ਜਿਸੁ ਜੀਅ ਬਸਾਵੈ') ਨਾਲ ਖੋਜ ਕਰੋ। ਤੁਕ ਦੇ ਵਿਚਕਾਰਲੇ ਸ਼ਬਦਾਂ ਨਾਲ ਵੀ ਖੋਜ (ਜਿਵੇਂ: 'sgepjc' ਨਾਲ 'ਚਰਨ ਸਰਨ ਗੁਰ ਏਕ ਪੈਂਡਾ ਜਾਇ ਚਲ') ਕੀਤੀ ਜਾ ਸਕਦੀ ਹੈ। ਕੀਬੋਰਡ ਦਾ ਲੇਆਉਟ ਬਦਲਣ ਲਈ ਉੱਪਰ ਸੱਜੇ ਪਾਸੇ ਕੀਬੋਰਡ ਵਾਲਾ ਆਈਕਨ ਦਬਾਓ। ਪਹਿਲਾਂ ਕੀਤੀਆਂ ਖੋਜਾਂ ਵੇਖਣ ਲਈ ਘੜੀ ਵਾਲਾ ਆਈਕਨ ਦਬਾਓ। ਮਾਈਕ ਦਬਾ ਕੇ ਕੋਈ ਤੁਕ ਬੋਲੋ, ਐਪ ਸ਼ਬਦ ਲੱਭ ਦੇਵੇਗੀ। ਔਫਲਾਈਨ ਆਵਾਜ਼ (Beta, ਹੌਲੀ): About ਵਿੱਚ Offline Voice Search ਚਾਲੂ ਕਰੋ; ਇੱਕ ਵਾਰ ਡਾਊਨਲੋਡ ਤੋਂ ਬਾਅਦ ਬਿਨਾਂ ਇੰਟਰਨੈੱਟ ਵੀ ਬੋਲ ਕੇ ਖੋਜ ਹੁੰਦੀ ਹੈ।",
    },
    "reading": {
      "title": "੨. ਸ਼ਬਦ ਪੜ੍ਹਨਾ ਅਤੇ ਡਿਸਪਲੇਅ ਸੈਟਿੰਗਾਂ",
      "description":
          "ਸ਼ਬਦ ਪੜ੍ਹਦੇ ਸਮੇਂ ਉੱਪਰ ਸੱਜੇ ਪਾਸੇ ਗੀਅਰ (⚙️) ਆਈਕਨ ਦਬਾ ਕੇ ਗੁਰਬਾਣੀ ਦਾ ਅੱਖਰ (Normal / Bold) ਚੁਣੋ, ਅਤੇ ਪੰਜਾਬੀ/ਅੰਗਰੇਜ਼ੀ ਅਰਥ, ਉਚਾਰਨ (Transliteration), ਹਿੰਦੀ ਲਿਖਤ, ਵਿਸ਼ਰਾਮ (ਰੰਗਦਾਰ ਠਹਿਰਾਵ - ਮੁੱਖ ਠਹਿਰਾਵ ਨਾਰੰਗੀ/Orange ਅਤੇ ਸਹਾਇਕ ਠਹਿਰਾਵ ਹਰੇ/Green ਰੰਗ ਵਿੱਚ, ਹਿੰਦੀ ਉਚਾਰਨ ਵਿੱਚ ਵੀ), ਅਤੇ ਲੜੀਵਾਰ ਨੂੰ ਚਾਲੂ ਜਾਂ ਬੰਦ ਕਰੋ। ਗੁਰਮੁਖੀ ਤੁਕ ਵੀ ਬੰਦ ਕੀਤੀ ਜਾ ਸਕਦੀ ਹੈ, ਤਾਂ ਜੋ ਸਿਰਫ਼ ਹਿੰਦੀ ਜਾਂ ਅੰਗਰੇਜ਼ੀ ਉਚਾਰਨ ਵਿੱਚ ਪੜ੍ਹ ਸਕੋ (ਤਿੰਨਾਂ ਵਿੱਚੋਂ ਘੱਟੋ-ਘੱਟ ਇੱਕ ਚਾਲੂ ਰਹਿੰਦੀ ਹੈ)। ਦੋ ਉਂਗਲਾਂ ਨਾਲ ਪਿੰਚ-ਟੂ-ਜ਼ੂਮ ਕਰਕੇ ਸਕਰੀਨ ਦੀਆਂ ਸਾਰੀਆਂ ਲਿਖਤਾਂ (ਗੁਰਮੁਖੀ, ਉਚਾਰਨ ਅਤੇ ਅਰਥ) ਦਾ ਆਕਾਰ ਇਕੱਠਾ ਵਧਾਓ ਜਾਂ ਘਟਾਓ; ਗੀਅਰ ਆਈਕਨ ਵਿੱਚ ਹਰ ਲਿਖਤ ਦਾ ਆਕਾਰ ਵੱਖਰਾ ਵੀ ਚੁਣ ਸਕਦੇ ਹੋ। ਹੇਠਾਂ ਖੱਬੇ/ਸੱਜੇ ਤੀਰਾਂ ਨਾਲ ਪਿਛਲੇ ਜਾਂ ਅਗਲੇ ਸ਼ਬਦ 'ਤੇ ਜਾਓ। ਫੋਲਡਰ ਆਈਕਨ ਦਬਾ ਕੇ ਪੂਰਾ ਸ਼ਬਦ ਜਾਂ ਕੋਈ ਖਾਸ ਤੁਕ ਸੰਭਾਲੋ। ਉੱਪਰ ਸ਼ੇਅਰ ਆਈਕਨ ਦਬਾ ਕੇ ਪੂਰਾ ਸ਼ਬਦ (ਸਿਰਫ਼ ਗੁਰਬਾਣੀ ਦੀਆਂ ਤੁਕਾਂ) ਕਾਪੀ ਕਰੋ ਜਾਂ ਸਕਰੀਨ ਦੀ ਤਸਵੀਰ ਸਾਂਝੀ ਕਰੋ। ਕਿਸੇ ਇੱਕ ਤੁਕ ਨੂੰ ਦਬਾ ਕੇ ਰੱਖੋ ਅਤੇ 'Copy Tukk' ਦਬਾ ਕੇ ਉਹ ਤੁਕ ਕਾਪੀ ਕਰੋ।",
    },
    "prakaran": {
      "title": "੩. ਪ੍ਰਕਰਣ (ਕਸਟਮ ਸ਼ਬਦ ਫੋਲਡਰ)",
      "description":
          "ਆਪਣੇ ਕਸਟਮ ਫੋਲਡਰ (ਜਿਵੇਂ: ਆਨੰਦ ਕਾਰਜ, ਸਵੇਰ ਦੀ ਰੁਟੀਨ) ਬਣਾਓ ਅਤੇ ਵੱਖ-ਵੱਖ ਮੌਕਿਆਂ ਲਈ ਸ਼ਬਦਾਂ ਨੂੰ ਸੁਵਿਧਾਜਨਕ ਢੰਗ ਨਾਲ ਸੰਭਾਲੋ। Search ਟੈਬ ਵਿੱਚ ਉੱਪਰ ਖੱਬੇ ਪਾਸੇ ਵਾਲੇ ਆਈਕਨ ਤੋਂ ਸੰਭਾਲੇ ਹੋਏ ਫੋਲਡਰ ਖੋਲ੍ਹੋ। ਇੱਥੇ ਦੋ ਟੈਬ ਹਨ: 'Collections' (ਤਿਆਰ ਫੋਲਡਰ) ਅਤੇ 'My Prakarans' (ਤੁਹਾਡੇ ਆਪਣੇ ਫੋਲਡਰ)। ਕਿਸੇ ਫੋਲਡਰ ਨੂੰ ਖੋਲ੍ਹ ਕੇ ਉੱਪਰ ਨਵੇਂ ਫੋਲਡਰ ਵਾਲੇ ਆਈਕਨ ਨਾਲ ਉਸ ਦੇ ਅੰਦਰ ਫੋਲਡਰ ਬਣਾਓ। ਫੋਲਡਰ ਜਾਂ ਸ਼ਬਦ ਨੂੰ ਦਬਾ ਕੇ ਰੱਖੋ ਅਤੇ ਉੱਪਰ-ਹੇਠਾਂ ਖਿੱਚ ਕੇ ਆਪਣਾ ਕ੍ਰਮ ਬਣਾਓ। ਪੈਨਸਿਲ ਨਾਲ ਫੋਲਡਰ ਦਾ ਨਾਮ ਬਦਲੋ; ਮਿਟਾਉਣ ਲਈ ਫੋਲਡਰ ਜਾਂ ਸ਼ਬਦ ਨੂੰ ਖੱਬੇ ਵੱਲ ਸਵਾਈਪ ਕਰੋ। ਕਿਸੇ ਵੀ ਸੰਭਾਲੀ ਹੋਈ ਐਂਟਰੀ 'ਤੇ ਦਬਾਉਣ ਨਾਲ ਸਿੱਧਾ ਉਸੇ ਤੁਕ 'ਤੇ ਪਹੁੰਚ ਜਾਵੋਗੇ। Collections ਵਿੱਚ ਗੁਰਪੁਰਬਾਂ, ਸ਼ਹੀਦੀ ਪੁਰਬਾਂ, ਤਿਉਹਾਰਾਂ, ਸੰਗਰਾਂਦ, ਜੀਵਨ ਸੰਸਕਾਰਾਂ (ਅਨੰਦ ਕਾਰਜ, ਅੰਤਿਮ ਅਰਦਾਸ ਆਦਿ) ਵਿਸ਼ਿਆਂ ਅਤੇ ਕੀਰਤਨ ਪ੍ਰਕਰਣਾਂ ਲਈ ਤਿਆਰ ਫੋਲਡਰ ਹਨ, ਜੋ ਨਵੇਂ ਸ਼ਬਦ ਜੁੜਨ 'ਤੇ ਆਪਣੇ ਆਪ ਅੱਪਡੇਟ ਹੋ ਜਾਂਦੇ ਹਨ। ਪਹਿਲੀ ਵਾਰ (ਅਤੇ ਅੱਪਡੇਟ ਮਗਰੋਂ) ਇਹਨਾਂ ਨੂੰ ਤਿਆਰ ਕਰਨ ਵਿੱਚ ਕੁਝ ਸਕਿੰਟ ਲੱਗਦੇ ਹਨ।",
    },
    "nitnem": {
      "title": "੪. ਨਿਤਨੇਮ ਅਤੇ ਬਾਣੀਆਂ",
      "description":
          "ਬਾਣੀਆਂ ਗੁਟਕਾ ਸਾਹਿਬ ਵਾਂਗ ਸਮੂਹਾਂ ਵਿੱਚ ਹਨ: ਨਿਤਨੇਮ (ਅੰਮ੍ਰਿਤ ਵੇਲਾ, ਸ਼ਾਮ ਅਤੇ ਰਾਤ), ਪ੍ਰਮੁੱਖ ਬਾਣੀਆਂ, ਦਸਮ ਬਾਣੀ, ਜੀਵਨ ਸੰਸਕਾਰ, ਰੁੱਤਾਂ, ਹੋਰ ਬਾਣੀਆਂ, ਵਾਰਾਂ ਅਤੇ ਭਗਤ ਬਾਣੀ। ਸਮੂਹ ਦੇ ਨਾਮ 'ਤੇ ਦਬਾ ਕੇ ਉਸਨੂੰ ਖੋਲ੍ਹੋ ਜਾਂ ਬੰਦ ਕਰੋ। ਉੱਪਰਲੇ ਬਟਨਾਂ ਨਾਲ ਸੂਚੀ ਜਾਂ ਰੰਗਦਾਰ ਡੱਬੇ ਚੁਣੋ। ਉੱਪਰ 'ਪੰ | EN' ਦਬਾ ਕੇ ਬਾਣੀਆਂ ਦੇ ਨਾਮ ਗੁਰਮੁਖੀ ਜਾਂ ਅੰਗਰੇਜ਼ੀ ਵਿੱਚ ਵੇਖੋ। ਤੀਜੇ ਬਟਨ ਵਿੱਚ ਕਿਸੇ ਵੀ ਬਾਣੀ ਨੂੰ ਦਬਾ ਕੇ ਉੱਪਰ ਜਾਂ ਹੇਠਾਂ ਖਿਸਕਾਓ ਅਤੇ ਆਪਣੀ ਮਰਯਾਦਾ ਅਨੁਸਾਰ ਕ੍ਰਮ ਬਣਾਓ। ਬਾਣੀ ਦੇ ਹੇਠਾਂ ਦਿੱਤੇ ਤੀਰ ਤੁਹਾਡੇ ਕ੍ਰਮ ਅਨੁਸਾਰ ਅਗਲੀ ਜਾਂ ਪਿਛਲੀ ਬਾਣੀ ਖੋਲ੍ਹਦੇ ਹਨ। ਸੂਚੀ ਵਾਲੇ ਆਈਕਨ ਨਾਲ ਕਿਸੇ ਵੀ ਪਉੜੀ ਜਾਂ ਹਿੱਸੇ 'ਤੇ ਜਾਓ: ਸੁਖਮਨੀ ਸਾਹਿਬ ਦੀਆਂ ੨੪ ਅਸ਼ਟਪਦੀਆਂ ਹਨ (ਸਲੋਕ ਗੂੜ੍ਹੇ ਨੀਲੇ ਰੰਗ ਵਿੱਚ), ਅਤੇ ਇਹ ਉੱਥੋਂ ਹੀ ਖੁੱਲ੍ਹਦੀ ਹੈ ਜਿੱਥੇ ਤੁਸੀਂ ਛੱਡੀ ਸੀ। ਲੜੀਵਾਰ, ਵਿਸ਼ਰਾਮ ਅਤੇ ਪਿੰਚ-ਟੂ-ਜ਼ੂਮ ਦੀ ਵੀ ਸਹੂਲਤ ਹੈ।",
    },
    "sggs": {
      "title": "੫. ਸੰਪੂਰਨ ਸ੍ਰੀ ਗੁਰੂ ਗ੍ਰੰਥ ਸਾਹਿਬ ਜੀ (੧੪੩੦ ਅੰਗ)",
      "description":
          "ਬਾਣੀਆਂ ਟੈਬ ਵਿੱਚ 'ਪ੍ਰਮੁੱਖ ਬਾਣੀਆਂ' ਹੇਠਾਂ ਸੰਪੂਰਨ ਸ੍ਰੀ ਗੁਰੂ ਗ੍ਰੰਥ ਸਾਹਿਬ ਜੀ ਪੜ੍ਹੋ। ਇਹ ਉਸੇ ਅੰਗ 'ਤੇ ਖੁੱਲ੍ਹਦਾ ਹੈ ਜਿੱਥੇ ਤੁਸੀਂ ਛੱਡਿਆ ਸੀ। ਸੱਜੇ-ਖੱਬੇ ਸਵਾਈਪ ਕਰਕੇ ਜਾਂ ਹੇਠਾਂ ਦਿੱਤੇ ਤੀਰਾਂ ਨਾਲ ਅੰਗ ਬਦਲੋ। 'Ang X / 1430' 'ਤੇ ਦਬਾ ਕੇ ਮਨਚਾਹਾ ਅੰਗ ਨੰਬਰ (੧-੧੪੩੦) ਲਿਖੋ ਅਤੇ ਤੁਰੰਤ ਉਸ ਅੰਗ 'ਤੇ ਪਹੁੰਚੋ।",
    },
    "tracker": {
      "title": "੬. ਨਿਤਨੇਮ ਟਰੈਕਰ (ਆਤਮਿਕ ਤਰੱਕੀ)",
      "description":
          "ਮੂਲ ਮੰਤਰ, ਸਿਮਰਨ, ਬਾਣੀਆਂ ਦੀ ਗਿਣਤੀ ਜਾਂ ਸਹਿਜ ਪਾਠ ਲਈ ਆਪਣੇ ਟੀਚੇ ਬਣਾਓ। Raw Units, ਮਾਲਾ (੧੦੮ ਇਕਾਈਆਂ) ਅਤੇ ਅੰਗਾਂ ਦਾ ਸਮਰਥਨ ਹੈ। ਨਿਰਧਾਰਤ ਸਮਾਂ ਜਾਂ 'ਕੋਈ ਅੰਤਿਮ ਮਿਤੀ ਨਹੀਂ' ਚੁਣ ਸਕਦੇ ਹੋ। ਅੱਜ ਜਾਂ ਪਿਛਲੀਆਂ ਮਿਤੀਆਂ ਦੀ ਪ੍ਰਗਤੀ ਦਰਜ ਕਰੋ। ਲਾਈਵ ਪ੍ਰਗਤੀ ਪੱਟੀ, ਰੋਜ਼ਾਨਾ ਔਸਤ, ਉਮੀਦ ਕੀਤੀ ਪ੍ਰਗਤੀ ਅਤੇ ਰੰਗਾਂ ਰਾਹੀਂ ਸਥਿਤੀ (ਅੱਗੇ, ਸਹੀ ਰਾਹ 'ਤੇ, ਜਾਂ ਪਿੱਛੇ) ਵੇਖੋ। ਕਿਸੇ ਟੀਚੇ ਨੂੰ ਮਿਟਾਉਣ ਲਈ ਖੱਬੇ ਵੱਲ ਸਵਾਈਪ ਕਰੋ।",
    },
    "reminders": {
      "title": "੭. ਰੋਜ਼ਾਨਾ ਪਾਠ ਦੀ ਯਾਦ (Reminders)",
      "description":
          "ਦਿਨ ਵਿੱਚ ਚਾਰ ਵਾਰ, ਗੁਰਬਾਣੀ ਦੀ ਇੱਕ ਨਵੀਂ ਤੁਕ ਨਾਲ ਪਾਠ ਦੀ ਯਾਦ: ਸਵੇਰੇ ੪ ਵਜੇ ਅੰਮ੍ਰਿਤ ਵੇਲਾ (ਜਪੁਜੀ ਸਾਹਿਬ), ਬਾਅਦ ਦੁਪਹਿਰ ੪ ਵਜੇ ਸੁਖਮਨੀ ਸਾਹਿਬ, ਸ਼ਾਮ ੭ ਵਜੇ ਰਹਰਾਸਿ ਸਾਹਿਬ ਅਤੇ ਰਾਤ ੧੦ ਵਜੇ ਸੋਹਿਲਾ ਸਾਹਿਬ। ਯਾਦ ਵਾਲੇ ਸੁਨੇਹੇ 'ਤੇ ਦਬਾਉਣ ਨਾਲ ਉਹ ਬਾਣੀ ਸਿੱਧੀ ਖੁੱਲ੍ਹ ਜਾਂਦੀ ਹੈ। ਐਪ ਪਹਿਲੀ ਵਾਰ ਖੋਲ੍ਹਣ 'ਤੇ ਪੁੱਛਦੀ ਹੈ ਕਿ ਕੀ ਤੁਸੀਂ ਇਹ ਯਾਦ ਚਾਹੁੰਦੇ ਹੋ। ਇਸ ਪੰਨੇ ਦੇ ਉੱਪਰ 'Daily Path Reminders' ਨਾਲ ਇਹਨਾਂ ਨੂੰ ਚਾਲੂ ਜਾਂ ਬੰਦ ਕਰੋ।",
    },
    "hukamnama": {
      "title": "੮. ਰੋਜ਼ਾਨਾ ਹੁਕਮਨਾਮਾ",
      "description":
          "Hukamnama ਟੈਬ ਵਿੱਚ ਸ੍ਰੀ ਹਰਿਮੰਦਰ ਸਾਹਿਬ, ਸ੍ਰੀ ਅੰਮ੍ਰਿਤਸਰ ਦਾ ਰੋਜ਼ਾਨਾ ਹੁਕਮਨਾਮਾ ਪੜ੍ਹੋ। ਤੀਰਾਂ ਨਾਲ ਪਿਛਲੇ ਜਾਂ ਅਗਲੇ ਦਿਨ ਦਾ ਹੁਕਮਨਾਮਾ ਵੇਖੋ, ਜਾਂ ਮਿਤੀ 'ਤੇ ਦਬਾ ਕੇ ੨੦੦੨ ਤੋਂ ਹੁਣ ਤੱਕ ਕੋਈ ਵੀ ਦਿਨ ਚੁਣੋ। ਪਿਛਲੇ ੩੦ ਦਿਨ ਫ਼ੋਨ ਵਿੱਚ ਸੰਭਾਲੇ ਰਹਿੰਦੇ ਹਨ (ਸਿਰਫ਼ ਮਿਤੀ ਅਤੇ ਸ਼ਬਦ), ਇਸ ਲਈ ਇਹ ਬਿਨਾਂ ਇੰਟਰਨੈੱਟ ਵੀ ਖੁੱਲ੍ਹਦੇ ਹਨ। ਅਰਥ, ਉਚਾਰਨ, ਵਿਸ਼ਰਾਮ ਅਤੇ ਅੱਖਰਾਂ ਦਾ ਆਕਾਰ ਤੁਹਾਡੀਆਂ ਡਿਸਪਲੇਅ ਸੈਟਿੰਗਾਂ ਅਨੁਸਾਰ ਹਨ।",
    },
    "calendar": {
      "title": "੯. ਨਾਨਕਸ਼ਾਹੀ ਕੈਲੰਡਰ (ਸ਼੍ਰੋਮਣੀ ਕਮੇਟੀ ਦੀ ਜੰਤਰੀ)",
      "description":
          "Calendar ਟੈਬ ਵਿੱਚ ਸ਼੍ਰੋਮਣੀ ਗੁਰਦੁਆਰਾ ਪ੍ਰਬੰਧਕ ਕਮੇਟੀ ਦੀ ਜੰਤਰੀ ਅਨੁਸਾਰ ਨਾਨਕਸ਼ਾਹੀ ਕੈਲੰਡਰ ਵੇਖੋ, ਦੋਵੇਂ ਤਰੀਕਾਂ ਨਾਲ। ਇਹ ਅੱਜ ਦੇ ਦਿਨ 'ਤੇ ਖੁੱਲ੍ਹਦਾ ਹੈ (ਜਿਵੇਂ ੧੨ ਪੋਹ ੫੫੮) ਅਤੇ ਆਉਣ ਵਾਲੇ ਗੁਰਪੁਰਬ ਅਤੇ ਇਤਿਹਾਸਕ ਦਿਹਾੜੇ ਦਿਖਾਉਂਦਾ ਹੈ। ਉੱਪਰ-ਹੇਠਾਂ ਸਰਕਾ ਕੇ ਨਾਨਕਸ਼ਾਹੀ ਮਹੀਨੇ ਵੇਖੋ: ਹਰ ਮਹੀਨੇ ਵਿੱਚ ਸੰਗਰਾਂਦ, ਪੂਰਨਮਾਸ਼ੀ, ਮੱਸਿਆ ਅਤੇ ਸਾਰੇ ਦਿਨ ਹਨ; ਕਿਸੇ ਦਿਨ 'ਤੇ ਦਬਾ ਕੇ ਉਸ ਦਿਨ ਦੀ ਜਾਣਕਾਰੀ ਵੇਖੋ। ਰੰਗ: ਗੁਰਪੁਰਬ ਸੰਤਰੀ, ਇਤਿਹਾਸਕ ਦਿਹਾੜੇ ਗੂੜ੍ਹਾ ਨੀਲਾ, ਭਗਤ ਸਾਹਿਬਾਨ ਹਰਾ, ਹੋਰ ਦਿਨ ਸਲੇਟੀ। ਫ਼ੋਨ 'ਤੇ ਘੰਟੀ ਦਬਾ ਕੇ ਦੋ ਦਿਨ ਪਹਿਲਾਂ ਅਤੇ ਉਸ ਦਿਨ ਯਾਦ ਪ੍ਰਾਪਤ ਕਰੋ: ਬੰਦ (ਸ਼ੁਰੂ ਵਿੱਚ), ਸਿਰਫ਼ ਗੁਰਪੁਰਬ, ਜਾਂ ਗੁਰਪੁਰਬ, ਇਤਿਹਾਸਕ ਦਿਹਾੜੇ ਅਤੇ ਭਗਤ ਸਾਹਿਬਾਨ। ਕੈਲੰਡਰ ਹਰ ਸਾਲ ਨਵੀਂ ਜੰਤਰੀ ਤੋਂ ਨਵਾਂ ਹੁੰਦਾ ਹੈ ਅਤੇ ਆਪਣੇ ਆਪ ਡਾਊਨਲੋਡ ਹੋ ਜਾਂਦਾ ਹੈ।",
    },
    "backup": {
      "title": "੧੦. ਬੈਕਅੱਪ ਅਤੇ ਵਾਪਸੀ (Backup & Restore)",
      "description":
          "ਆਪਣੇ ਟਰੈਕਰ, ਪ੍ਰਕਰਣ, ਖੋਜਾਂ ਦਾ ਇਤਿਹਾਸ ਅਤੇ ਸੈਟਿੰਗਾਂ (ਟੈਬਾਂ ਦਾ ਕ੍ਰਮ, ਬਾਣੀਆਂ ਦਾ ਕ੍ਰਮ, ਅੱਖਰਾਂ ਦਾ ਆਕਾਰ, ਯਾਦਾਂ) ਸੰਭਾਲ ਕੇ ਰੱਖੋ। ਇਸ ਪੰਨੇ ਦੇ ਉੱਪਰ 'Backup & Restore' ਵਿੱਚ 'Export backup' ਦਬਾਓ: ਇੱਕ ਛੋਟੀ ਫਾਈਲ ਬਣਦੀ ਹੈ, ਜਿਸ ਨੂੰ Google Drive ਵਿੱਚ ਸੰਭਾਲੋ ਜਾਂ WhatsApp / ਈਮੇਲ ਰਾਹੀਂ ਆਪਣੇ ਆਪ ਨੂੰ ਭੇਜੋ। ਐਪ ਦੁਬਾਰਾ ਇੰਸਟਾਲ ਕਰਨ ਤੋਂ ਬਾਅਦ, ਨਵੇਂ ਫ਼ੋਨ ਵਿੱਚ ਜਾਂ ਬ੍ਰਾਊਜ਼ਰ ਵਿੱਚ 'Import backup' ਦਬਾ ਕੇ ਉਹ ਫਾਈਲ ਚੁਣੋ: ਇਸ ਡਿਵਾਈਸ ਦਾ ਡਾਟਾ ਬੈਕਅੱਪ ਵਾਲੇ ਡਾਟੇ ਨਾਲ ਬਦਲ ਜਾਂਦਾ ਹੈ ਅਤੇ ਐਪ ਮੁੜ ਖੁੱਲ੍ਹਦੀ ਹੈ। Android ਵਿੱਚ, ਜੇ ਫ਼ੋਨ ਦੀਆਂ ਸੈਟਿੰਗਾਂ ਵਿੱਚ Google backup ਚਾਲੂ ਹੈ, ਤਾਂ ਫ਼ੋਨ ਆਪਣੇ ਆਪ ਵੀ ਇੱਕ ਕਾਪੀ ਰੱਖਦਾ ਹੈ ਅਤੇ ਐਪ ਦੁਬਾਰਾ ਇੰਸਟਾਲ ਕਰਨ 'ਤੇ ਵਾਪਸ ਲੈ ਆਉਂਦਾ ਹੈ। ਗੁਰਬਾਣੀ ਦੇ ਡਾਟਾਬੇਸ ਬੈਕਅੱਪ ਵਿੱਚ ਨਹੀਂ ਹੁੰਦੇ: ਉਹਨਾਂ ਨੂੰ ਐਪ ਵਿੱਚ ਦੁਬਾਰਾ ਡਾਊਨਲੋਡ ਕਰੋ।",
    },
    "settings": {
      "title": "੧੧. ਟੈਬ ਅਤੇ ਇਸ ਪੰਨੇ ਦੀਆਂ ਸੈਟਿੰਗਾਂ",
      "description":
          "ਹੇਠਾਂ ਦਿੱਤੇ ਕਿਸੇ ਵੀ ਟੈਬ (Search, Banis, Tracker, Calendar, Hukamnama, About) ਨੂੰ ਦਬਾ ਕੇ ਰੱਖੋ ਅਤੇ ਖਿੱਚ ਕੇ ਹੋਰ ਥਾਂ 'ਤੇ ਲੈ ਜਾਓ; ਇਸ ਤਰ੍ਹਾਂ ਟੈਬਾਂ ਦਾ ਆਪਣਾ ਕ੍ਰਮ ਬਣਾਓ (ਕੰਪਿਊਟਰ 'ਤੇ ਟੈਬ ਖੱਬੇ ਪਾਸੇ ਹੁੰਦੇ ਹਨ)। "
          "ਜੇ ਸਾਰੇ ਟੈਬ ਸਕਰੀਨ 'ਤੇ ਨਾ ਆਉਣ, ਤਾਂ ਹੇਠਲੀ ਪੱਟੀ ਨੂੰ ਪਾਸੇ ਵੱਲ ਸਰਕਾਓ, ਜਾਂ ਉਸ ਦੇ ਕਿਨਾਰੇ ਵਾਲੇ ਛੋਟੇ ਤੀਰ ਨੂੰ ਦਬਾਓ। "
          "Text Weight: ਐਪ ਦੀ ਆਪਣੀ ਲਿਖਤ (ਟੈਬ, ਸੂਚੀਆਂ, ਇਹ ਪੰਨਾ) ਲਈ Normal ਜਾਂ Bold; ਗੁਰਬਾਣੀ ਲਈ Normal / Bold ਪੜ੍ਹਨ ਵਾਲੀਆਂ ਸੈਟਿੰਗਾਂ (ਗੀਅਰ ਆਈਕਨ) ਵਿੱਚ ਵੱਖਰਾ ਹੈ। "
          "Night Mode: ਘੱਟ ਰੋਸ਼ਨੀ ਵਿੱਚ ਪੜ੍ਹਨ ਲਈ ਗੂੜ੍ਹੇ ਰੰਗ। "
          "ਫ਼ੋਨ 'ਤੇ Daily Path Reminders ਅਤੇ Offline Voice Search ਇਸ ਪੰਨੇ ਦੇ ਉੱਪਰ ਚਾਲੂ ਜਾਂ ਬੰਦ ਕਰੋ। "
          "ਗੁਰਬਾਣੀ ਡਾਟਾਬੇਸ (ਫ਼ੋਨ): 'Download again' ਨਾਲ ਨਵੀਆਂ ਸੋਧਾਂ ਮਿਲਦੀਆਂ ਹਨ (ਲਗਭਗ 330 MB)। 'Remove Offline Data' ਇਹ ਥਾਂ ਖਾਲੀ ਕਰਦਾ ਹੈ, ਅਤੇ ਜੇ Offline Voice ਡਾਊਨਲੋਡ ਹੈ ਤਾਂ 264 MB ਹੋਰ; ਤੁਹਾਡਾ ਆਪਣਾ ਡਾਟਾ ਸੰਭਲਿਆ ਰਹਿੰਦਾ ਹੈ।",
    },
  };

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isBold = watchAppTextBold(ref);
    final themeMode = ref.watch(themeModeSettingsProvider).value ?? ThemeMode.light;
    final isDark = themeMode == ThemeMode.dark;
    final cs = Theme.of(context).colorScheme;
    final cardColor = isDark ? cs.surfaceContainer : cs.surfaceContainerLowest;
    final tintedCard = isDark ? cs.surfaceContainer : cs.primaryContainer.withValues(alpha: 0.45);

    final walkthroughData = _isPunjabiLanguage ? _walkthroughPunjabi : _walkthroughEnglish;

    return Scaffold(
      appBar: AppBar(
        title: const Text('About Gurbani Sagar'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              // --- 1. TOP ACTION CONTROLS (Bold & Night Mode) ---
              Card(
                color: tintedCard,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: cs.outlineVariant),
                ),
                child: Column(
                  children: [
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
                              'For the app\'s own text (tabs, lists, Tracker, this page). Gurbani has its own Normal / Bold in the reading settings (gear icon).',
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
                    if (ReminderScheduler.isSupported) ...[
                      const Divider(height: 1),
                      _buildRemindersTile(cs, isBold),
                    ],
                    if (WhisperSpeechService.isSupportedPlatform) ...[
                      const Divider(height: 1),
                      _buildVoiceEngineTile(cs, isBold),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Not on the web: there the databases can't be downloaded from here.
              if (!kIsWeb) Card(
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
                        style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant, fontWeight: isBold ? boldWeight : FontWeight.normal),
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
                        child: Text('Download again', style: TextStyle(fontWeight: isBold ? strongBoldWeight : FontWeight.bold)),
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
                      style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant, fontWeight: isBold ? boldWeight : FontWeight.normal),
                    ),
                    onTap: _confirmRemoveDownloadedData,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              _buildBackupCard(cs, cardColor, isBold),

              const SizedBox(height: 32),
              const Divider(),
              const SizedBox(height: 20),

              // --- 2. INTERACTIVE FEATURE WALKTHROUGH ---
              // Large system text: the language switch goes below the title.
              AdaptiveActionRow(
                letterFontSize: 20,
                content: Text(
                      _isPunjabiLanguage ? 'ਐਪ ਦੇ ਫੀਚਰਾਂ ਦੀ ਪੂਰੀ ਜਾਣਕਾਰੀ' : 'Interactive Feature Guide',
                      style: textTheme.titleLarge?.copyWith(
                        color: cs.primary,
                        fontSize: 20,
                        fontWeight: isBold ? strongBoldWeight : FontWeight.bold,
                      ),
                    ),
                // Language Toggle Switch
                action: Container(
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    padding: const EdgeInsets.all(2),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _LangChip(
                          label: 'EN',
                          isSelected: !_isPunjabiLanguage,
                          onTap: () => setState(() => _isPunjabiLanguage = false),
                          isBold: isBold,
                        ),
                        _LangChip(
                          label: 'ਪੰਜਾਬੀ',
                          isSelected: _isPunjabiLanguage,
                          onTap: () => setState(() => _isPunjabiLanguage = true),
                          isBold: isBold,
                        ),
                      ],
                    ),
                  ),
              ),
              const SizedBox(height: 8),
              Text(
                _isPunjabiLanguage 
                    ? 'ਕਿਸੇ ਵੀ ਫੀਚਰ \'ਤੇ ਦਬਾਓ ਅਤੇ ਉਸ ਬਾਰੇ ਪੂਰੀ ਜਾਣਕਾਰੀ ਪੜ੍ਹੋ:'
                    : 'Tap on any feature below to expand and learn how to use it:',
                style: TextStyle(fontSize: 14, color: cs.onSurfaceVariant, fontWeight: isBold ? boldWeight : FontWeight.normal),
              ),
              const SizedBox(height: 16),

              // Accordion List
              Column(
                children: List.generate(_featureKeys.length, (index) {
                  final item = walkthroughData[_featureKeys[index]]!;
                  final isExpanded = _expandedIndex == index;
                  final icon = _featureIcons[index];

                  return Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    elevation: isExpanded ? 2 : 0,
                    color: cardColor,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(
                        color: isExpanded ? cs.secondary : cs.outlineVariant,
                        width: isExpanded ? 1.5 : 1,
                      ),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () {
                        setState(() {
                          _expandedIndex = isExpanded ? -1 : index;
                        });
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: isExpanded ? cs.primary : cs.primaryContainer,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(icon, color: isExpanded ? cs.onPrimary : cs.onPrimaryContainer, size: 24),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Text(
                                    item['title']!,
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: isBold ? strongBoldWeight : FontWeight.bold,
                                      color: isExpanded ? cs.primary : cs.onSurface,
                                    ),
                                  ),
                                ),
                                Icon(
                                  isExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                                  color: isExpanded ? cs.primary : cs.onSurfaceVariant,
                                ),
                              ],
                            ),
                            if (isExpanded) ...[
                              const SizedBox(height: 16),
                              const Divider(height: 1),
                              const SizedBox(height: 16),
                              Text(
                                item['description']!,
                                style: TextStyle(
                                  fontSize: 15.5,
                                  height: 1.6,
                                  fontWeight: isBold ? boldWeight : FontWeight.normal,
                                  color: cs.onSurface,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ),

              const SizedBox(height: 28),
              const Divider(),
              const SizedBox(height: 24),

              // --- 3. WEB APP & APPLE IPHONE (iOS) GUIDE ---
              Card(
                color: tintedCard,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: cs.outlineVariant),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.language, color: cs.primary, size: 28),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Web App & Apple iPhone (iOS) Access',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: isBold ? strongBoldWeight : FontWeight.bold,
                                color: cs.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Gurbani Sagar is fully accessible on any web browser, tablet, or Apple iPhone flawlessly!',
                        style: TextStyle(fontSize: 14.5, height: 1.5, fontWeight: isBold ? boldWeight : FontWeight.normal),
                      ),
                      const SizedBox(height: 16),
                      InkWell(
                        onTap: () async {
                          var launched = false;
                          try {
                            launched = await launchUrl(Uri.parse(_webAppUrl), mode: LaunchMode.externalApplication);
                          } catch (_) {}
                          if (!launched) await _copy(_webAppUrl, 'Link copied to clipboard: $_webAppUrl');
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: isDark ? cs.surfaceContainerHigh : cs.surfaceContainerLowest,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: cs.primary.withValues(alpha: 0.5)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.open_in_new, size: 18, color: cs.primary),
                              const SizedBox(width: 8),
                              Text(
                                'gurbani-sagar.web.app',
                                style: TextStyle(fontSize: 15, fontWeight: appWeight(FontWeight.bold), color: cs.primary),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Apple iPhone (iOS) Installation Guide:',
                        style: TextStyle(fontSize: 15, fontWeight: isBold ? strongBoldWeight : FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      const BulletPoint(text: '1. Open Safari on your iPhone and go to the web link above.'),
                      const BulletPoint(text: '2. Tap the Share button at the bottom of Safari (square icon with arrow 📤).'),
                      const BulletPoint(text: '3. Scroll down and tap "Add to Home Screen" (➕), then tap Add.'),
                      const SizedBox(height: 8),
                      Text(
                        '🎉 Done! Gurbani Sagar will appear as an app icon on your iPhone home screen and work offline just like a native app!',
                        style: TextStyle(fontSize: 14, fontStyle: FontStyle.italic, color: cs.primary, fontWeight: isBold ? boldWeight : FontWeight.normal),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // --- 4. FEEDBACK & CONTACT CARD ---
              Card(
                color: cardColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: cs.outlineVariant),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.email_outlined, color: cs.primary, size: 28),
                          const SizedBox(width: 12),
                          // Expanded: on narrow phones the title wraps instead of overflowing.
                          Expanded(
                            child: Text(
                              'Feedback & Suggestions',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: isBold ? strongBoldWeight : FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Have a suggestion, feedback, or found an issue? Reach out directly to help us improve Gurbani Sagar for the entire Sangat.',
                        style: TextStyle(fontSize: 14.5, height: 1.5, fontWeight: isBold ? boldWeight : FontWeight.normal),
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        children: [
                          ElevatedButton.icon(
                            onPressed: () async {
                              final emailUri = Uri(
                                scheme: 'mailto',
                                path: _email,
                                queryParameters: {'subject': 'Gurbani Sagar Feedback'},
                              );
                              if (await canLaunchUrl(emailUri)) {
                                await launchUrl(emailUri);
                              } else {
                                await _copy(_email, 'Email copied to clipboard: $_email');
                              }
                            },
                            icon: const Icon(Icons.send),
                            label: const Text('Send Email'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: cs.primary,
                              foregroundColor: cs.onPrimary,
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => _copy(_email, 'Email copied: $_email'),
                            icon: const Icon(Icons.copy),
                            label: const Text('Copy Email'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 32),
              const Divider(),
              const SizedBox(height: 24),

              // --- 5. MISSION, CREDITS & FOOTER AT BOTTOM ---
              Text(
                'About Gurbani Sagar',
                style: textTheme.titleLarge?.copyWith(
                  fontSize: 20,
                  fontWeight: isBold ? strongBoldWeight : FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Gurbani Sagar is a labor of love, built to help the global Sangat connect with Gurbani through a high-performance, offline-first experience. Our mission is to provide reliable and respectful access to spiritual wisdom, regardless of internet connectivity.',
                style: TextStyle(
                  fontSize: 15,
                  height: 1.5,
                  fontWeight: isBold ? boldWeight : FontWeight.normal,
                  color: cs.onSurface,
                ),
              ),

              const SizedBox(height: 28),
              Text(
                'Special Thanks & Credits:',
                style: textTheme.titleMedium?.copyWith(
                  fontSize: 18,
                  fontWeight: isBold ? strongBoldWeight : FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Gurbani Sagar is powered by the open-source Gurbani dataset provided by the BaniDB Team & Khalis Foundation. We are deeply grateful for their pioneering work in digital Gurbani preservation.',
                style: TextStyle(
                  fontSize: 14,
                  height: 1.5,
                  color: cs.onSurfaceVariant,
                  fontWeight: isBold ? boldWeight : FontWeight.normal,
                ),
              ),
              const SizedBox(height: 12),
              BulletPoint(text: 'The BaniDB Team & Khalis Foundation for their dedication to digital Gurbani preservation.', isBold: isBold),
              BulletPoint(
                text: 'Shiromani Gurdwara Parbandhak Committee (SGPC): the Nanakshahi calendar follows its Jantri; '
                    'the daily Hukamnama is from Sri Harmandir Sahib, Sri Amritsar.',
                isBold: isBold,
              ),

              const SizedBox(height: 48),
              Center(
                child: Text(
                  'May this small tool be a companion on your spiritual journey.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodySmall?.copyWith(
                    fontSize: 14,
                    fontStyle: FontStyle.italic,
                    fontWeight: isBold ? boldWeight : FontWeight.normal,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              // App version, e.g. "Version 1.0.1 (16)": helps when someone reports a problem.
              Center(
                child: FutureBuilder<PackageInfo>(
                  future: _packageInfo,
                  builder: (context, snap) {
                    final info = snap.data;
                    if (info == null) return const SizedBox.shrink();
                    final build = info.buildNumber.isEmpty ? '' : ' (${info.buildNumber})';
                    return SelectableText(
                      'Version ${info.version}$build',
                      style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant, fontWeight: isBold ? boldWeight : FontWeight.normal),
                    );
                  },
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  static const _webAppUrl = 'https://gurbani-voice-searcher.web.app';
  static const _email = 'hempreetsingh001@gmail.com';

  /// Guide sections in display order, with their icons.
  static const _featureKeys = [
    'search', 'reading', 'prakaran', 'nitnem', 'sggs', 'tracker', 'reminders', 'hukamnama', 'calendar', 'backup', 'settings',
  ];
  static const _featureIcons = [
    Icons.search,
    Icons.menu_book,
    Icons.folder_special,
    Icons.auto_stories,
    Icons.import_contacts,
    Icons.track_changes,
    Icons.notifications_active_outlined,
    Icons.wb_sunny_outlined,
    Icons.calendar_month_outlined,
    Icons.settings_backup_restore,
    Icons.tune,
  ];

  /// Copies [text] and confirms it in a SnackBar.
  Future<void> _copy(String text, String message) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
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
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(20),
            ),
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
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(context),
                    ),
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
    final onlineName = isAndroid ? 'Google' : 'Apple';
    final status = !isWhisper
        ? (isAndroid && modelReady
            ? 'Off: using Google voice recognition. Without internet, offline voice search is used automatically.'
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
                decoration: BoxDecoration(
                  color: cs.secondaryContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Beta: offline voice search is slower and may sometimes mishear. '
                  'Online voice search is more reliable.',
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
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Offline voice is downloading. It turns on when the download is complete.'),
        ));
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
          subtitle: Text(
            'A gentle reminder with a Tukk of Gurbani: $times. Tap it to open the Bani.',
            style: small,
          ),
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
                    label: Text('Export backup', style: TextStyle(fontWeight: isBold ? strongBoldWeight : FontWeight.bold)),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: _backupBusy ? null : _importBackup,
                  icon: const Icon(Icons.restore),
                  label: Text('Import backup', style: TextStyle(fontWeight: isBold ? strongBoldWeight : FontWeight.bold)),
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
      messenger.showSnackBar(SnackBar(
        content: Text(kIsWeb
            ? 'Backup downloaded (${backupFileName(now)}). Keep it somewhere safe.'
            : 'Backup made: ${backupFileName(now)}. Keep it somewhere safe (e.g. Google Drive).'),
      ));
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

    final made = backup.createdAt == null ? '' : ' made on ${DateFormat('d MMM yyyy, HH:mm').format(backup.createdAt!)}';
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

class _LangChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;
  final bool isBold;

  const _LangChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
    required this.isBold,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? cs.secondary : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            color: isSelected ? cs.onSecondary : cs.onSurfaceVariant,
            fontWeight: isBold || isSelected ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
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
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ],
    );
  }
}

class BulletPoint extends StatelessWidget {
  final String text;
  final bool isBold;

  const BulletPoint({super.key, required this.text, this.isBold = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, left: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('• ', style: TextStyle(fontWeight: appWeight(FontWeight.bold), color: Theme.of(context).colorScheme.secondary)),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: isBold ? boldWeight : FontWeight.normal,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
