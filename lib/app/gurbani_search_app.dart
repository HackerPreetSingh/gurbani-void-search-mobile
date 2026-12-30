import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/di/core_providers.dart';
import '../features/calendar/presentation/calendar_reminders_notifier.dart';
import '../features/reminders/presentation/daily_reminders_notifier.dart';
import '../features/settings/presentation/display_settings_notifier.dart';
import 'theme/app_theme.dart';
import 'welcome/welcome_overlay.dart';

class GurbaniSearchApp extends ConsumerStatefulWidget {
  const GurbaniSearchApp({super.key});

  @override
  ConsumerState<GurbaniSearchApp> createState() => _GurbaniSearchAppState();
}

class _GurbaniSearchAppState extends ConsumerState<GurbaniSearchApp> {
  @override
  void initState() {
    super.initState();
    // Daily Path reminders: open a tapped reminder's Bani, keep them scheduled.
    WidgetsBinding.instance.addPostFrameCallback((_) => startDailyReminders(ref));
    // Calendar reminders (Gurpurabs, 3 days ahead): same, for the Calendar tab.
    WidgetsBinding.instance.addPostFrameCallback((_) => startCalendarReminders(ref));
  }

  @override
  Widget build(BuildContext context) {
    final boldness = ref.watch(textBoldnessProvider).value ?? TextBoldness.normal;
    final themeMode = ref.watch(themeModeSettingsProvider).value ?? ThemeMode.light;

    return MaterialApp.router(
      title: 'Gurbani Sagar',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(boldness: boldness),
      darkTheme: AppTheme.dark(boldness: boldness),
      themeMode: themeMode,
      routerConfig: ref.watch(appRouterProvider),
      // The welcome screen covers the app while it loads, then fades away.
      builder: (context, child) => WelcomeOverlay(child: child ?? const SizedBox.shrink()),
    );
  }
}
