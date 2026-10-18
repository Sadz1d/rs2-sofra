import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sofra_mobile/models/api_exception.dart';
import 'package:sofra_mobile/models/paged_result.dart';
import 'package:sofra_mobile/utils/paged_list_controller.dart';
import 'package:sofra_mobile/widgets/paged_list_view.dart';

PagedResult<int> _page(int page, int pageSize, int total) {
  final start = (page - 1) * pageSize;
  final end = (start + pageSize).clamp(0, total);
  return PagedResult(items: [for (var i = start; i < end; i++) i], totalCount: total, page: page, pageSize: pageSize);
}

void main() {
  group('PagedListController', () {
    test('prva stranica, pa dohvat sljedecih do kraja', () async {
      final controller = PagedListController<int>(fetch: (page, size) async => _page(page, size, 5), pageSize: 2);

      await controller.refresh();
      expect(controller.items, [0, 1]);
      expect(controller.hasMore, isTrue);

      await controller.loadMore();
      await controller.loadMore();
      expect(controller.items, [0, 1, 2, 3, 4]);
      expect(controller.hasMore, isFalse);

      await controller.loadMore();
      expect(controller.items.length, 5);
    });

    test('odgovor zastarjelog upita se odbacuje (brza promjena pretrage)', () async {
      final slow = Completer<PagedResult<int>>();
      var query = 'a';
      final controller = PagedListController<int>(
        fetch: (page, size) =>
            query == 'a' ? slow.future : Future.value(PagedResult(items: [99], totalCount: 1, page: 1, pageSize: size)),
      );

      final first = controller.refresh(clear: true);
      query = 'b';
      await controller.refresh(clear: true);
      slow.complete(_page(1, 20, 3));
      await first;

      expect(controller.items, [99]);
    });

    test('greska prve stranice se pamti, a ponovni pokusaj je ispravlja', () async {
      var fail = true;
      final controller = PagedListController<int>(
        fetch: (page, size) async {
          if (fail) throw const ApiException('Nije moguće povezati se sa serverom.');
          return _page(page, size, 1);
        },
      );

      await controller.refresh();
      expect(controller.error, 'Nije moguće povezati se sa serverom.');
      expect(controller.items, isEmpty);

      fail = false;
      await controller.refresh(clear: true);
      expect(controller.error, isNull);
      expect(controller.items, [0]);
    });

    test('osvjezavanje bez clear zadrzava stare stavke ako zahtjev padne', () async {
      var fail = false;
      final controller = PagedListController<int>(
        fetch: (page, size) async {
          if (fail) throw const ApiException('Server ne odgovara.');
          return _page(page, size, 3);
        },
      );
      await controller.refresh();

      fail = true;
      await controller.refresh();

      expect(controller.items, [0, 1, 2]);
      expect(controller.error, 'Server ne odgovara.');
    });

    test('greska pri dohvatu sljedece stranice ne gubi prikazane stavke', () async {
      final controller = PagedListController<int>(
        fetch: (page, size) async {
          if (page == 2) throw const ApiException('Server ne odgovara.');
          return _page(page, size, 6);
        },
        pageSize: 3,
      );
      await controller.refresh();

      await controller.loadMore();

      expect(controller.items, [0, 1, 2]);
      expect(controller.loadMoreError, 'Server ne odgovara.');
      expect(controller.hasMore, isTrue);
    });
  });

  group('PagedListView', () {
    Future<void> pump(WidgetTester tester, PagedListController<int> controller, {String empty = 'Nema stavki.'}) {
      return tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PagedListView<int>(
              controller: controller,
              emptyMessage: empty,
              itemBuilder: (context, item, index) => SizedBox(height: 80, child: Text('Stavka $item')),
            ),
          ),
        ),
      );
    }

    testWidgets('prikazuje ucitavanje, a zatim praznu listu', (tester) async {
      final gate = Completer<PagedResult<int>>();
      final controller = PagedListController<int>(fetch: (_, _) => gate.future);
      await pump(tester, controller);
      unawaited(controller.refresh());
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      gate.complete(PagedResult(items: const [], totalCount: 0, page: 1, pageSize: 20));
      await tester.pumpAndSettle();
      expect(find.text('Nema stavki.'), findsOneWidget);
    });

    testWidgets('greska prve stranice ima dugme za ponovni pokusaj', (tester) async {
      var fail = true;
      final controller = PagedListController<int>(
        fetch: (page, size) async {
          if (fail) throw const ApiException('Nije moguće povezati se sa serverom.');
          return _page(page, size, 1);
        },
      );
      await pump(tester, controller);
      await controller.refresh();
      await tester.pumpAndSettle();
      expect(find.text('Nije moguće povezati se sa serverom.'), findsOneWidget);

      fail = false;
      await tester.tap(find.text('Pokušaj ponovo'));
      await tester.pumpAndSettle();

      expect(find.text('Stavka 0'), findsOneWidget);
    });

    testWidgets('skrolanje do kraja dohvata sljedecu stranicu (beskonacni skrol)', (tester) async {
      final fetched = <int>[];
      final controller = PagedListController<int>(
        fetch: (page, size) async {
          fetched.add(page);
          return _page(page, size, 30);
        },
        pageSize: 10,
      );
      await pump(tester, controller);
      await controller.refresh();
      await tester.pumpAndSettle();
      expect(fetched, [1]);

      await tester.drag(find.byType(CustomScrollView), const Offset(0, -2000));
      await tester.pumpAndSettle();

      expect(fetched, contains(2));
      expect(controller.items.length, greaterThanOrEqualTo(20));
    });

    testWidgets('kratka prva stranica sama trazi sljedecu dok ne popuni ekran', (tester) async {
      final controller = PagedListController<int>(fetch: (page, size) async => _page(page, size, 4), pageSize: 2);
      await pump(tester, controller);
      await controller.refresh();
      await tester.pumpAndSettle();

      expect(controller.items, [0, 1, 2, 3]);
    });
  });
}
