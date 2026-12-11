import 'package:diario_pesca/models/catalogo/caratteristica.dart';
import 'package:diario_pesca/models/catalogo/esca.dart';
import 'package:diario_pesca/models/pescate/cattura_memorabile.dart';
import 'package:diario_pesca/ui/screens/cattura_memorabile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

// Dati di fantasia, come li passa il modulo della pescata.
const _over30 = Caratteristica(id: 3, specieNome: 'Trota', nome: 'Over 30');
const List<SpecieDellaPescata> _specie = [
  (nome: 'Trota', caratteristiche: [_over30]),
  (nome: 'Temolo', caratteristiche: []),
];
const _esche = [Esca(id: 1, nome: 'Gomma verde'), Esca(nome: 'Streamer nero')];

/// Apre la pagina da una schermata finta e restituisce, a pagina chiusa,
/// la cattura che ha restituito (in [risultato]).
Future<void> _apri(WidgetTester tester, List<CatturaMemorabile?> risultato, {CatturaMemorabile? cattura}) async {
  await tester.pumpWidget(ProviderScope(
    child: MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async => risultato.add(await Navigator.of(context).push<CatturaMemorabile>(
              MaterialPageRoute(
                builder: (_) => ModuloCatturaMemorabileScreen(cattura: cattura, specie: _specie, esche: _esche),
              ),
            )),
            child: const Text('Apri'),
          ),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('Apri'));
  await tester.pumpAndSettle();
}

/// Porta [cercato] sullo schermo e lo tocca: la pagina è più alta dello
/// schermo di prova.
Future<void> _tocca(WidgetTester tester, Finder cercato) async {
  await tester.ensureVisible(cercato);
  await tester.pumpAndSettle();
  await tester.tap(cercato);
  await tester.pump();
}

void main() {
  group('ModuloCatturaMemorabileScreen', () {
    testWidgets('specie, caratteristiche della specie, esca e descrizione tornano al modulo', (tester) async {
      final risultato = <CatturaMemorabile?>[];
      await _apri(tester, risultato);

      // Senza specie non si aggiunge
      await _tocca(tester, find.text('Aggiungi alla pescata'));
      await tester.pump();
      expect(find.text('Scegli la specie'), findsOneWidget);
      expect(risultato, isEmpty);

      await _tocca(tester, find.widgetWithText(ChoiceChip, 'Trota'));
      await tester.pump();
      // Le caratteristiche sono quelle contate per la trota
      await _tocca(tester, find.widgetWithText(FilterChip, 'Over 30'));
      await _tocca(tester, find.widgetWithText(ChoiceChip, 'Streamer nero'));
      final descrizione = find.widgetWithText(TextField, 'Descrizione (facoltativa)');
      await tester.ensureVisible(descrizione);
      await tester.enterText(descrizione, ' Sotto il ponte ');
      await tester.pump();
      await _tocca(tester, find.text('Aggiungi alla pescata'));
      await tester.pumpAndSettle();

      final cattura = risultato.single!;
      expect(cattura.specieNome, 'Trota');
      expect(cattura.caratteristiche.single.nome, 'Over 30');
      expect(cattura.esca!.nome, 'Streamer nero');
      expect(cattura.descrizione, 'Sotto il ponte');
    });

    testWidgets('cambiando specie le caratteristiche scelte si tolgono', (tester) async {
      final risultato = <CatturaMemorabile?>[];
      await _apri(
        tester,
        risultato,
        cattura: const CatturaMemorabile(specieNome: 'Trota', caratteristiche: [_over30]),
      );
      expect(find.text('Cattura memorabile'), findsOneWidget);

      await _tocca(tester, find.widgetWithText(ChoiceChip, 'Temolo'));
      await tester.pump();
      expect(find.text('Nessuna: compaiono le caratteristiche contate nelle catture di Temolo.'), findsOneWidget);
      await _tocca(tester, find.text('Fatto'));
      await tester.pumpAndSettle();

      expect(risultato.single!.specieNome, 'Temolo');
      expect(risultato.single!.caratteristiche, isEmpty);
      expect(risultato.single!.esca, isNull);
    });

    testWidgets('uscendo con modifiche chiede conferma', (tester) async {
      final risultato = <CatturaMemorabile?>[];
      await _apri(tester, risultato);

      await _tocca(tester, find.widgetWithText(ChoiceChip, 'Temolo'));
      await tester.pump();
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Uscire senza salvare?'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, 'Esci'));
      await tester.pumpAndSettle();
      expect(risultato.single, isNull);
    });
  });

  group('SchedaCatturaMemorabileScreen', () {
    testWidgets('mostra specie, spot e data, esca, caratteristiche e descrizione', (tester) async {
      await tester.pumpWidget(const ProviderScope(
        child: MaterialApp(
          home: SchedaCatturaMemorabileScreen(
            cattura: CatturaMemorabile(
              specieNome: 'Trota',
              esca: Esca(id: 1, nome: 'Gomma verde'),
              caratteristiche: [_over30],
              descrizione: 'Sotto il ponte',
            ),
            sottotitolo: 'Valbrina · sabato 14/11/2026',
          ),
        ),
      ));

      expect(find.text('Trota'), findsOneWidget);
      expect(find.text('Valbrina · sabato 14/11/2026'), findsOneWidget);
      expect(find.text('Esca: Gomma verde'), findsOneWidget);
      expect(find.text('Over 30'), findsOneWidget);
      expect(find.text('Sotto il ponte'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
    });
  });
}
