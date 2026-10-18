import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sofra_mobile/models/api_exception.dart';
import 'package:sofra_mobile/utils/form_submit_mixin.dart';
import 'package:sofra_mobile/widgets/app_dialog.dart';
import 'package:sofra_mobile/widgets/app_dropdown.dart';
import 'package:sofra_mobile/widgets/app_text_field.dart';

/// Ekran-proba za FormSubmitMixin: dugme salje formu, a akcija baca zadanu gresku.
class _Probe extends StatefulWidget {
  const _Probe({required this.error, this.messageField});

  final ApiException error;
  final String? messageField;

  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> with FormSubmitMixin<_Probe> {
  final _controller = TextEditingController(text: 'x');

  @override
  Widget build(BuildContext context) {
    return Form(
      key: formKey,
      child: Column(
        children: [
          AppTextField(label: 'Kod', controller: _controller, serverErrors: errorsFor('Code')),
          if (formError != null) Text('FORMA: $formError'),
          TextButton(
            onPressed: () => submitForm(() async => throw widget.error, messageField: widget.messageField),
            child: const Text('Posalji'),
          ),
        ],
      ),
    );
  }
}

void main() {
  Widget host(Widget child) => MaterialApp(home: Scaffold(body: child));

  group('AppTextField', () {
    testWidgets('greska servera stoji ispod polja i nestaje cim korisnik izmijeni tekst', (tester) async {
      final controller = TextEditingController(text: 'mobile');
      final errors = ["Korisničko ime 'mobile' je zauzeto."];
      await tester.pumpWidget(
        host(AppTextField(label: 'Korisničko ime', controller: controller, serverErrors: errors)),
      );
      expect(find.text(errors.single), findsOneWidget);

      await tester.enterText(find.byType(TextFormField), 'mobile2');
      await tester.pump();

      expect(find.text(errors.single), findsNothing);
    });

    testWidgets('polje lozinke ima prikaz/skrivanje i ne hvata fokus tipkom "Dalje"', (tester) async {
      await tester.pumpWidget(host(AppTextField(label: 'Lozinka', controller: TextEditingController(), obscure: true)));

      expect(tester.widget<TextField>(find.byType(TextField)).obscureText, isTrue);
      await tester.tap(find.byTooltip('Prikaži lozinku'));
      await tester.pump();
      expect(tester.widget<TextField>(find.byType(TextField)).obscureText, isFalse);
      expect(find.ancestor(of: find.byType(IconButton), matching: find.byType(ExcludeFocus)), findsOneWidget);
    });
  });

  group('FormSubmitMixin', () {
    testWidgets('validacijska greska polja ide ispod polja, ne u formu', (tester) async {
      const error = ApiException(
        'Provjerite unesene podatke.',
        statusCode: 422,
        fieldErrors: {
          'Code': ['Kod se sastoji od 6 cifara.'],
        },
      );
      await tester.pumpWidget(host(const _Probe(error: error)));

      await tester.tap(find.text('Posalji'));
      await tester.pump();

      expect(find.text('Kod se sastoji od 6 cifara.'), findsOneWidget);
      expect(find.textContaining('FORMA'), findsNothing);
    });

    testWidgets('poruka bez polja ide u formu, a sa messageField ispod tog polja', (tester) async {
      const error = ApiException('Kod je nevažeći ili je istekao.', statusCode: 400);

      await tester.pumpWidget(host(const _Probe(error: error)));
      await tester.tap(find.text('Posalji'));
      await tester.pump();
      expect(find.text('FORMA: Kod je nevažeći ili je istekao.'), findsOneWidget);

      await tester.pumpWidget(host(const _Probe(error: error, messageField: 'Code')));
      await tester.tap(find.text('Posalji'));
      await tester.pump();
      expect(find.text('Kod je nevažeći ili je istekao.'), findsOneWidget);
      expect(find.textContaining('FORMA'), findsNothing);
    });

    testWidgets('prekid mreze nikad ne zavrsi pod poljem (messageField se ignorise)', (tester) async {
      const error = ApiException('Nije moguće povezati se sa serverom. Provjerite konekciju.');

      await tester.pumpWidget(host(const _Probe(error: error, messageField: 'Code')));
      await tester.tap(find.text('Posalji'));
      await tester.pump();

      expect(find.text('FORMA: Nije moguće povezati se sa serverom. Provjerite konekciju.'), findsOneWidget);
    });
  });

  testWidgets('AppDropdown: dugacak naziv stavke se skracuje elipsom, bez RenderFlex overflow-a', (tester) async {
    await tester.pumpWidget(
      host(
        SizedBox(
          width: 180,
          child: AppDropdown<int>(
            label: 'Kategorija',
            value: 1,
            options: const [
              DropdownOption(1, 'Veoma dugacak naziv kategorije jela koji ne staje u uzak ekran telefona'),
              DropdownOption(2, 'Kratko'),
            ],
            onChanged: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('AppDialog: "X" gore desno zatvara dijalog', (tester) async {
    String? result = 'nije zatvoreno';
    await tester.pumpWidget(
      host(
        Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await showDialog<String>(
              context: context,
              builder: (_) => const AppDialog(title: 'Odjava', content: Text('Želite li se odjaviti?')),
            ),
            child: const Text('Otvori'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Otvori'));
    await tester.pumpAndSettle();
    expect(find.text('Odjava'), findsOneWidget);

    await tester.tap(find.byTooltip('Zatvori'));
    await tester.pumpAndSettle();

    expect(find.text('Odjava'), findsNothing);
    expect(result, isNull);
  });
}
