import 'package:flutter_test/flutter_test.dart';
import 'package:sofra_mobile/providers/menu_shortcut.dart';

void main() {
  test('precica javlja promjenu i filter se preuzima samo jednom', () {
    final shortcut = MenuShortcut();
    var notified = 0;
    shortcut.addListener(() => notified++);

    shortcut.open(search: '  ćevapi ', categoryId: 5);

    expect(notified, 1);
    final filter = shortcut.takePending();
    expect((filter?.search, filter?.categoryId), ('ćevapi', 5));
    expect(shortcut.takePending(), isNull);
  });
}
