import 'package:diario_pesca/models/catalogo/caratteristica.dart';
import 'package:diario_pesca/models/catalogo/specie.dart';
import 'package:diario_pesca/models/enums.dart';
import 'package:diario_pesca/models/obiettivi/obiettivo.dart';
import 'package:diario_pesca/models/obiettivi/progresso_obiettivo.dart';
import 'package:diario_pesca/models/statistiche/risultati_statistiche.dart';
import 'package:diario_pesca/models/territorio/ambiente.dart';
import 'package:diario_pesca/models/territorio/categoria.dart';
import 'package:diario_pesca/models/territorio/spot.dart';
import 'package:diario_pesca/ui/screens/statistiche_screen.dart';
import 'package:diario_pesca/ui/state/catalogo_state.dart';
import 'package:diario_pesca/ui/state/dipendenze.dart';
import 'package:diario_pesca/ui/state/memoria_ui.dart';
import 'package:diario_pesca/ui/state/obiettivi_state.dart';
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

/// Spot finti: la categoria di Rio Nuovo dà colore e targhetta in Dove.
class _SpotFinti extends ElencoSpotNotifier {
  @override
  Future<List<Spot>> build() async => const [Spot(nome: 'Rio Nuovo', ambiente: 'Torrente', categoriaNome: 'Valle')];
}

final _dati = DatiStatistiche(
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
  perCategoria: MedieRaggruppate(const [MediaPerGruppo(chiave: 'Valle', uscite: 3, catture: 6)]),
  perSpot: MedieRaggruppate([
    const MediaPerGruppo(chiave: 'Rio Nuovo', uscite: 1, catture: 6, cattureNonCercate: 1),
    const MediaPerGruppo(chiave: 'Ponte Ruga', uscite: 40, catture: 80),
    for (var i = 1; i <= 10; i++) MediaPerGruppo(chiave: 'Fosso $i', uscite: 1, catture: 0),
  ]),
  perFascia: MedieRaggruppate(const [
    MediaPerGruppo(chiave: 'mattina', uscite: 5, catture: 7),
    MediaPerGruppo(chiave: 'alba', uscite: 1, catture: 3),
  ]),
);

ClassificaCondizione _condizione(int id, String nome, List<String> valori, List<MediaPerGruppo> gruppi, int indicata) =>
    ClassificaCondizione(
      condizioneId: id,
      nome: nome,
      valori: valori,
      medie: MedieRaggruppate(gruppi),
      usciteConValore: indicata,
      usciteTotali: 5,
    );

final _condizioni = [
  _condizione(1, 'Meteo', ['Sereno', 'Coperto'], const [MediaPerGruppo(chiave: 'Coperto', uscite: 3, catture: 6)], 3),
  _condizione(
    2,
    'Livello',
    ['Basso', 'Normale', 'Alto'],
    const [
      MediaPerGruppo(chiave: 'Alto', uscite: 2, catture: 8),
      MediaPerGruppo(chiave: 'Basso', uscite: 1, catture: 1),
    ],
    3,
  ),
  _condizione(3, 'Trasparenza', ['Limpida', 'Torbida'], const [MediaPerGruppo(chiave: 'Torbida', uscite: 4, catture: 2)], 4),
];

