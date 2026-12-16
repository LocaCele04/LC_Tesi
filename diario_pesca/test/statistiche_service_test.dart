import 'package:diario_pesca/data/database_helper.dart';
import 'package:diario_pesca/models/catalogo/caratteristica.dart';
import 'package:diario_pesca/models/catalogo/specie.dart';
import 'package:diario_pesca/models/enums.dart';
import 'package:diario_pesca/models/pescate/pescata.dart';
import 'package:diario_pesca/models/pescate/riepilogo_caratteristica.dart';
import 'package:diario_pesca/models/pescate/riepilogo_specie.dart';
import 'package:diario_pesca/models/statistiche/filtro_statistiche.dart';
import 'package:diario_pesca/models/statistiche/risultati_statistiche.dart';
import 'package:diario_pesca/repositories/catalogo_repository.dart';
import 'package:diario_pesca/repositories/pescate_repository.dart';
import 'package:diario_pesca/services/statistiche_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late DatabaseHelper dbHelper;
  late Database db;
  late CatalogoRepository catalogoRepo;
  late PescateRepository pescateRepo;
  late StatisticheService statistiche;

  setUp(() async {
    dbHelper = DatabaseHelper.inMemory();
    db = await dbHelper.database;
    catalogoRepo = CatalogoRepository(dbHelper: dbHelper);
    pescateRepo = PescateRepository(dbHelper: dbHelper, catalogo: catalogoRepo);
    statistiche = StatisticheService(dbHelper: dbHelper);
  });

  tearDown(() async {
    await dbHelper.close();
  });

  group('StatisticheService - Riepiloghi', () {
    test('getRiepiloghi filtra per pescata e per specie, con i dettagli per caratteristica', () async {
      await db.insert('Categoria', {'nome': 'Generica'});
      await db.insert('Spot', {
        'nome': 'Ponte Ruga',
        'ambiente': 'Torrente',
        'categoria_nome': 'Generica',
      });
      await catalogoRepo.inserisciSpecie(const Specie(nome: 'Trota'));
      await catalogoRepo.inserisciSpecie(const Specie(nome: 'Cavedano'));
      final marmorata = await catalogoRepo.salvaCaratteristica(
        const Caratteristica(specieNome: 'Trota', nome: 'Livrea marmorata'),
      );

      final pescata1 = await pescateRepo.salvaPescata(
        Pescata(
          data: DateTime(2026, 11, 10),
          fasciaOraria: FasciaOraria.alba,
          spotNome: 'Ponte Ruga',
          riepiloghiSpecie: [
            RiepilogoSpecie(
              specieNome: 'Trota',
              quantita: 5,
              dettagli: [
                RiepilogoCaratteristica(caratteristica: marmorata, quantita: 3),
              ],
            ),
            const RiepilogoSpecie(specieNome: 'Cavedano', quantita: 1),
          ],
        ),
      );
      await pescateRepo.salvaPescata(
        Pescata(
          data: DateTime(2026, 11, 12),
          fasciaOraria: FasciaOraria.sera,
          spotNome: 'Ponte Ruga',
          riepiloghiSpecie: const [
            RiepilogoSpecie(specieNome: 'Trota', quantita: 2),
          ],
        ),
      );

      final perPescata1 = await statistiche.getRiepiloghi(pescataId: pescata1.id);
      expect(perPescata1.map((r) => r.specieNome), ['Cavedano', 'Trota']);
      final trota = perPescata1.firstWhere((r) => r.specieNome == 'Trota');
      expect(trota.quantita, 5);
      expect(trota.dettagli.single.quantita, 3);
      expect(trota.dettagli.single.caratteristica.nome, 'Livrea marmorata');

      final perSpecie = await statistiche.getRiepiloghi(specieNome: 'Trota');
      expect(perSpecie.length, 2);
      expect(perSpecie.fold<int>(0, (somma, r) => somma + r.quantita), 7);

      expect(await statistiche.getRiepiloghi(specieNome: 'Luccio'), isEmpty);
    });
  });

  // Storico di fantasia per le statistiche filtrate (a Ponte Ruga si
  // cercano trote, al Lago Nero cavedani):
  //   2025-05-10  Ponte Ruga (Torrente, Valle A)  Trota 3, di cui 1 Over 30
  //   2025-05-10  Lago Nero  (Lago, Valle B)      Cavedano 2   (stessa giornata)
  //   2025-06-01  Ponte Ruga                      nessuna cattura
  //   2026-04-20  Ponte Ruga                      Trota 4, di cui 2 Over 30
  //   2026-04-21  Lago Nero                       Cavedano 1
  //   2026-07-15  Ponte Ruga                      nessuna cattura
  group('StatisticheService - Statistiche filtrate', () {
    late List<int> idPescate;
    late int idOver30;

    Future<void> preparaStorico() async {
      await db.insert('Categoria', {'nome': 'Valle A'});
      await db.insert('Categoria', {'nome': 'Valle B'});
      await db.insert('Spot', {'nome': 'Ponte Ruga', 'ambiente': 'Torrente', 'categoria_nome': 'Valle A'});
      await db.insert('Spot', {'nome': 'Lago Nero', 'ambiente': 'Lago', 'categoria_nome': 'Valle B'});
      await catalogoRepo.inserisciSpecie(const Specie(nome: 'Trota'));
      await catalogoRepo.inserisciSpecie(const Specie(nome: 'Cavedano'));
      final over30 = await catalogoRepo.salvaCaratteristica(
        const Caratteristica(specieNome: 'Trota', nome: 'Over 30'),
      );
      idOver30 = over30.id!;

      Future<int> pescata(DateTime data, String spot, List<RiepilogoSpecie> catture) async {
        final salvata = await pescateRepo.salvaPescata(
          Pescata(
            data: data,
            fasciaOraria: FasciaOraria.mattina,
            spotNome: spot,
            riepiloghiSpecie: catture,
            specieCercate: [spot == 'Ponte Ruga' ? 'Trota' : 'Cavedano'],
          ),
        );
        return salvata.id!;
      }

      idPescate = [
        await pescata(DateTime(2025, 5, 10), 'Ponte Ruga', [
          RiepilogoSpecie(
            specieNome: 'Trota',
            quantita: 3,
            dettagli: [RiepilogoCaratteristica(caratteristica: over30, quantita: 1)],
          ),
        ]),
        await pescata(DateTime(2025, 5, 10), 'Lago Nero', const [
          RiepilogoSpecie(specieNome: 'Cavedano', quantita: 2),
        ]),
        await pescata(DateTime(2025, 6, 1), 'Ponte Ruga', const []),
        await pescata(DateTime(2026, 4, 20), 'Ponte Ruga', [
          RiepilogoSpecie(
            specieNome: 'Trota',
            quantita: 4,
            dettagli: [RiepilogoCaratteristica(caratteristica: over30, quantita: 2)],
          ),
        ]),
        await pescata(DateTime(2026, 4, 21), 'Lago Nero', const [
          RiepilogoSpecie(specieNome: 'Cavedano', quantita: 1),
        ]),
        await pescata(DateTime(2026, 7, 15), 'Ponte Ruga', const []),
      ];
    }

    test('senza pescate tutto è a zero e le medie non esistono', () async {
      final riepilogo = await statistiche.getRiepilogoGenerale(FiltroStatistiche.tuttoLoStorico);
      expect(riepilogo, RiepilogoGenerale.vuoto);
      expect(riepilogo.mediaPerGiornata, isNull);
      expect(riepilogo.quotaSenzaCatture, isNull);
      expect(await statistiche.getStatisticheSpecie(FiltroStatistiche.tuttoLoStorico), isEmpty);
      expect(await statistiche.getAndamentoMensile(FiltroStatistiche.tuttoLoStorico), isEmpty);
      expect(await statistiche.getAnniConPescate(), isEmpty);
    });

    test('il riepilogo conta le giornate: più spot nello stesso giorno sono un\'uscita sola', () async {
      await preparaStorico();

      final tutto = await statistiche.getRiepilogoGenerale(FiltroStatistiche.tuttoLoStorico);
      expect(
        tutto,
        const RiepilogoGenerale(giornate: 5, pescate: 6, catture: 10, giornateSenzaCatture: 2),
      );
      expect(tutto.mediaPerGiornata, 2.0);
      expect(tutto.quotaSenzaCatture, 0.4);
      expect(await statistiche.getAnniConPescate(), [2026, 2025]);
    });

    test('periodo: anno intero e anno fino a un giorno, per il confronto con l\'anno prima', () async {
      await preparaStorico();

      expect(
        await statistiche.getRiepilogoGenerale(const FiltroStatistiche(anno: 2026)),
        const RiepilogoGenerale(giornate: 3, pescate: 3, catture: 5, giornateSenzaCatture: 1),
      );
      expect(
        await statistiche.getRiepilogoGenerale(FiltroStatistiche(anno: 2026, finoA: DateTime(2026, 4, 20))),
        const RiepilogoGenerale(giornate: 1, pescate: 1, catture: 4, giornateSenzaCatture: 0),
      );
      expect(
        await statistiche.getRiepilogoGenerale(const FiltroStatistiche(anno: 2024)),
        RiepilogoGenerale.vuoto,
      );
    });

    test('luogo: ambiente e categoria dello spot', () async {
      await preparaStorico();

      expect(
        await statistiche.getRiepilogoGenerale(const FiltroStatistiche(ambiente: 'Torrente')),
        const RiepilogoGenerale(giornate: 4, pescate: 4, catture: 7, giornateSenzaCatture: 2),
      );
      expect(
        await statistiche.getRiepilogoGenerale(const FiltroStatistiche(categoria: 'Valle B')),
        const RiepilogoGenerale(giornate: 2, pescate: 2, catture: 3, giornateSenzaCatture: 0),
      );
      expect(
        await statistiche.getRiepilogoGenerale(const FiltroStatistiche(ambiente: 'Lago', anno: 2025)),
        const RiepilogoGenerale(giornate: 1, pescate: 1, catture: 2, giornateSenzaCatture: 0),
      );
    });

    test('specie: giornate e cappotti solo dove la si cercava, catture tutte', () async {
      await preparaStorico();

      // Le uscite al Lago Nero (a cavedani) non toccano le trote; i due
      // cappotti a Ponte Ruga sì. Il 2025-05-10 conta una volta sola.
      expect(
        await statistiche.getRiepilogoGenerale(const FiltroStatistiche(specie: {'Trota'})),
        const RiepilogoGenerale(giornate: 4, pescate: 4, catture: 7, giornateSenzaCatture: 2),
      );
      expect(
        await statistiche.getRiepilogoGenerale(const FiltroStatistiche(specie: {'Cavedano'})),
        const RiepilogoGenerale(giornate: 2, pescate: 2, catture: 3, giornateSenzaCatture: 0),
      );

      // Una trota presa per caso al lago, mentre si cercavano cavedani, conta
      // tra le catture ma non tra le giornate: media e cappotti non cambiano
      await db.insert('RiepilogoSpecie', {'pescata_id': idPescate[4], 'specie_nome': 'Trota', 'quantita': 1});
      final conCasuale = await statistiche.getRiepilogoGenerale(const FiltroStatistiche(specie: {'Trota'}));
      expect(
        conCasuale,
        const RiepilogoGenerale(giornate: 4, pescate: 4, catture: 8, giornateSenzaCatture: 2, cattureNonCercate: 1),
      );
      expect(conCasuale.mediaPerGiornata, 7 / 4);
      expect(await statistiche.getAndamentoMensile(const FiltroStatistiche(specie: {'Trota'}, anno: 2026)), const [
        AndamentoMese(anno: 2026, mese: 4, giornate: 1, catture: 5, cattureNonCercate: 1),
        AndamentoMese(anno: 2026, mese: 7, giornate: 1, catture: 0),
      ]);
      // La sezione Specie conta tutte le catture
      expect((await statistiche.getStatisticheSpecie(const FiltroStatistiche(specie: {'Trota'}))).single.catture, 8);
    });

    test('più specie insieme: stessa regola, ogni cattura vale solo se la sua specie si cercava', () async {
      await preparaStorico();
      const gruppo = FiltroStatistiche(specie: {'Trota', 'Cavedano'});
      expect(
        await statistiche.getRiepilogoGenerale(gruppo),
        const RiepilogoGenerale(giornate: 5, pescate: 6, catture: 10, giornateSenzaCatture: 2),
      );

      // Una trota al lago mentre si cercavano cavedani e un cavedano nel
      // torrente mentre si cercavano trote: contano tra le catture, ma come
      // non cercate. Il 2025-06-01 resta un cappotto anche per il gruppo.
      await db.insert('RiepilogoSpecie', {'pescata_id': idPescate[4], 'specie_nome': 'Trota', 'quantita': 1});
      await db.insert('RiepilogoSpecie', {'pescata_id': idPescate[2], 'specie_nome': 'Cavedano', 'quantita': 1});
      final conCasuali = await statistiche.getRiepilogoGenerale(gruppo);
      expect(
        conCasuali,
        const RiepilogoGenerale(giornate: 5, pescate: 6, catture: 12, giornateSenzaCatture: 2, cattureNonCercate: 2),
      );
      expect(conCasuali.mediaPerGiornata, 2.0);
      // Da sola la specie segue la stessa regola
      expect(
        await statistiche.getRiepilogoGenerale(const FiltroStatistiche(specie: {'Cavedano'})),
        const RiepilogoGenerale(giornate: 2, pescate: 2, catture: 4, giornateSenzaCatture: 0, cattureNonCercate: 1),
      );
      // La sezione Specie mostra le specie scelte, ognuna con tutte le sue catture
      expect(await statistiche.getStatisticheSpecie(gruppo), const [
        StatisticaSpecie(
          specieNome: 'Trota',
          catture: 8,
          giornate: 3,
          caratteristiche: [CattureCaratteristica(nome: 'Over 30', catture: 3)],
        ),
        StatisticaSpecie(specieNome: 'Cavedano', catture: 4, giornate: 3),
      ]);
      // Il filtro non dipende dall'ordine delle specie
      expect(const FiltroStatistiche(specie: {'Cavedano', 'Trota'}), gruppo);
    });

    test('medie per spot, categoria e fascia oraria: per pescata, ordinate per media pesata', () async {
      await preparaStorico();

      final perSpot = await statistiche.getMediePer(Raggruppamento.spot, FiltroStatistiche.tuttoLoStorico);
      expect(perSpot.gruppi, const [
        MediaPerGruppo(chiave: 'Ponte Ruga', uscite: 4, catture: 7),
        MediaPerGruppo(chiave: 'Lago Nero', uscite: 2, catture: 3),
      ]);
      expect(perSpot.mediaGenerale, closeTo(10 / 6, 1e-9));
      expect(
        (await statistiche.getMediePer(Raggruppamento.categoria, FiltroStatistiche.tuttoLoStorico)).gruppi,
        const [
          MediaPerGruppo(chiave: 'Valle A', uscite: 4, catture: 7),
          MediaPerGruppo(chiave: 'Valle B', uscite: 2, catture: 3),
        ],
      );

      // Con la specie contano solo le uscite in cui la si cercava: il lago
      // (a cavedani) sparisce dalle trote anche con una trota presa per caso
      await db.insert('RiepilogoSpecie', {'pescata_id': idPescate[4], 'specie_nome': 'Trota', 'quantita': 1});
      expect(
        (await statistiche.getMediePer(Raggruppamento.spot, const FiltroStatistiche(specie: {'Trota'}))).gruppi,
        const [MediaPerGruppo(chiave: 'Ponte Ruga', uscite: 4, catture: 7)],
      );
      await db.delete('RiepilogoSpecie', where: 'pescata_id = ? AND specie_nome = ?', whereArgs: [idPescate[4], 'Trota']);

      // Fascia oraria: un'uscita all'alba con 3 trote supera le cinque di
      // mattina con 7 catture, ma con la media pesata e non a 3 contro 1,4
      await db.update('Pescata', {'fasciaOraria': 'alba'}, where: 'id = ?', whereArgs: [idPescate[0]]);
      final perFascia = await statistiche.getMediePer(Raggruppamento.fasciaOraria, FiltroStatistiche.tuttoLoStorico);
      expect(perFascia.gruppi.map((g) => (g.chiave, g.uscite, g.catture)), [('alba', 1, 3), ('mattina', 5, 7)]);
      expect(perFascia.gruppi.first.mediaPesata(perFascia.mediaGenerale), closeTo((3 + 2 * 10 / 6) / 3, 1e-9));
    });

    test('media pesata: un\'uscita conta un terzo, ma non va da sola in cima o in fondo', () {
      const rioAlto = MediaPerGruppo(chiave: 'Rio Alto', uscite: 3, catture: 15);
      const rioNuovo = MediaPerGruppo(chiave: 'Rio Nuovo', uscite: 1, catture: 6);
      const ponteRuga = MediaPerGruppo(chiave: 'Ponte Ruga', uscite: 40, catture: 80);
      const fossoSecco = MediaPerGruppo(chiave: 'Fosso Secco', uscite: 1, catture: 0);
      expect(rioNuovo.mediaReale, 6);
      expect(rioNuovo.mediaPesata(2), closeTo(10 / 3, 1e-9));
      expect(rioAlto.mediaPesata(2), closeTo(19 / 5, 1e-9));
      expect(ponteRuga.mediaPesata(2), closeTo(2, 1e-9));
      expect(fossoSecco.mediaPesata(2), closeTo(4 / 3, 1e-9));
      expect(
        MedieRaggruppate([fossoSecco, ponteRuga, rioNuovo, rioAlto]).gruppi.map((g) => g.chiave),
        ['Rio Alto', 'Rio Nuovo', 'Ponte Ruga', 'Fosso Secco'],
      );
      expect(MedieRaggruppate(const []).mediaGenerale, 0);
    });

    test('caratteristica: contano solo le catture con lei, le uscite restano quelle a trote', () async {
      await preparaStorico();
      final filtro = FiltroStatistiche(specie: const {'Trota'}, caratteristiche: {idOver30});

      // 3 trote Over 30 in 4 giornate a trote; senza Over 30 il 2025-06-01
      // e il 2026-07-15 (le altre due giornate ne hanno)
      final riepilogo = await statistiche.getRiepilogoGenerale(filtro);
      expect(riepilogo, const RiepilogoGenerale(giornate: 4, pescate: 4, catture: 3, giornateSenzaCatture: 2));
      expect(riepilogo.mediaPerGiornata, 0.75);
      expect(await statistiche.getAndamentoMensile(filtro.copyWith(anno: 2026)), const [
        AndamentoMese(anno: 2026, mese: 4, giornate: 1, catture: 2),
        AndamentoMese(anno: 2026, mese: 7, giornate: 1, catture: 0),
      ]);
      expect((await statistiche.getMediePer(Raggruppamento.spot, filtro)).gruppi, const [
        MediaPerGruppo(chiave: 'Ponte Ruga', uscite: 4, catture: 3),
      ]);

      // Cambiando specie la caratteristica si toglie; con la stessa resta
      expect(filtro.copyWith(specie: {'Cavedano'}).caratteristiche, isEmpty);
      expect(filtro.copyWith(anno: 2026).caratteristiche, {idOver30});
      expect(filtro.copyWith(caratteristiche: {}), const FiltroStatistiche(specie: {'Trota'}));
    });

    test('più caratteristiche insieme: le catture si sommano', () async {
      await preparaStorico();
      // Una trota Over 40 il 2026-04-20, segnata solo nella soglia più alta
      final over40 = await catalogoRepo.salvaCaratteristica(
        const Caratteristica(specieNome: 'Trota', nome: 'Over 40'),
      );
      final riepilogo = (await db.query(
        'RiepilogoSpecie',
        where: 'pescata_id = ? AND specie_nome = ?',
        whereArgs: [idPescate[3], 'Trota'],
      )).single;
      await db.insert('DettaglioRiepilogo', {
        'riepilogo_specie_id': riepilogo['id'],
        'caratteristica_id': over40.id,
        'specie_nome': 'Trota',
        'quantita': 1,
      });

      // Over 30 (1 + 2) più Over 40 (1): 4 trote "belle" in 4 giornate a trote
      expect(
        await statistiche.getRiepilogoGenerale(
          FiltroStatistiche(specie: const {'Trota'}, caratteristiche: {idOver30, over40.id!}),
        ),
        const RiepilogoGenerale(giornate: 4, pescate: 4, catture: 4, giornateSenzaCatture: 2),
      );
      // Il filtro non dipende dall'ordine delle caratteristiche
      expect(
        FiltroStatistiche(specie: const {'Trota'}, caratteristiche: {over40.id!, idOver30}),
        FiltroStatistiche(specie: const {'Trota'}, caratteristiche: {idOver30, over40.id!}),
      );
    });

    test('una pescata senza spot conta nello storico ma non nei filtri sul luogo', () async {
      await preparaStorico();
      await db.update('Pescata', {'spot_nome': null}, where: 'id = ?', whereArgs: [idPescate[4]]);

      expect(
        (await statistiche.getRiepilogoGenerale(FiltroStatistiche.tuttoLoStorico)).giornate,
        5,
      );
      expect(
        await statistiche.getRiepilogoGenerale(const FiltroStatistiche(categoria: 'Valle B')),
        const RiepilogoGenerale(giornate: 1, pescate: 1, catture: 2, giornateSenzaCatture: 0),
      );
    });

    test('statistiche per specie: catture, giornate con catture e caratteristiche', () async {
      await preparaStorico();

      expect(await statistiche.getStatisticheSpecie(FiltroStatistiche.tuttoLoStorico), const [
        StatisticaSpecie(
          specieNome: 'Trota',
          catture: 7,
          giornate: 2,
          caratteristiche: [CattureCaratteristica(nome: 'Over 30', catture: 3)],
        ),
        StatisticaSpecie(specieNome: 'Cavedano', catture: 3, giornate: 2),
      ]);
      expect(await statistiche.getStatisticheSpecie(const FiltroStatistiche(anno: 2026)), const [
        StatisticaSpecie(
          specieNome: 'Trota',
          catture: 4,
          giornate: 1,
          caratteristiche: [CattureCaratteristica(nome: 'Over 30', catture: 2)],
        ),
        StatisticaSpecie(specieNome: 'Cavedano', catture: 1, giornate: 1),
      ]);
      expect(await statistiche.getStatisticheSpecie(const FiltroStatistiche(specie: {'Cavedano'})), const [
        StatisticaSpecie(specieNome: 'Cavedano', catture: 3, giornate: 2),
      ]);
      expect(await statistiche.getStatisticheSpecie(const FiltroStatistiche(ambiente: 'Mare')), isEmpty);
    });

    test('andamento mensile: giornate e catture per mese di ogni anno', () async {
      await preparaStorico();

      expect(await statistiche.getAndamentoMensile(FiltroStatistiche.tuttoLoStorico), const [
        AndamentoMese(anno: 2025, mese: 5, giornate: 1, catture: 5),
        AndamentoMese(anno: 2025, mese: 6, giornate: 1, catture: 0),
        AndamentoMese(anno: 2026, mese: 4, giornate: 2, catture: 5),
        AndamentoMese(anno: 2026, mese: 7, giornate: 1, catture: 0),
      ]);
      expect(await statistiche.getAndamentoMensile(const FiltroStatistiche(specie: {'Trota'}, anno: 2026)), const [
        AndamentoMese(anno: 2026, mese: 4, giornate: 1, catture: 4),
        AndamentoMese(anno: 2026, mese: 7, giornate: 1, catture: 0),
      ]);
    });
  });
}
