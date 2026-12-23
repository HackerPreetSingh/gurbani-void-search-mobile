import 'package:flutter_test/flutter_test.dart';
import 'package:gurbani_voice_search/app/router/app_router.dart';
import 'package:gurbani_voice_search/app/shell/tab_order.dart';

void main() {
  test('default order: Search, Banis, Hukamnama, Tracker, About', () {
    expect(resolveTabOrder(null),
        [AppRoute.search, AppRoute.nitnem, AppRoute.hukamnama, AppRoute.tracker, AppRoute.about]);
  });

  test('stored order is cleaned: unknown dropped, doubles once, missing tabs at the end', () {
    expect(
      resolveTabOrder(['/about', '/old', '/', '/about', '/nitnem']),
      ['/about', '/', '/nitnem', AppRoute.hukamnama, AppRoute.tracker],
    );
  });

  test('drag Hukamnama to the end', () {
    expect(moveTab(defaultTabOrder, 2, 4),
        [AppRoute.search, AppRoute.nitnem, AppRoute.tracker, AppRoute.about, AppRoute.hukamnama]);
  });

  test('drag About to the front; bad moves change nothing', () {
    expect(moveTab(defaultTabOrder, 4, 0).first, AppRoute.about);
    expect(moveTab(defaultTabOrder, 1, 1), defaultTabOrder);
    expect(moveTab(defaultTabOrder, 7, 0), defaultTabOrder);
  });
}