Widget _app({
  DatiStatistiche? dati,
  MemoriaUi? memoria,
  List<ClassificaCondizione>? condizioni,
  Widget pagina = const PanoramicaScreen(),
}) =>
    ProviderScope(
      overrides: [
        if (memoria != null) memoriaUiProvider.overrideWithValue(memoria),
        datiStatisticheProvider.overrideWith((ref) async => dati ?? _dati),
        condizioniStatisticheProvider.overrideWith((ref) async => condizioni ?? _condizioni),
        meteoStatisticheProvider.overrideWith(
          (ref) async => StatisticheMeteo(
            giorniPioggia: ref.watch(giorniPioggiaProvider),
            pioggia: MedieRaggruppate(const [
              MediaPerGruppo(chiave: 'molta', uscite: 1, catture: 4),
              MediaPerGruppo(chiave: 'nessuna', uscite: 2, catture: 3),
            ]),
            giorniDallaPioggia: MedieRaggruppate(const [
              MediaPerGruppo(chiave: 'g15', uscite: 1, catture: 5),
              MediaPerGruppo(chiave: 'g1', uscite: 2, catture: 2),
            ]),
            andamentoPressione: MedieRaggruppate(const [MediaPerGruppo(chiave: 'calo', uscite: 3, catture: 7)]),
            pressione: MedieRaggruppate(const [MediaPerGruppo(chiave: 'bassa', uscite: 3, catture: 7)]),
            vento: MedieRaggruppate(const [MediaPerGruppo(chiave: 'calmo', uscite: 3, catture: 7)]),
            temperatura: MedieRaggruppate(const [MediaPerGruppo(chiave: 't2', uscite: 3, catture: 7)]),
            usciteConMeteo: 3,
            usciteSenzaMeteo: 2,
          ),
        ),
        anniConPescateProvider.overrideWith((ref) async => const [2026, 2025]),
        ambientiProvider.overrideWith((ref) async => const [Ambiente(nome: 'Torrente'), Ambiente(nome: 'Lago')]),
        categorieProvider.overrideWith(_CategorieFinte.new),
        elencoSpotProvider.overrideWith(_SpotFinti.new),
        specieProvider.overrideWith(_SpecieFinte.new),
        caratteristicheProvider('Trota').overrideWith(
          (ref) async => const [
            Caratteristica(id: 1, specieNome: 'Trota', nome: 'Over 30'),
            Caratteristica(id: 2, specieNome: 'Trota', nome: 'Over 40'),
          ],
        ),
        orologioProvider.overrideWith((ref) => () => DateTime(2026, 12, 14, 12)),
        obiettiviAnnoProvider.overrideWith(
          (ref, anno) async => const [
            ProgressoObiettivo(obiettivo: Obiettivo(id: 1, specieNome: 'Trota', anno: 2026, quantita: 50), catture: 34),
            ProgressoObiettivo(obiettivo: Obiettivo(id: 2, specieNome: 'Cavedano', anno: 2026, quantita: 5), catture: 6),
          ],
        ),
      ],
      retry: (tentativo, errore) => null,
      child: MaterialApp(home: pagina),
    );

/// Schermo alto: tutta la pagina è costruita, grafico compreso.
Future<void> _schermoAlto(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(800, 8000));
  addTearDown(() => tester.binding.setSurfaceSize(null));
}

