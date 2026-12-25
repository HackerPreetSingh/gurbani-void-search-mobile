import 'package:flutter_test/flutter_test.dart';
import 'package:gurbani_voice_search/app/router/app_router.dart';
import 'package:gurbani_voice_search/app/shell/tab_order.dart';

void main() {
  test('default order: Search, Banis, Hukamnama, Calendar, Tracker, About', () {
    expect(resolveTabOrder(null), [
      AppRoute.search,
      AppRoute.nitnem,
      AppRoute.hukamnama,
      AppRoute.calendar,
      AppRoute.tracker,
      AppRoute.about,
    ]);
  });

  test('stored order is cleaned: unknown dropped, doubles once, missing tabs at the end', () {
    expect(
      resolveTabOrder(['/about', '/old', '/', '/about', '/nitnem']),
      ['/about', '/', '/nitnem', AppRoute.hukamnama, AppRoute.calendar, AppRoute.tracker],
    );
  });

  test('an order saved before the Calendar tab existed gets it at the end', () {
    final saved = [AppRoute.tracker, AppRoute.search, AppRoute.nitnem, AppRoute.hukamnama, AppRoute.about];
    expect(resolveTabOrder(saved), [...saved, AppRoute.calendar]);
  });

  test('drag Hukamnama to the end', () {
    expect(moveTab(defaultTabOrder, 2, 5), [
      AppRoute.search,
      AppRoute.nitnem,
      AppRoute.calendar,
      AppRoute.tracker,
      AppRoute.about,
      AppRoute.hukamnama,
    ]);
  });

  test('drag About to the front; bad moves change nothing', () {
    expect(moveTab(defaultTabOrder, 5, 0).first, AppRoute.about);
    expect(moveTab(defaultTabOrder, 1, 1), defaultTabOrder);
    expect(moveTab(defaultTabOrder, 7, 0), defaultTabOrder);
  });
}
