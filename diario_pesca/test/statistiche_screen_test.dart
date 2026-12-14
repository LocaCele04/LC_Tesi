import 'package:diario_pesca/models/catalogo/specie.dart';
import 'package:diario_pesca/models/statistiche/risultati_statistiche.dart';
import 'package:diario_pesca/models/territorio/ambiente.dart';
import 'package:diario_pesca/models/territorio/categoria.dart';
import 'package:diario_pesca/ui/screens/statistiche_screen.dart';
import 'package:diario_pesca/ui/state/catalogo_state.dart';
import 'package:diario_pesca/ui/state/dipendenze.dart';
import 'package:diario_pesca/ui/state/spot_state.dart';
import 'package:diario_pesca/ui/state/statistiche_state.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// La schermata viene provata senza database: i risultati sono preparati
/// nel test (i calcoli sono provati in statistiche_service_test.dart).
class _SpecieFinte extends SpecieNotifier {
  @override
  Future<List<Specie>> build() async => const [
        Specie(nome: 'Cavedano'),
        Specie(nome: 'Salmerino'),
        Specie(nome: 'Trota'),
        Specie(nome: 'Barbo', attiva: false),
      ];
}

class _CategorieFinte extends CategorieNotifier {
  @override
  Future<List<Categoria>> build() async => const [Categoria(nome: 'Valle')];
}

const _dati = DatiStatistiche(
  riepilogo: RiepilogoGenerale(giornate: 4, pescate: 5, catture: 12, giornateSenzaCatture: 1, cattureNonCercate: 2),
  annoPrima: RiepilogoGenerale(giornate: 3, pescate: 3, catture: 6, giornateSenzaCatture: 1),
  confrontoParziale: true,
  specie: [
    StatisticaSpecie(
      specieNome: 'Trota',
      catture: 10,
      giornate: 3,
      caratteristiche: [CattureCaratteristica(nome: 'Over 30', catture: 4)],
    ),
    StatisticaSpecie(specieNome: 'Cavedano', catture: 2, giornate: 1),
  ],
  andamento: [
    AndamentoMese(anno: 2025, mese: 5, giornate: 2, catture: 5),
    AndamentoMese(anno: 2026, mese: 4, giornate: 1, catture: 4),
    AndamentoMese(anno: 2026, mese: 7, giornate: 1, catture: 0),
  ],
);

Widget _app({DatiStatistiche dati = _dati}) => ProviderScope(
      overrides: [
        datiStatisticheProvider.overrideWith((ref) async => dati),
        anniConPescateProvider.overrideWith((ref) async => const [2026, 2025]),
        ambientiProvider.overrideWith((ref) async => const [Ambiente(nome: 'Torrente'), Ambiente(nome: 'Lago')]),
        categorieProvider.overrideWith(_CategorieFinte.new),
        specieProvider.overrideWith(_SpecieFinte.new),
        orologioProvider.overrideWith((ref) => () => DateTime(2026, 12, 14, 12)),
      ],
      retry: (tentativo, errore) => null,
      child: const MaterialApp(home: StatisticheScreen()),
    );

/// Schermo alto: tutta la pagina è costruita, grafico compreso.
Future<void> _schermoAlto(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(800, 2000));
  addTearDown(() => tester.binding.setSurfaceSize(null));
}

void main() {
  group('StatisticheScreen', () {
    testWidgets('mostra riepilogo, specie e andamento', (tester) async {
      await _schermoAlto(tester);
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();

      expect(find.text('Tutto lo storico'), findsOneWidget);
      expect(find.text('giornate'), findsOneWidget);
      expect(find.text('catture'), findsOneWidget);
      // Media senza le 2 catture non cercate: (12 - 2) / 4
      expect(find.widgetWithText(Card, '2,5'), findsOneWidget);
      expect(find.text('senza catture (25%)'), findsOneWidget);
      expect(find.text('Di cui 2 prese mentre cercavi altro: non contano nella media.'), findsOneWidget);
      // Senza un anno nel filtro non c'è confronto
      expect(find.textContaining('Rispetto al'), findsNothing);

      expect(find.text('presa in 3 giornate · Over 30: 4'), findsOneWidget);
      expect(find.text('presa in 1 giornata'), findsOneWidget);
      expect(find.byType(LineChart), findsOneWidget);
      expect(find.text('Media per giornata'), findsOneWidget);
    });

    testWidgets('toccando una specie il filtro passa a quella; Azzera lo toglie', (tester) async {
      await _schermoAlto(tester);
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      expect(find.text('Azzera'), findsNothing);

      await tester.tap(find.text('presa in 3 giornate · Over 30: 4'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(FilterChip, 'Trota'), findsOneWidget);
      expect(find.text('Uscite in cui cercavi Trota'), findsOneWidget);

      await tester.tap(find.text('Azzera'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(FilterChip, 'Specie'), findsOneWidget);
      expect(find.text('Azzera'), findsNothing);
    });

    testWidgets('si possono scegliere più specie insieme', (tester) async {
      await _schermoAlto(tester);
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilterChip, 'Specie'));
      await tester.pumpAndSettle();
      // Le specie nascoste non si propongono
      expect(find.widgetWithText(CheckboxListTile, 'Barbo'), findsNothing);
      await tester.tap(find.widgetWithText(CheckboxListTile, 'Trota'));
      await tester.tap(find.widgetWithText(CheckboxListTile, 'Salmerino'));
      await tester.pump();
      await tester.tap(find.text('Fatto'));
      await tester.pumpAndSettle();

      expect(find.widgetWithText(FilterChip, 'Salmerino, Trota'), findsOneWidget);
      expect(find.text('Uscite in cui cercavi Salmerino, Trota'), findsOneWidget);
    });

    testWidgets('scegliendo l\'anno in corso compare il confronto con l\'anno prima allo stesso giorno', (tester) async {
      await _schermoAlto(tester);
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilterChip, 'Tutto lo storico'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, '2026'));
      await tester.pumpAndSettle();

      expect(find.widgetWithText(FilterChip, '2026'), findsOneWidget);
      expect(find.text('Rispetto al 2025 fino allo stesso giorno'), findsOneWidget);
      expect(
        find.text('Giornate +1 (erano 3), catture +6 (erano 6), media per giornata 2.'),
        findsOneWidget,
      );
    });

    testWidgets('senza pescate lo dice', (tester) async {
      await tester.pumpWidget(_app(
        dati: const DatiStatistiche(riepilogo: RiepilogoGenerale.vuoto, specie: [], andamento: []),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Nessuna pescata registrata.'), findsOneWidget);
    });
  });
}
