import 'package:flutter_test/flutter_test.dart';
import 'package:gurbani_voice_search/app/router/app_router.dart';
import 'package:gurbani_voice_search/app/shell/tab_order.dart';

void main() {
  test('default order: Search, Banis, Tracker, Calendar, Hukamnama, About', () {
    expect(resolveTabOrder(null), [
      AppRoute.search,
      AppRoute.nitnem,
      AppRoute.tracker,
      AppRoute.calendar,
      AppRoute.hukamnama,
      AppRoute.about,
    ]);
  });

  test('stored order is cleaned: unknown dropped, doubles once, missing tabs at the end', () {
    expect(
      resolveTabOrder(['/about', '/old', '/', '/about', '/nitnem']),
      ['/about', '/', '/nitnem', AppRoute.tracker, AppRoute.calendar, AppRoute.hukamnama],
    );
  });

  test('an order saved before the Calendar tab existed gets it at the end', () {
    final saved = [AppRoute.tracker, AppRoute.search, AppRoute.nitnem, AppRoute.hukamnama, AppRoute.about];
    expect(resolveTabOrder(saved), [...saved, AppRoute.calendar]);
  });

  test('an order saved with an older default (or none) starts from the new default once', () {
    final own = [AppRoute.about, AppRoute.search, AppRoute.nitnem, AppRoute.hukamnama, AppRoute.calendar, AppRoute.tracker];
    expect(tabOrderFor(own, 0), defaultTabOrder);
    expect(tabOrderFor(null, 0), defaultTabOrder);
    // After the reset the user's own order is kept again.
    expect(tabOrderFor(own, tabOrderVersion), own);
    expect(tabOrderFor(null, tabOrderVersion), defaultTabOrder);
  });

  test('drag Tracker to the end', () {
    expect(moveTab(defaultTabOrder, 2, 5), [
      AppRoute.search,
      AppRoute.nitnem,
      AppRoute.calendar,
      AppRoute.hukamnama,
      AppRoute.about,
      AppRoute.tracker,
    ]);
  });

  test('drag About to the front; bad moves change nothing', () {
    expect(moveTab(defaultTabOrder, 5, 0).first, AppRoute.about);
    expect(moveTab(defaultTabOrder, 1, 1), defaultTabOrder);
    expect(moveTab(defaultTabOrder, 7, 0), defaultTabOrder);
  });
}
