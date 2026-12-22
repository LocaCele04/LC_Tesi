import 'package:diario_pesca/models/enums.dart';
import 'package:diario_pesca/models/pescate/cattura_memorabile.dart';
import 'package:diario_pesca/models/pescate/pescata.dart';
import 'package:diario_pesca/models/pescate/voce_galleria.dart';
import 'package:diario_pesca/ui/screens/cattura_memorabile_screen.dart';
import 'package:diario_pesca/ui/screens/galleria_screen.dart';
import 'package:diario_pesca/ui/state/galleria_state.dart';
import 'package:diario_pesca/ui/state/pescate_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

VoceGalleria _voce(int id, String specie, DateTime data, {String spot = 'Ponte Ruga'}) => VoceGalleria(
      cattura: CatturaMemorabile(id: id, pescataId: id * 10, specieNome: specie),
      data: data,
      spotNome: spot,
    );

/// Catture di fantasia, già dalla più recente come le dà il repository.
final _voci = [
  _voce(4, 'Trota', DateTime(2026, 4, 20)),
  _voce(3, 'Cavedano', DateTime(2026, 4, 20), spot: 'Lago Nero'),
  _voce(2, 'Trota', DateTime(2025, 6, 1)),
  _voce(1, 'Persico reale', DateTime(2024, 9, 8), spot: 'Lago Nero'),
];

Widget _app(List<VoceGalleria> voci) => ProviderScope(
      overrides: [
        galleriaProvider.overrideWith((ref) async => voci),
        // La pescata della cattura, per la scheda che si apre dalla griglia
        dettaglioPescataProvider.overrideWith(
          (ref, id) async => Pescata(
            id: id,
            data: DateTime(2026, 4, 20),
            fasciaOraria: FasciaOraria.mattina,
            spotNome: 'Lago Nero',
            cattureMemorabili: [CatturaMemorabile(id: id ~/ 10, pescataId: id, specieNome: 'Cavedano')],
          ),
        ),
      ],
      retry: (tentativo, errore) => null,
      child: const MaterialApp(home: GalleriaScreen()),
    );

void main() {
  group('Galleria - filtri', () {
    test('filtraGalleria tiene anno e specie, nello stesso ordine', () {
      expect(filtraGalleria(_voci, (anno: null, specie: null)), _voci);
      expect([for (final v in filtraGalleria(_voci, (anno: 2026, specie: null))) v.cattura.id], [4, 3]);
      expect([for (final v in filtraGalleria(_voci, (anno: null, specie: 'Trota'))) v.cattura.id], [4, 2]);
      expect([for (final v in filtraGalleria(_voci, (anno: 2026, specie: 'Trota'))) v.cattura.id], [4]);
      expect(filtraGalleria(_voci, (anno: 2023, specie: null)), isEmpty);
    });

    test('le scelte dei filtri: anni dal più recente, specie in ordine alfabetico', () {
      expect(anniGalleria(_voci), [2026, 2025, 2024]);
      expect(specieGalleria(_voci), ['Cavedano', 'Persico reale', 'Trota']);
    });
  });

  group('GalleriaScreen', () {
    testWidgets('una casella per cattura con specie e data, e il totale', (tester) async {
      await tester.pumpWidget(_app(_voci));
      await tester.pumpAndSettle();

      expect(find.text('Catture da ricordare'), findsOneWidget);
      expect(find.text('4 catture da ricordare'), findsOneWidget);
      expect(find.text('Trota'), findsNWidgets(2));
      expect(find.text('Cavedano'), findsOneWidget);
      expect(find.text('20/4/2026'), findsNWidgets(2));
      // Senza foto: l'icona del pesce al posto della miniatura
      expect(find.byIcon(Icons.set_meal), findsNWidgets(4));
    });

    testWidgets('i filtri per anno e specie riducono la griglia; Azzera li toglie', (tester) async {
      await tester.pumpWidget(_app(_voci));
      await tester.pumpAndSettle();
      expect(find.text('Azzera'), findsNothing);

      await tester.tap(find.widgetWithText(FilterChip, 'Tutti gli anni'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, '2026'));
      await tester.pumpAndSettle();
      expect(find.text('2 catture da ricordare'), findsOneWidget);
      expect(find.text('Persico reale'), findsNothing);

      await tester.tap(find.widgetWithText(FilterChip, 'Tutte le specie'));
      await tester.pumpAndSettle();
      // Le scelte vengono da tutte le catture, non solo da quelle filtrate
      expect(find.widgetWithText(ListTile, 'Persico reale'), findsOneWidget);
      await tester.tap(find.widgetWithText(ListTile, 'Cavedano'));
      await tester.pumpAndSettle();
      expect(find.text('1 cattura da ricordare'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilterChip, '2026'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, '2024'));
      await tester.pumpAndSettle();
      expect(find.text('Nessuna cattura con questi filtri.'), findsOneWidget);

      await tester.tap(find.text('Azzera'));
      await tester.pumpAndSettle();
      expect(find.text('4 catture da ricordare'), findsOneWidget);
    });

    testWidgets('toccando una casella si apre la scheda della cattura, con Apri la pescata', (tester) async {
      await tester.pumpWidget(_app(_voci));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cavedano'));
      await tester.pumpAndSettle();

      final scheda = tester.widget<SchedaCatturaMemorabileScreen>(find.byType(SchedaCatturaMemorabileScreen));
      expect((scheda.pescataId, scheda.catturaId, scheda.conApriPescata), (30, 3, true));
      expect(find.text('Apri la pescata'), findsOneWidget);
    });

    testWidgets('senza catture da ricordare spiega dove si aggiungono', (tester) async {
      await tester.pumpWidget(_app(const []));
      await tester.pumpAndSettle();
      expect(find.textContaining('Nessuna cattura da ricordare'), findsOneWidget);
      expect(find.byType(FilterChip), findsNothing);
    });
  });
}
