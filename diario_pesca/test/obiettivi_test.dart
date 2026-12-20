import 'package:diario_pesca/data/database_helper.dart';
import 'package:diario_pesca/models/catalogo/caratteristica.dart';
import 'package:diario_pesca/models/catalogo/specie.dart';
import 'package:diario_pesca/models/enums.dart';
import 'package:diario_pesca/models/obiettivi/obiettivo.dart';
import 'package:diario_pesca/models/obiettivi/progresso_obiettivo.dart';
import 'package:diario_pesca/models/pescate/pescata.dart';
import 'package:diario_pesca/models/pescate/riepilogo_caratteristica.dart';
import 'package:diario_pesca/models/pescate/riepilogo_specie.dart';
import 'package:diario_pesca/repositories/catalogo_repository.dart';
import 'package:diario_pesca/repositories/obiettivi_repository.dart';
import 'package:diario_pesca/repositories/pescate_repository.dart';
import 'package:diario_pesca/services/statistiche_service.dart';
import 'package:diario_pesca/ui/screens/modulo_obiettivo_screen.dart';
import 'package:diario_pesca/ui/screens/obiettivi_screen.dart';
import 'package:diario_pesca/ui/state/dipendenze.dart';
import 'package:diario_pesca/ui/state/obiettivi_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Dati di fantasia: Ponte Ruga e Lago Nero, trote e cavedani.

const _marmorata = Caratteristica(id: 7, specieNome: 'Trota', nome: 'Marmorata');

