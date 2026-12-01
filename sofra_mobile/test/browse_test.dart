import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:sofra_mobile/screens/menu/menu_item_detail_screen.dart';
import 'package:sofra_mobile/services/api_client.dart';
import 'package:sofra_mobile/services/interaction_service.dart';
import 'package:sofra_mobile/services/recommendation_service.dart';
import 'package:sofra_mobile/services/review_service.dart';
import 'package:sofra_mobile/theme/app_theme.dart';
import 'package:sofra_mobile/widgets/favorite_button.dart';

import 'support/fakes.dart';
import 'support/menu_fixtures.dart';
import 'support/order_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('detalji jela bez prijave nemaju korpu, omiljena ni biljezenje pregleda, nego poziv na prijavu', (
    tester,
  ) async {
    final api = ApiClient(
      tokenStore: newTokenStore(),
      client: MockClient(
        (request) async => request.url.path.endsWith('/pairs') ? jsonResponse([]) : jsonResponse(pagedJson([])),
      ),
    );
    final interactions = RecordingInteractions();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider(create: (_) => ReviewService(api)),
          Provider(create: (_) => RecommendationService(api)),
          Provider<InteractionService>.value(value: interactions),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: MenuItemDetailScreen(item: testMenuItem(), browseOnly: true),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Ćevapi u somunu'), findsOneWidget);
    expect(find.text('Prijavi se'), findsOneWidget);
    expect(find.text('Dodaj u korpu'), findsNothing);
    expect(find.byType(FavoriteButton), findsNothing);
    expect(find.widgetWithText(TextField, 'Napomena za ovo jelo (opcionalno)'), findsNothing);
    expect(interactions.calls, isEmpty, reason: 'pregled bez prijave se ne belezi kao signal za preporuke');
  });
}
