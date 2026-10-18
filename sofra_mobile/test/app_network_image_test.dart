import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sofra_mobile/widgets/app_network_image.dart';

void main() {
  Widget host(Widget child) => MaterialApp(home: Scaffold(body: child));

  testWidgets('bez slike prikazuje zamjensku ikonu', (tester) async {
    await tester.pumpWidget(host(const AppNetworkImage(url: null, width: 96, height: 96)));

    expect(find.byIcon(Icons.restaurant), findsOneWidget);
  });

  testWidgets('slika preko cijele sirine (double.infinity) se gradi bez greske', (tester) async {
    await tester.pumpWidget(
      host(const AppNetworkImage(url: '/images/seed/news/x.png', width: double.infinity, height: 140)),
    );

    expect(tester.takeException(), isNull);
  });
}
