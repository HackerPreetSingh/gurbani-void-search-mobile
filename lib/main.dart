import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app_restart.dart';
import 'app/gurbani_search_app.dart';

/// Release builds stay quiet: print() and debugPrint() lines reach the device
/// log only in debug builds. To see them in a release build (e.g. VOICE_TIMING
/// on a test phone), build with --dart-define=RELEASE_LOGS=true.
const bool _logsEnabled = kDebugMode || bool.fromEnvironment('RELEASE_LOGS');

void main() {
  runZoned(
    () {
      WidgetsFlutterBinding.ensureInitialized();
      print('[GURBANI_LOG] App main entry point triggered');
      // AppRestart: a restored backup reloads the whole app (fresh ProviderScope).
      runApp(const AppRestart(child: ProviderScope(child: GurbaniSearchApp())));
    },
    zoneSpecification: ZoneSpecification(
      print: (self, parent, zone, line) {
        if (_logsEnabled) parent.print(zone, line);
      },
    ),
  );
}