void main() {
  group('StatisticheScreen - menu', () {
    testWidgets('le schede, con i numeri di panoramica e obiettivi', (tester) async {
      await tester.pumpWidget(_app(pagina: const StatisticheScreen()));
      await tester.pumpAndSettle();

      for (final titolo in ['Panoramica', 'Dove', 'Quando', 'Condizioni', 'Assistente', 'Obiettivi']) {
        expect(find.text(titolo), findsOneWidget);
      }
      expect(find.text('4 giornate · 12 catture'), findsOneWidget);
      // Gli obiettivi sono sempre quelli dell'anno in corso
      expect(find.text('2026: 1 di 2 raggiunti'), findsOneWidget);
      // Senza filtro nessun promemoria
      expect(find.textContaining('Filtri attivi'), findsNothing);
    });

    testWidgets('il filtro è condiviso tra le pagine; il menu lo ricorda e lo azzera', (tester) async {
      await _schermoAlto(tester);
      await tester.pumpWidget(_app(pagina: const StatisticheScreen()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Panoramica'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('presa in 3 giornate'));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Filtri attivi: Trota'), findsOneWidget);

      // In un'altra pagina il filtro c'è già
      await tester.tap(find.text('Dove'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(FilterChip, 'Trota'), findsOneWidget);
      expect(find.byTooltip('Come si leggono le classifiche'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.tap(find.text('Azzera'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Filtri attivi'), findsNothing);
    });
  });

  group('StatisticheScreen - pagine', () {
    testWidgets('panoramica: riepilogo, specie e andamento', (tester) async {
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

      expect(find.text('presa in 3 giornate'), findsOneWidget);
      // Le caratteristiche in una piccola etichetta accanto
      expect(find.text('Over 30 · 4'), findsOneWidget);
      expect(find.text('presa in 1 giornata'), findsOneWidget);
      expect(find.byType(LineChart), findsOneWidget);
      expect(find.text('Media per giornata'), findsOneWidget);
    });

    testWidgets('toccando una specie il filtro passa a quella; Azzera lo toglie', (tester) async {
      await _schermoAlto(tester);
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      expect(find.text('Azzera'), findsNothing);

      await tester.tap(find.text('presa in 3 giornate'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(FilterChip, 'Trota'), findsOneWidget);
      // In cima al riepilogo, la specie scelta
      expect(find.widgetWithText(Card, 'Trota'), findsOneWidget);

      await tester.tap(find.text('Azzera'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(FilterChip, 'Specie'), findsOneWidget);
      expect(find.text('Azzera'), findsNothing);
    });

    testWidgets('con una specie sola si scelgono una o più sue caratteristiche', (tester) async {
      await _schermoAlto(tester);
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      expect(find.widgetWithText(FilterChip, 'Caratteristica'), findsNothing);

      await tester.tap(find.text('presa in 3 giornate'));
      await tester.pumpAndSettle();
      // Con la sola trota il riepilogo dice quante catture hanno ogni caratteristica
      expect(find.text('Di cui Over 30: 4'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilterChip, 'Caratteristica'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(CheckboxListTile, 'Over 30'));
      await tester.pump();
      await tester.tap(find.text('Fatto'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(FilterChip, 'Over 30'), findsOneWidget);
      expect(find.widgetWithText(Card, 'Trota · Over 30'), findsOneWidget);
      expect(find.text('Di cui Over 30: 4'), findsNothing);
      expect(find.textContaining('si sommano'), findsNothing);

      // Con due caratteristiche il riepilogo avvisa che le catture si sommano
      await tester.tap(find.widgetWithText(FilterChip, 'Over 30'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(CheckboxListTile, 'Over 40'));
      await tester.pump();
      await tester.tap(find.text('Fatto'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(FilterChip, 'Over 30, Over 40'), findsOneWidget);
      expect(find.widgetWithText(Card, 'Trota · Over 30, Over 40'), findsOneWidget);
      expect(
        find.text('Le catture delle caratteristiche scelte si sommano: una cattura che ne ha più di una '
            'viene contata più volte.'),
        findsOneWidget,
      );

      // Con un'altra specie insieme la caratteristica si toglie
      await tester.tap(find.widgetWithText(FilterChip, 'Trota'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(CheckboxListTile, 'Salmerino'));
      await tester.pump();
      await tester.tap(find.text('Fatto'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(FilterChip, 'Over 30, Over 40'), findsNothing);
      expect(find.widgetWithText(FilterChip, 'Caratteristica'), findsNothing);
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
      expect(find.widgetWithText(Card, 'Salmerino, Trota'), findsOneWidget);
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

    testWidgets('dove: categorie e spot, stima e dato reale; spot dopo i primi 10 a richiesta', (tester) async {
      await _schermoAlto(tester);
      await tester.pumpWidget(_app(pagina: const DoveScreen()));
      await tester.pumpAndSettle();

      // Rio Nuovo (un'uscita da 6) è in cima per stima, con il dato reale sotto
      expect(find.text('6 catture in 1 uscita (media 6) · +1 mentre cercavi altro'), findsOneWidget);
      expect(find.text('80 catture in 40 uscite (media 2)'), findsOneWidget);
      // La categoria Valle in classifica e come targhetta accanto a Rio Nuovo
      expect(find.text('Valle'), findsNWidgets(2));
      // A pari stima in ordine di nome: "Fosso 10" viene dopo "Fosso 1"
      expect(find.text('Fosso 7'), findsOneWidget);
      expect(find.text('Fosso 8'), findsNothing);
      await tester.tap(find.text('Mostra tutti (12)'));
      await tester.pumpAndSettle();
      expect(find.text('Fosso 8'), findsOneWidget);
      expect(find.text('Mostra tutti (12)'), findsNothing);
      // Le fasce stanno in Quando
      expect(find.text('Fascia oraria'), findsNothing);

      // Toccando una categoria il filtro passa a quella
      await tester.tap(find.text('6 catture in 3 uscite (media 2)'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(FilterChip, 'Valle'), findsOneWidget);
    });

    testWidgets('quando: fasce nell\'ordine della giornata', (tester) async {
      await _schermoAlto(tester);
      await tester.pumpWidget(_app(pagina: const QuandoScreen()));
      await tester.pumpAndSettle();

      final alba = tester.getTopLeft(find.text('Alba')).dy;
      final mattina = tester.getTopLeft(find.text('Mattina')).dy;
      expect(alba, lessThan(mattina));
      // Le classifiche dei luoghi stanno in Dove
      expect(find.text('Spot'), findsNothing);
    });

    testWidgets('meteo: classi nel loro ordine, soglie della pioggia secondo i giorni scelti, giorni dall\'ultima pioggia', (tester) async {
      await _schermoAlto(tester);
      await tester.pumpWidget(_app(pagina: const QuandoScreen()));
      await tester.pumpAndSettle();

      expect(find.textContaining('Su 3 uscite con il meteo scaricato (2 senza meteo non contano)'), findsOneWidget);
      // Pioggia: "Nessuna" prima di "Molta" anche se Molta ha la stima più alta
      expect(
        tester.getTopLeft(find.text('Nessuna (sotto 2,1 mm)')).dy,
        lessThan(tester.getTopLeft(find.text('Molta (da 70 mm)')).dy),
      );
      // Giorni dall'ultima pioggia: "Ieri" prima di "Più di 14 giorni", con la soglia scritta
      expect(
        tester.getTopLeft(find.text('Ieri')).dy,
        lessThan(tester.getTopLeft(find.text('Più di 14 giorni')).dy),
      );
      expect(find.textContaining('almeno 5 mm'), findsOneWidget);
      expect(find.text('In calo'), findsOneWidget);
      expect(find.text('Bassa (sotto 1010 hPa)'), findsOneWidget);
      expect(find.text('Calmo (sotto 10 km/h)'), findsOneWidget);
      expect(find.text('10–15 °C'), findsOneWidget);

      // Con 3 giorni le soglie della pioggia si riducono
      await tester.tap(find.text('3 giorni'));
      await tester.pumpAndSettle();
      expect(find.text('Molta (da 30 mm)'), findsOneWidget);
      expect(find.text('Molta (da 70 mm)'), findsNothing);
      // I 30 giorni non si propongono più
      expect(find.text('30 giorni'), findsNothing);
    });

    testWidgets('classifiche: la spiegazione si apre dalla "i"; il voto non corregge finché non si accende la correzione',
        (tester) async {
      await _schermoAlto(tester);
      final memoria = MemoriaUiInRam();
      await tester.pumpWidget(_app(memoria: memoria, pagina: const DoveScreen()));
      await tester.pumpAndSettle();
      // La spiegazione non occupa spazio nella pagina: si apre dalla "i" in alto
      expect(find.textContaining('conta un quarto'), findsNothing);
      await tester.tap(find.byTooltip('Come si leggono le classifiche'));
      await tester.pumpAndSettle();
      expect(find.text('Come si leggono le classifiche'), findsOneWidget);
      expect(find.textContaining('conta un quarto, in parte la metà'), findsOneWidget);
      // Correzione per il voto spenta in partenza: il voto non cambia la stima
      expect(find.textContaining('per ora non cambia la stima'), findsOneWidget);
      final interruttore = find.widgetWithText(SwitchListTile, 'Correggi la stima per come ho pescato');
      expect(tester.widget<SwitchListTile>(interruttore).value, isFalse);

      // Accendendola si ricorda tra un avvio e l'altro
      await tester.ensureVisible(interruttore);
      await tester.tap(interruttore);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(interruttore).value, isTrue);
      expect(memoria.leggi(ChiaviMemoria.correzioneVoto), isTrue);
      // Senza uscite votate nessun fattore
      expect(find.textContaining('Per ora nessuna uscita votata'), findsOneWidget);
    });

    testWidgets('classifiche: con la correzione accesa e le uscite votate la spiegazione mostra i fattori', (tester) async {
      await _schermoAlto(tester);
      await tester.pumpWidget(_app(
        memoria: MemoriaUiInRam({ChiaviMemoria.correzioneVoto: true}),
        dati: DatiStatistiche(
          riepilogo: _dati.riepilogo,
          specie: _dati.specie,
          andamento: _dati.andamento,
          perCategoria: _dati.perCategoria,
          perSpot: _dati.perSpot,
          perFascia: _dati.perFascia,
          correzioneVoto: true,
          fattori: const FattoriVoto(
            fattori: {VotoPescata.male: 1.25, VotoPescata.normale: 1, VotoPescata.bene: 0.8},
            giornate: {VotoPescata.male: 2, VotoPescata.normale: 0, VotoPescata.bene: 4},
          ),
        ),
        pagina: const QuandoScreen(),
      ));
      await tester.pumpAndSettle();
      // La stessa spiegazione c'è anche in Quando
      await tester.tap(find.byTooltip('Come si leggono le classifiche'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Su 6 uscite votate le catture contano ×0,8 se hai pescato bene e ×1,25 se hai pescato male.'),
        findsOneWidget,
      );
      expect(
        tester.widget<SwitchListTile>(find.widgetWithText(SwitchListTile, 'Correggi la stima per come ho pescato')).value,
        isTrue,
      );
      // Niente classifica né filtro per voto
      expect(find.text('Come ho pescato'), findsNothing);
    });

    testWidgets('sforzo: con uscite che contano meno la riga di ogni voce resta con le uscite vere', (tester) async {
      await _schermoAlto(tester);
      await tester.pumpWidget(_app(
        dati: DatiStatistiche(
          riepilogo: _dati.riepilogo,
          specie: _dati.specie,
          andamento: _dati.andamento,
          perCategoria: _dati.perCategoria,
          perSpot: MedieRaggruppate(const [MediaPerGruppo(chiave: 'Ponte Ruga', uscite: 3, catture: 6, uscitePesate: 2)]),
          perFascia: _dati.perFascia,
        ),
        pagina: const DoveScreen(),
      ));
      await tester.pumpAndSettle();
      // Il dato reale resta quello delle uscite vere
      expect(find.text('6 catture in 3 uscite (media 2)'), findsWidgets);
    });

    testWidgets('medie e stime sotto 1 con due decimali, così valori vicini non sembrano uguali', (tester) async {
      await _schermoAlto(tester);
      await tester.pumpWidget(_app(
        dati: DatiStatistiche(
          riepilogo: _dati.riepilogo,
          specie: _dati.specie,
          andamento: _dati.andamento,
          perCategoria: _dati.perCategoria,
          // Media generale 33 / 168 ≈ 0,196
          perSpot: MedieRaggruppate(const [
            MediaPerGruppo(chiave: 'Ponte Ruga', uscite: 84, catture: 20),
            MediaPerGruppo(chiave: 'Lago Nero', uscite: 84, catture: 13),
          ]),
          perFascia: _dati.perFascia,
        ),
        pagina: const DoveScreen(),
      ));
      await tester.pumpAndSettle();
      // 20 / 84 = 0,238 e 13 / 84 = 0,155: con una cifra sarebbero entrambe 0,2
      expect(find.text('20 catture in 84 uscite (media 0,24)'), findsOneWidget);
      expect(find.text('13 catture in 84 uscite (media 0,15)'), findsOneWidget);
      expect(find.text('stima 0,24'), findsOneWidget);
      expect(find.text('stima 0,16'), findsOneWidget);
      // Da 1 in su resta una cifra: la categoria Valle, 6 catture in 3 uscite
      expect(find.text('6 catture in 3 uscite (media 2)'), findsOneWidget);
    });

    testWidgets('quando: il meteo osservato, con quante uscite lo hanno indicato', (tester) async {
      await _schermoAlto(tester);
      await tester.pumpWidget(_app(pagina: const QuandoScreen()));
      await tester.pumpAndSettle();
      expect(find.text('Meteo osservato'), findsOneWidget);
      expect(find.text('Indicata in 3 uscite su 5 con questi filtri: le altre non contano.'), findsOneWidget);
      expect(find.text('Coperto'), findsOneWidget);
      // Le altre condizioni stanno nella loro pagina
      expect(find.text('Livello'), findsNothing);
    });

    testWidgets('condizioni: una alla volta dal chip, nell\'ordine della scala, senza il meteo', (tester) async {
      await _schermoAlto(tester);
      final memoria = MemoriaUiInRam();
      await tester.pumpWidget(_app(memoria: memoria, pagina: const CondizioniScreen()));
      await tester.pumpAndSettle();

      // La prima condizione oltre al meteo
      expect(find.widgetWithText(FilterChip, 'Livello'), findsOneWidget);
      expect(find.text('Indicata in 3 uscite su 5 con questi filtri: le altre non contano.'), findsOneWidget);
      expect(tester.getTopLeft(find.text('Basso')).dy, lessThan(tester.getTopLeft(find.text('Alto')).dy));
      expect(find.text('Coperto'), findsNothing);

      await tester.tap(find.widgetWithText(FilterChip, 'Livello'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(ListTile, 'Meteo'), findsNothing);
      await tester.tap(find.widgetWithText(ListTile, 'Trasparenza'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(FilterChip, 'Trasparenza'), findsOneWidget);
      expect(find.text('Torbida'), findsOneWidget);
      expect(find.text('Indicata in 4 uscite su 5 con questi filtri: le altre non contano.'), findsOneWidget);
      // La scelta si ricorda
      expect(memoria.leggi(ChiaviMemoria.condizioneStatistiche), 3);
    });

    testWidgets('condizioni: senza condizioni oltre al meteo spiega come aggiungerle', (tester) async {
      await tester.pumpWidget(_app(condizioni: [_condizioni.first], pagina: const CondizioniScreen()));
      await tester.pumpAndSettle();
      expect(find.textContaining('Non hai ancora indicato condizioni oltre al Meteo'), findsOneWidget);
    });

    testWidgets('senza pescate lo dice', (tester) async {
      await tester.pumpWidget(_app(
        dati: DatiStatistiche(
          riepilogo: RiepilogoGenerale.vuoto,
          specie: const [],
          andamento: const [],
          perCategoria: MedieRaggruppate(const []),
          perSpot: MedieRaggruppate(const []),
          perFascia: MedieRaggruppate(const []),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Nessuna pescata registrata.'), findsOneWidget);
    });
  });
}
