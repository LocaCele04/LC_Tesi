import 'package:diario_pesca/models/territorio/altitudine_spot.dart';
import 'package:diario_pesca/models/territorio/coordinata.dart';
import 'package:diario_pesca/models/territorio/divieto.dart';
import 'package:diario_pesca/models/territorio/spot.dart';
import 'package:diario_pesca/ui/mappa/mappa_screen.dart';
import 'package:diario_pesca/ui/state/mappa_state.dart';
import 'package:diario_pesca/ui/state/scheda_spot_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Nessun divieto, senza database.
class _DivietiFinti extends DivietiNotifier {
  @override
  Future<List<Divieto>> build() async => const [];
}

// Spot e coordinate di fantasia.
const _spot = [
  Spot(
    nome: 'Valbrina',
    ambiente: 'Torrente',
    categoriaNome: 'Valle',
    coordinate: [
      Coordinata(ordine: 0, latitudine: 45.10, longitudine: 9.10),
      Coordinata(ordine: 1, latitudine: 45.11, longitudine: 9.12),
    ],
  ),
  Spot(
    nome: 'Riva Bassa',
    ambiente: 'Lago',
    categoriaNome: 'Laghi alti',
    coordinate: [Coordinata(ordine: 0, latitudine: 45.30, longitudine: 9.40)],
  ),
  Spot(nome: 'Senza punti', ambiente: 'Torrente', categoriaNome: 'Valle'),
];

Widget _app({List<Spot> spot = _spot}) => ProviderScope(
      overrides: [
        spotSullaMappaProvider.overrideWith((ref) async => spot),
        divietiProvider.overrideWith(_DivietiFinti.new),
        // Nessuna tessera scaricata durante i test
        tessereAttiveProvider.overrideWithValue(false),
        // Altitudine già calcolata solo per Riva Bassa
        altitudineSalvataProvider.overrideWith(
          (ref, nome) async =>
              nome == 'Riva Bassa' ? const AltitudineSpot(altitudine: 1240, minima: 1240, massima: 1240) : null,
        ),
      ],
      retry: (tentativo, errore) => null,
      child: const MaterialApp(home: MappaScreen()),
    );

/// Apre la ricerca, scrive [testo] e tocca lo spot [nome].
Future<void> _cerca(WidgetTester tester, String testo, String nome) async {
  await tester.tap(find.byTooltip('Cerca uno spot'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField), testo);
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(ListTile, nome));
  await tester.pumpAndSettle();
}

/// Lascia scadere i timer (salvataggio dell'inquadratura, messaggi) prima
/// della fine del test.
Future<void> _attendiTimer(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
}

void main() {
  group('MappaScreen - Cerca uno spot', () {
    testWidgets('scegliendo uno spot dall\'elenco si apre il suo pannello', (tester) async {
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();

      await _cerca(tester, 'riva', 'Riva Bassa');

      // Il pannello dello spot, come toccandone la linea
      expect(find.text('Laghi alti · Lago'), findsOneWidget);
      expect(find.text('Registra pescata qui'), findsOneWidget);
      expect(find.text('Dettagli'), findsOneWidget);
      expect(find.text('Altitudine circa 1240 m'), findsOneWidget);
      // Nessun avviso: lo spot si vede
      expect(find.byType(SnackBar), findsNothing);
      await _attendiTimer(tester);
    });

    testWidgets('uno spot nascosto dai filtri lo dice e offre di toglierli', (tester) async {
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      final container = ProviderScope.containerOf(tester.element(find.byType(MappaScreen)));
      container.read(vistaMappaProvider.notifier).mostraAmbiente('Lago', false);
      await tester.pumpAndSettle();

      await _cerca(tester, 'riva', 'Riva Bassa');
      expect(find.text('"Riva Bassa" è nascosto dai filtri.'), findsOneWidget);

      // Chiuso il pannello, si tolgono i filtri dal messaggio
      Navigator.of(tester.element(find.text('Dettagli'))).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Togli i filtri'));
      await tester.pumpAndSettle();
      expect(container.read(vistaMappaProvider).filtriAttivi, isFalse);
      await _attendiTimer(tester);
    });

    testWidgets('uno spot senza punti lo dice', (tester) async {
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();

      await _cerca(tester, 'senza', 'Senza punti');
      expect(find.text('"Senza punti" non ha punti sulla mappa.'), findsOneWidget);
      await _attendiTimer(tester);
    });
  });

  group('MappaScreen - Primo avvio', () {
    testWidgets('senza spot spiega come disegnare il primo, al posto della legenda', (tester) async {
      await tester.pumpWidget(_app(spot: const []));
      await tester.pumpAndSettle();

      expect(find.text('Nessuno spot sulla mappa'), findsOneWidget);
      expect(find.textContaining('«Disegna»'), findsOneWidget);
      await _attendiTimer(tester);
    });

    testWidgets('con degli spot il riquadro non c\'è', (tester) async {
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();

      expect(find.text('Nessuno spot sulla mappa'), findsNothing);
      await _attendiTimer(tester);
    });
  });
}
