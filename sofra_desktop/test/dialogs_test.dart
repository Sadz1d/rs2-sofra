import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Svaki dijalog mora imati "X" gore desno - to daje AppDialog. Direktan AlertDialog bi to propustio.
void main() {
  test('nijedan dijalog ne zaobilazi AppDialog', () {
    final offenders = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      if (entity.path.replaceAll(r'\', '/').endsWith('widgets/app_dialog.dart')) continue;
      final source = entity.readAsStringSync();
      if (source.contains('AlertDialog(') || source.contains('SimpleDialog(') || source.contains(' Dialog(')) {
        offenders.add(entity.path);
      }
    }
    expect(offenders, isEmpty, reason: 'Koristite AppDialog umjesto AlertDialog/SimpleDialog/Dialog.');
  });
}