ProgressoObiettivo _progresso(int id, String specie, int quantita, int catture,
        {int anno = 2026, Caratteristica? caratteristica}) =>
    ProgressoObiettivo(
      obiettivo: Obiettivo(id: id, specieNome: specie, anno: anno, quantita: quantita, caratteristica: caratteristica),
      catture: catture,
    );

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Obiettivi - catture dal database', () {
    late DatabaseHelper dbHelper;
    late CatalogoRepository catalogo;
    late PescateRepository pescate;
    late ObiettiviRepository obiettivi;
    late StatisticheService statistiche;
    late Caratteristica marmorata;

    Future<void> pescata(DateTime data, List<RiepilogoSpecie> catture, {List<String> cercate = const []}) =>
        pescate.salvaPescata(
          Pescata(
            data: data,
            fasciaOraria: FasciaOraria.mattina,
            spotNome: 'Ponte Ruga',
            riepiloghiSpecie: catture,
            specieCercate: cercate,
          ),
        );

    setUp(() async {
      dbHelper = DatabaseHelper.inMemory();
      final db = await dbHelper.database;
      catalogo = CatalogoRepository(dbHelper: dbHelper);
      pescate = PescateRepository(dbHelper: dbHelper, catalogo: catalogo);
      obiettivi = ObiettiviRepository(dbHelper: dbHelper, catalogo: catalogo);
      statistiche = StatisticheService(dbHelper: dbHelper);
      await db.insert('Categoria', {'nome': 'Valle A'});
      await db.insert('Spot', {'nome': 'Ponte Ruga', 'ambiente': 'Torrente', 'categoria_nome': 'Valle A'});
      await catalogo.inserisciSpecie(const Specie(nome: 'Trota'));
      await catalogo.inserisciSpecie(const Specie(nome: 'Cavedano'));
      marmorata = await catalogo.salvaCaratteristica(const Caratteristica(specieNome: 'Trota', nome: 'Marmorata'));
    });

    tearDown(() async => dbHelper.close());

    test('contano i riepiloghi (o i dettagli) delle pescate dell\'anno, anche se la specie non si cercava', () async {
      await pescata(DateTime(2025, 6, 1), const [RiepilogoSpecie(specieNome: 'Trota', quantita: 9)], cercate: ['Trota']);
      await pescata(
        DateTime(2026, 4, 20),
        [
          RiepilogoSpecie(
            specieNome: 'Trota',
            quantita: 4,
            dettagli: [RiepilogoCaratteristica(caratteristica: marmorata, quantita: 1)],
          ),
        ],
        cercate: ['Trota'],
      );
      // Trote prese cercando cavedani: per un obiettivo contano
      await pescata(
        DateTime(2026, 5, 3),
        [
          RiepilogoSpecie(
            specieNome: 'Trota',
            quantita: 2,
            dettagli: [RiepilogoCaratteristica(caratteristica: marmorata, quantita: 2)],
          ),
        ],
        cercate: ['Cavedano'],
      );

      final trota2026 = await obiettivi.salvaObiettivo(const Obiettivo(specieNome: 'Trota', anno: 2026, quantita: 10));
      final marmorate2026 = await obiettivi.salvaObiettivo(
        Obiettivo(specieNome: 'Trota', anno: 2026, quantita: 3, caratteristica: marmorata),
      );
      final cavedano2026 = await obiettivi.salvaObiettivo(const Obiettivo(specieNome: 'Cavedano', anno: 2026, quantita: 5));
      final trota2025 = await obiettivi.salvaObiettivo(const Obiettivo(specieNome: 'Trota', anno: 2025, quantita: 8));

      expect(await statistiche.getCatturePerObiettivo(), {
        trota2026.id!: 6,
        marmorate2026.id!: 3,
        cavedano2026.id!: 0,
        trota2025.id!: 9,
      });
      expect(await statistiche.getCatturePerObiettivo(anno: 2025), {trota2025.id!: 9});

      final progressi = await leggiProgressi(obiettivi, statistiche, anno: 2026);
      // Ordine: specie, e per la stessa specie prima quello generico
      expect([for (final p in progressi) nomeObiettivo(p.obiettivo)], ['Cavedano', 'Trota', 'Trota · Marmorata']);
      expect([for (final p in progressi) p.raggiunto], [false, false, true]);
    });

    test('obiettiviAppenaRaggiunti trova solo quelli raggiunti con l\'ultima pescata', () async {
      final trota = await obiettivi.salvaObiettivo(const Obiettivo(specieNome: 'Trota', anno: 2026, quantita: 5));
      await pescata(DateTime(2026, 4, 20), const [RiepilogoSpecie(specieNome: 'Trota', quantita: 3)]);

      final prima = await obiettiviRaggiunti(obiettivi, statistiche);
      expect(prima, isEmpty);
      await pescata(DateTime(2026, 4, 27), const [RiepilogoSpecie(specieNome: 'Trota', quantita: 2)]);
      final appena = await obiettiviAppenaRaggiunti(obiettivi, statistiche, prima);
      expect([for (final p in appena) p.obiettivo.id], [trota.id]);
      expect(appena.single.catture, 5);

      // Già raggiunto: la pescata successiva non lo segnala di nuovo
      final dopo = await obiettiviRaggiunti(obiettivi, statistiche);
      await pescata(DateTime(2026, 5, 2), const [RiepilogoSpecie(specieNome: 'Trota', quantita: 1)]);
      expect(await obiettiviAppenaRaggiunti(obiettivi, statistiche, dopo), isEmpty);
      // Senza la lettura di prima nessun avviso
      expect(await obiettiviAppenaRaggiunti(obiettivi, statistiche, null), isEmpty);
    });
  });

  group('Obiettivi - regole', () {
    test('progresso: raggiunto, mancanti e barra', () {
      final meta = _progresso(1, 'Trota', 50, 34);
      expect((meta.raggiunto, meta.mancanti, meta.frazione), (false, 16, 34 / 50));
      final oltre = _progresso(2, 'Trota', 5, 7);
      expect((oltre.raggiunto, oltre.mancanti, oltre.frazione), (true, 0, 1.0));
    });

    test('un solo obiettivo per specie, o per caratteristica, nello stesso anno', () {
      const generico = Obiettivo(id: 1, specieNome: 'Trota', anno: 2026, quantita: 50);
      const conMarmorata = Obiettivo(id: 2, specieNome: 'Trota', anno: 2026, quantita: 5, caratteristica: _marmorata);
      final altri = [generico, conMarmorata];

      expect(problemiObiettivo(const Obiettivo(specieNome: 'Trota', anno: 2026, quantita: 40), altri), [
        'C\'è già un obiettivo per Trota nel 2026: modifica quello.',
      ]);
      // La stessa caratteristica scritta ora, con maiuscole diverse
      expect(
        problemiObiettivo(
          const Obiettivo(
            specieNome: 'Trota',
            anno: 2026,
            quantita: 3,
            caratteristica: Caratteristica(specieNome: 'Trota', nome: ' marmorata'),
          ),
          altri,
        ),
        hasLength(1),
      );
      // Modificare quello esistente, un altro anno, un'altra specie: va bene
      expect(problemiObiettivo(generico.copyWith(quantita: 60), altri), isEmpty);
      expect(problemiObiettivo(const Obiettivo(specieNome: 'Trota', anno: 2027, quantita: 40), altri), isEmpty);
      expect(problemiObiettivo(const Obiettivo(specieNome: 'Cavedano', anno: 2026, quantita: 40), altri), isEmpty);

      expect(problemiObiettivo(const Obiettivo(specieNome: 'Cavedano', anno: 2026, quantita: 0), altri), [
        'Indica quante catture vuoi fare: almeno 1.',
      ]);
    });

    test('anni da scegliere: il prossimo, quello in corso, quelli con pescate o obiettivi', () {
      expect(anniObiettivi(annoInCorso: 2026), [2027, 2026]);
      expect(anniObiettivi(annoInCorso: 2026, conPescate: [2024, 2026], conObiettivi: [2025, 2028]), [
        2028,
        2027,
        2026,
        2025,
        2024,
      ]);
    });

    test('testo dell\'avviso', () {
      expect(
        messaggioObiettiviRaggiunti([_progresso(1, 'Trota fario', 50, 50)]),
        'Obiettivo raggiunto: Trota fario, 50 nel 2026',
      );
      expect(
        messaggioObiettiviRaggiunti([
          _progresso(1, 'Trota fario', 50, 51),
          _progresso(2, 'Trota', 5, 5, caratteristica: _marmorata),
        ]),
        'Obiettivi raggiunti: Trota fario, 50 nel 2026; Trota · Marmorata, 5 nel 2026',
      );
    });
  });

  group('ObiettiviScreen', () {
    final perAnno = {
      2026: [
        _progresso(1, 'Trota', 50, 34),
        _progresso(2, 'Trota', 5, 6, caratteristica: _marmorata),
      ],
      2025: [
        _progresso(3, 'Cavedano', 10, 9, anno: 2025),
      ],
    };

    Widget app() => ProviderScope(
          overrides: [
            obiettiviAnnoProvider.overrideWith((ref, anno) async => perAnno[anno] ?? const []),
            anniObiettiviProvider.overrideWith((ref) async => [2027, 2026, 2025]),
            orologioProvider.overrideWith((ref) => () => DateTime(2026, 12, 20, 12)),
          ],
          retry: (tentativo, errore) => null,
          child: const MaterialApp(home: ObiettiviScreen()),
        );

    testWidgets('anno in corso: barre, catture e quanto manca', (tester) async {
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();

      expect(find.widgetWithText(FilterChip, '2026'), findsOneWidget);
      expect(find.text('1 di 2 raggiunti'), findsOneWidget);
      expect(find.text('34 / 50'), findsOneWidget);
      expect(find.text('Ne mancano 16'), findsOneWidget);
      expect(find.text('Trota · Marmorata'), findsOneWidget);
      expect(find.text('6 / 5'), findsOneWidget);
      expect(find.text('Raggiunto'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNWidgets(2));
    });

    testWidgets('un anno concluso è il riepilogo: mancati con il numero finale', (tester) async {
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilterChip, '2026'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, '2025'));
      await tester.pumpAndSettle();

      expect(find.text('2025 concluso: 0 di 1 raggiunto'), findsOneWidget);
      expect(find.text('9 / 10'), findsOneWidget);
      expect(find.text('Non raggiunto: ne è mancata 1'), findsOneWidget);
    });

    testWidgets('un anno senza obiettivi spiega come aggiungerli', (tester) async {
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilterChip, '2026'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, '2027'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Nessun obiettivo per il 2027'), findsOneWidget);
    });

    testWidgets('toccando un obiettivo si apre il modulo per modificarlo', (tester) async {
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      await tester.tap(find.text('34 / 50'));
      await tester.pumpAndSettle();

      expect(find.text('Modifica obiettivo'), findsOneWidget);
      expect(find.byTooltip('Elimina'), findsOneWidget);
      expect(tester.widget<ModuloObiettivoScreen>(find.byType(ModuloObiettivoScreen)).obiettivo?.id, 1);
      expect(find.widgetWithText(TextField, '50'), findsOneWidget);
    });

    testWidgets('il modulo nuovo senza specie non si salva', (tester) async {
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Obiettivo'));
      await tester.pumpAndSettle();
      expect(find.text('Nuovo obiettivo'), findsOneWidget);
      expect(find.byTooltip('Elimina'), findsNothing);

      await tester.ensureVisible(find.text('Salva obiettivo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Salva obiettivo'));
      await tester.pumpAndSettle();
      expect(find.text('• Scegli la specie.'), findsOneWidget);
    });
  });
}
