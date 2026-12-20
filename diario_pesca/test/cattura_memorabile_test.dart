import 'package:diario_pesca/models/catalogo/caratteristica.dart';
import 'package:diario_pesca/models/catalogo/esca.dart';
import 'package:diario_pesca/models/enums.dart';
import 'package:diario_pesca/models/pescate/cattura_memorabile.dart';
import 'package:diario_pesca/models/pescate/pescata.dart';
import 'package:diario_pesca/models/pescate/riepilogo_caratteristica.dart';
import 'package:diario_pesca/models/pescate/riepilogo_specie.dart';
import 'package:diario_pesca/ui/screens/cattura_memorabile_screen.dart';
import 'package:diario_pesca/ui/state/pescate_state.dart';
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

// Pescata salvata di fantasia: 2 trote (1 "Over 30"), entrambe memorabili.
final _pescata = Pescata(
  id: 7,
  data: DateTime(2026, 11, 14),
  fasciaOraria: FasciaOraria.alba,
  spotNome: 'Valbrina',
  esche: const [Esca(id: 1, nome: 'Gomma verde')],
  riepiloghiSpecie: const [
    RiepilogoSpecie(
      id: 1,
      pescataId: 7,
      specieNome: 'Trota',
      quantita: 2,
      dettagli: [RiepilogoCaratteristica(riepilogoSpecieId: 1, caratteristica: _over30, quantita: 1)],
    ),
  ],
  cattureMemorabili: const [
    CatturaMemorabile(
      id: 11,
      pescataId: 7,
      specieNome: 'Trota',
      esca: Esca(id: 1, nome: 'Gomma verde'),
      caratteristiche: [_over30],
      descrizione: 'Sotto il ponte',
    ),
    CatturaMemorabile(id: 12, pescataId: 7, specieNome: 'Trota'),
  ],
);

/// Elenco delle pescate finto: registra le catture salvate ed eliminate.
class _PescateFinte extends ElencoPescateNotifier {
  final salvate = <CatturaMemorabile>[];
  final eliminate = <int>[];

  @override
  Future<List<Pescata>> build() async => [_pescata];

  @override
  Future<CatturaMemorabile> salvaMemorabile(CatturaMemorabile cattura) async {
    salvate.add(cattura);
    return cattura;
  }

  @override
  Future<void> eliminaMemorabile(int id) async => eliminate.add(id);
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
      await _tocca(tester, find.widgetWithText(FilterChip, 'Streamer nero'));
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
      expect(find.text('Cattura da ricordare'), findsOneWidget);

      await _tocca(tester, find.widgetWithText(ChoiceChip, 'Temolo'));
      await tester.pumpAndSettle();
      // Le caratteristiche scelte sono della trota: prima si chiede conferma
      expect(find.text('Cambiare la specie?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Cambia'));
      await tester.pumpAndSettle();
      expect(find.text('Nessuna disponibile: compaiono le caratteristiche contate nelle catture di Temolo '
          'e non ancora usate da altre catture da ricordare.'), findsOneWidget);
      // L'esca si sceglie e si toglie toccandola di nuovo (non c'è "Nessuna")
      expect(find.text('Nessuna'), findsNothing);
      await _tocca(tester, find.widgetWithText(FilterChip, 'Gomma verde'));
      expect(tester.widget<FilterChip>(find.widgetWithText(FilterChip, 'Gomma verde')).selected, isTrue);
      await _tocca(tester, find.widgetWithText(FilterChip, 'Gomma verde'));
      expect(tester.widget<FilterChip>(find.widgetWithText(FilterChip, 'Gomma verde')).selected, isFalse);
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
    late _PescateFinte pescate;

    Future<void> apriScheda(WidgetTester tester) async {
      pescate = _PescateFinte();
      await tester.pumpWidget(ProviderScope(
        overrides: [
          elencoPescateProvider.overrideWith(() => pescate),
          dettaglioPescataProvider.overrideWith((ref, id) async => _pescata),
        ],
        retry: (tentativo, errore) => null,
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => const SchedaCatturaMemorabileScreen(pescataId: 7, catturaId: 11),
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

    testWidgets('mostra specie, spot e data, esca, caratteristiche e descrizione', (tester) async {
      await apriScheda(tester);

      expect(find.text('Trota'), findsOneWidget);
      expect(find.text('Valbrina · sabato 14/11/2026'), findsOneWidget);
      expect(find.text('Esca: Gomma verde'), findsOneWidget);
      expect(find.text('Over 30'), findsOneWidget);
      expect(find.text('Sotto il ponte'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      // Aperta dalla pescata non serve tornarci: niente "Apri la pescata"
      expect(find.text('Apri la pescata'), findsNothing);
      expect(find.byTooltip('Modifica'), findsOneWidget);
      expect(find.byTooltip('Elimina'), findsOneWidget);
    });

    testWidgets('la matita apre il modulo e salva la cattura modificata', (tester) async {
      await apriScheda(tester);

      await tester.tap(find.byTooltip('Modifica'));
      await tester.pumpAndSettle();
      // Le 2 trote hanno già 2 memorabili, ma questa si sta modificando
      expect(find.widgetWithText(ChoiceChip, 'Trota'), findsOneWidget);
      final descrizione = find.widgetWithText(TextField, 'Descrizione (facoltativa)');
      await tester.ensureVisible(descrizione);
      await tester.enterText(descrizione, 'In corrente');
      await _tocca(tester, find.text('Fatto'));
      await tester.pumpAndSettle();

      final salvata = pescate.salvate.single;
      expect(salvata.id, 11);
      expect(salvata.pescataId, 7);
      expect(salvata.descrizione, 'In corrente');
      expect(salvata.caratteristiche.single.nome, 'Over 30');
    });

    testWidgets('il cestino chiede conferma, elimina la cattura e chiude la scheda', (tester) async {
      await apriScheda(tester);

      await tester.tap(find.byTooltip('Elimina'));
      await tester.pumpAndSettle();
      expect(find.text('Eliminare la cattura da ricordare?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Elimina'));
      await tester.pumpAndSettle();

      expect(pescate.eliminate, [11]);
      expect(find.byType(SchedaCatturaMemorabileScreen), findsNothing);
    });
  });
}
