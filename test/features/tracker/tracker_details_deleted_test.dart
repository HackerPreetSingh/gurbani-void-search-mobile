import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gurbani_voice_search/features/tracker/domain/models/tracker_models.dart';
import 'package:gurbani_voice_search/features/tracker/presentation/tracker_details_page.dart';
import 'package:gurbani_voice_search/features/tracker/presentation/tracker_view_model.dart';
import 'package:material_ui/material_ui.dart';

class _NoTrackers extends TrackerViewModel {
  @override
  Future<List<TrackerGoal>> build() async => const [];
}

/// Right after "Delete", the list no longer has the Tracker while its page is
/// still closing: the page shows nothing, not "Bad state: No element".
void main() {
  testWidgets('details page of a just-deleted Tracker shows no error', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [trackerViewModelProvider.overrideWith(_NoTrackers.new)],
      child: const MaterialApp(home: TrackerDetailsPage(trackerId: 'gone')),
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.textContaining('No element'), findsNothing);
    expect(find.textContaining('Error'), findsNothing);
  });
}
