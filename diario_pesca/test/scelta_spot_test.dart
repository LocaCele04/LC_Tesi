import 'package:diario_pesca/models/territorio/spot.dart';
import 'package:diario_pesca/ui/widgets/scelta_spot.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Molti spot di fantasia, come in un diario di qualche anno.
final _spot = [
  for (var i = 0; i < 300; i++)
    Spot(nome: 'Spot ${i.toString().padLeft(3, '0')}', ambiente: 'Torrente', categoriaNome: 'Valle ${i % 7}'),
  const Spot(nome: 'Riva Bassa', ambiente: 'Lago', categoriaNome: 'Laghi alti'),
];

void main() {
  Spot? scelto;

  Future<void> apri(WidgetTester tester) async {
    scelto = null;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async => scelto = await scegliSpot(context, _spot, attuale: 'Spot 000'),
            child: const Text('Apri'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('Apri'));
    await tester.pumpAndSettle();
  }

  group('Scelta dello spot', () {
    testWidgets('con centinaia di spot costruisce solo le righe visibili', (tester) async {
      await apri(tester);

      expect(find.text('Spot 000'), findsOneWidget);
      expect(find.byIcon(Icons.check), findsOneWidget); // lo spot già scelto
      expect(find.text('Spot 299'), findsNothing);
      expect(find.byType(ListTile).evaluate().length, lessThan(40));
    });

    testWidgets('la ricerca guarda nome, categoria e ambiente; toccando si sceglie', (tester) async {
      await apri(tester);

      await tester.enterText(find.byType(TextField), 'lago');
      await tester.pumpAndSettle();
      expect(find.byType(ListTile), findsOneWidget);
      expect(find.text('Laghi alti · Lago'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'nessuno così');
      await tester.pumpAndSettle();
      expect(find.text('Nessuno spot trovato.'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'riva');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Riva Bassa'));
      await tester.pumpAndSettle();
      expect(scelto?.nome, 'Riva Bassa');
    });

    test('prima i nomi, poi le categorie, infine gli ambienti', () {
      // Dati di fantasia, in ordine alfabetico come nell'elenco
      const elenco = [
        Spot(nome: 'Abetina', ambiente: 'Torrente', categoriaNome: 'Val Taleggio'),
        Spot(nome: 'Borgo Giovine', ambiente: 'Torrente', categoriaNome: 'Valle'),
        Spot(nome: 'Giongo', ambiente: 'Torrente', categoriaNome: 'Valle'),
        Spot(nome: 'Ponte', ambiente: 'Gionchiaia', categoriaNome: 'Valle'),
        Spot(nome: 'Roccolo', ambiente: 'Torrente', categoriaNome: 'Val Taleggio'),
        Spot(nome: 'Sasso', ambiente: 'Lago', categoriaNome: 'Valle'),
      ];

      expect(cercaSpot(elenco, ' GIO ').map((s) => s.nome), [
        'Giongo', // il nome inizia con "gio"
        'Borgo Giovine', // il nome contiene "gio"
        'Abetina', 'Roccolo', // categoria Val Taleggio
        'Ponte', // ambiente
      ]);
      expect(cercaSpot(elenco, ''), elenco);
      expect(cercaSpot(elenco, 'xyz'), isEmpty);
    });
  });
}
