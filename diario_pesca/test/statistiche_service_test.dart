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

    test('voto: fattori sullo storico, stima corretta e dato reale invariato', () async {
      await preparaStorico();
      // Senza voti nessuna correzione: le medie restano quelle di prima
      expect((await statistiche.getFattoriVoto()).attivi, isFalse);
      expect(
        (await statistiche.getMediePer(Raggruppamento.spot, FiltroStatistiche.tuttoLoStorico)).gruppi.first,
        const MediaPerGruppo(chiave: 'Ponte Ruga', uscite: 4, catture: 7),
      );

      // A Ponte Ruga (trote, Valle A): 4 trote "bene", 3 "normale", cappotto "male"
      Future<void> vota(int i, VotoPescata voto) =>
          db.update('Pescata', {'voto': voto.name}, where: 'id = ?', whereArgs: [idPescate[i]]);
      await vota(3, VotoPescata.bene);
      await vota(0, VotoPescata.normale);
      await vota(2, VotoPescata.male);

      // Atteso di Ponte Ruga: 7 trote in 4 uscite = 1,75. Rapporti: bene 16/7,
      // normale 12/7, male 0; con 10 giornate neutre: bene 86/77, normale
      // 82/77, male 70/77. Fattori rispetto a normale: bene 41/43, male 41/35.
      final fattori = await statistiche.getFattoriVoto();
      expect(fattori.giornateVotate, 3);
      expect(fattori.fattore(VotoPescata.normale), 1);
      expect(fattori.fattore(VotoPescata.bene), closeTo(41 / 43, 1e-9));
      expect(fattori.fattore(VotoPescata.male), closeTo(41 / 35, 1e-9));
      expect(fattori.fattore(null), 1);

      // La stima usa le catture corrette, la riga sotto resta quella vera;
      // al Lago Nero nessun voto, quindi nessuna correzione
      final perSpot = await statistiche.getMediePer(Raggruppamento.spot, FiltroStatistiche.tuttoLoStorico);
      final ponteRuga = perSpot.gruppi.firstWhere((g) => g.chiave == 'Ponte Ruga');
      expect((ponteRuga.uscite, ponteRuga.catture), (4, 7));
      expect(ponteRuga.cattureCorrette, closeTo(3 + 4 * 41 / 43, 1e-9));
      expect(perSpot.gruppi.firstWhere((g) => g.chiave == 'Lago Nero').cattureCorrette, closeTo(3, 1e-9));
      expect(perSpot.mediaGenerale, closeTo((3 + 4 * 41 / 43 + 3) / 6, 1e-9));

      // I fattori non cambiano con il filtro: con il solo 2026 resta 4 × 41/43
      final solo2026 = await statistiche.getMediePer(Raggruppamento.spot, const FiltroStatistiche(anno: 2026));
      expect(solo2026.gruppi.firstWhere((g) => g.chiave == 'Ponte Ruga').cattureCorrette, closeTo(4 * 41 / 43, 1e-9));
    });

    test('sforzo: le pescate brevi contano meno come uscite nella stima, il dato reale resta', () async {
      await preparaStorico();
      // Il cappotto del 2025-06-01 a Ponte Ruga: poche pozze
      await db.update('Pescata', {'sforzo': 'poco'}, where: 'id = ?', whereArgs: [idPescate[2]]);
      await db.update('Pescata', {'sforzo': 'tutto'}, where: 'id = ?', whereArgs: [idPescate[0]]);
      final perSpot = await statistiche.getMediePer(Raggruppamento.spot, FiltroStatistiche.tuttoLoStorico);
      final ponteRuga = perSpot.gruppi.firstWhere((g) => g.chiave == 'Ponte Ruga');
      expect((ponteRuga.uscite, ponteRuga.catture), (4, 7));
      expect(ponteRuga.uscitePesate, closeTo(3 + 1 / 4, 1e-9));
      // Al Lago Nero tutte intere: nessun peso
      expect(perSpot.gruppi.firstWhere((g) => g.chiave == 'Lago Nero').uscitePesate, isNull);
      // Media generale e stima sulle uscite pesate: 10 catture in 5,25 uscite
      expect(perSpot.mediaGenerale, closeTo(10 / (5 + 1 / 4), 1e-9));
      expect(
        ponteRuga.mediaPesata(perSpot.mediaGenerale),
        closeTo((7 + 2 * perSpot.mediaGenerale) / (3 + 1 / 4 + 2), 1e-9),
      );
      // Anche le classifiche sul meteo pesano le uscite (senza meteo qui non ce ne sono)
      final meteo = await statistiche.getStatisticheMeteo(FiltroStatistiche.tuttoLoStorico);
      expect(meteo.usciteConMeteo, 0);
    });

    test('meteo: classi di pioggia, pressione, vento e temperatura; senza meteo si conta a parte', () async {
      await preparaStorico();

      // Meteo di fantasia per tre pescate a Ponte Ruga, ognuna con la sua
      // cella: pioggia uguale per i 30 giorni prima, e ore del giorno prima
      // e del giorno della pescata (in UTC) con valori costanti.
      var cella = 0;
      Future<void> meteo(
        int pescataId,
        DateTime data, {
        required double pioggiaAlGiorno,
        required double pressionePrima,
        required double pressione,
        required double vento,
        required double temperatura,
      }) async {
        cella++;
        final id = await db.insert('CellaMeteo', {'latitudine': 44.26, 'longitudine': 8.14 + cella / 100, 'elevazione': 100});
        String giorno(DateTime d) =>
            '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
        await db.insert('PescataMeteo', {
          'pescata_id': pescataId,
          'cella_id': id,
          'data': giorno(data),
          'latitudine': 44.26,
          'longitudine': 8.14,
        });
        for (var i = 1; i <= 30; i++) {
          await db.insert('MeteoGiornaliero', {
            'cella_id': id,
            'data': giorno(DateTime(data.year, data.month, data.day - i)),
            'pioggia_mm': pioggiaAlGiorno,
          });
        }
        for (var i = -1; i <= 0; i++) {
          final d = DateTime.utc(data.year, data.month, data.day + i);
          for (var h = 0; h < 24; h++) {
            await db.insert('MeteoOrario', {
              'cella_id': id,
              'data_ora': '${giorno(d)}T${h.toString().padLeft(2, '0')}:00',
              'pressione': i < 0 ? pressionePrima : pressione,
              'vento': vento,
              'temperatura': temperatura,
            });
          }
        }
      }

      // 2025-05-10, 3 trote: asciutto, pressione normale e stabile, calmo, 12 °C
      await meteo(idPescate[0], DateTime(2025, 5, 10),
          pioggiaAlGiorno: 0, pressionePrima: 1015, pressione: 1015, vento: 5, temperatura: 12);
      // 2025-06-01, cappotto: 3 mm al giorno, pressione bassa in calo, vento forte, 22 °C
      await meteo(idPescate[2], DateTime(2025, 6, 1),
          pioggiaAlGiorno: 3, pressionePrima: 1012, pressione: 1005, vento: 30, temperatura: 22);
      // 2026-04-20, 4 trote: 10 mm al giorno, pressione alta in aumento, vento moderato, 3 °C
      await meteo(idPescate[3], DateTime(2026, 4, 20),
          pioggiaAlGiorno: 10, pressionePrima: 1020, pressione: 1025, vento: 15, temperatura: 3);

      List<(String, int, int)> classi(MedieRaggruppate m) =>
          [for (final g in m.gruppi) (g.chiave, g.uscite, g.catture)]..sort((a, b) => a.$1.compareTo(b.$1));

      final m = await statistiche.getStatisticheMeteo(FiltroStatistiche.tuttoLoStorico);
      expect(m.giorniPioggia, 7);
      expect(m.usciteConMeteo, 3);
      expect(m.usciteSenzaMeteo, 3);
      expect(classi(m.pioggia), [('media', 1, 0), ('molta', 1, 4), ('nessuna', 1, 3)]);
      // Ultima pioggia di almeno 5 mm: ieri con 10 mm al giorno; con 0 o
      // 3 mm al giorno mai nei 30 giorni, quindi "più di 14 giorni"
      expect(classi(m.giorniDallaPioggia), [('g1', 1, 4), ('g15', 2, 3)]);
      expect(classi(m.andamentoPressione), [('aumento', 1, 4), ('calo', 1, 0), ('stabile', 1, 3)]);
      expect(classi(m.pressione), [('alta', 1, 4), ('bassa', 1, 0), ('normale', 1, 3)]);
      expect(classi(m.vento), [('calmo', 1, 3), ('forte', 1, 0), ('moderato', 1, 4)]);
      expect(classi(m.temperatura), [('t0', 1, 4), ('t2', 1, 3), ('t4', 1, 0)]);

      // La pioggia si misura sui giorni scelti: 3 mm al giorno sono "media"
      // su 7 giorni (21 mm) come su 14 (42 mm)
      final quattordici = await statistiche.getStatisticheMeteo(FiltroStatistiche.tuttoLoStorico, giorniPioggia: 14);
      expect(classi(quattordici.pioggia), [('media', 1, 0), ('molta', 1, 4), ('nessuna', 1, 3)]);
      // I giorni dall'ultima pioggia non dipendono dai giorni scelti
      expect(classi(quattordici.giorniDallaPioggia), [('g1', 1, 4), ('g15', 2, 3)]);

      // Una pioggia forte 5 giorni prima e una debole ieri: conta quella forte
      await db.update('MeteoGiornaliero', {'pioggia_mm': 4},
          where: 'data = ? AND cella_id = (SELECT cella_id FROM PescataMeteo WHERE pescata_id = ?)',
          whereArgs: ['2025-05-09', idPescate[0]]);
      await db.update('MeteoGiornaliero', {'pioggia_mm': 12},
          where: 'data = ? AND cella_id = (SELECT cella_id FROM PescataMeteo WHERE pescata_id = ?)',
          whereArgs: ['2025-05-05', idPescate[0]]);
      final dopo = await statistiche.getStatisticheMeteo(FiltroStatistiche.tuttoLoStorico);
      expect(classi(dopo.giorniDallaPioggia), [('g1', 1, 4), ('g15', 1, 0), ('g4', 1, 3)]);

      // Con la specie contano solo le uscite in cui la si cercava: niente
      // lago, e le tre uscite senza meteo diventano una sola
      final trote = await statistiche.getStatisticheMeteo(const FiltroStatistiche(specie: {'Trota'}));
      expect(trote.usciteConMeteo, 3);
      expect(trote.usciteSenzaMeteo, 1);
    });

    test('classi del meteo: soglie per giorno di pioggia, pressione, vento, temperatura', () {
      // 45 mm sono "molta" in 3 giorni, "tanta" in 7, "media" in 14 (e "poca"
      // in 30: la funzione vale per ogni finestra anche se l'app non la propone)
      expect(StatisticheMeteo.classePioggia(45, 3), 'molta');
      expect(StatisticheMeteo.classePioggia(45, 7), 'tanta');
      expect(StatisticheMeteo.classePioggia(45, 14), 'media');
      expect(StatisticheMeteo.classePioggia(45, 30), 'poca');
      expect(StatisticheMeteo.classePioggia(0, 7), 'nessuna');
      // Giorni dall'ultima pioggia: 1 ieri, poi 2–3, 4–7, 8–14, oltre 14
      expect([for (final g in [1, 2, 3, 4, 7, 8, 14, 15, 30]) StatisticheMeteo.classeGiorniDallaPioggia(g)],
          ['g1', 'g2', 'g2', 'g4', 'g4', 'g8', 'g8', 'g15', 'g15']);
      // La soglia appartiene alla classe sopra
      expect(StatisticheMeteo.classePressione(1010), 'normale');
      expect(StatisticheMeteo.classePressione(1020), 'alta');
      expect(StatisticheMeteo.classeAndamento(-3), 'calo');
      expect(StatisticheMeteo.classeAndamento(2.9), 'stabile');
      expect(StatisticheMeteo.classeVento(25), 'forte');
      expect(StatisticheMeteo.classeTemperatura(4.9), 't0');
      expect(StatisticheMeteo.classeTemperatura(25), 't5');
      expect(() => statistiche.getStatisticheMeteo(FiltroStatistiche.tuttoLoStorico, giorniPioggia: 31), throwsArgumentError);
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

  group('FattoriVoto - Calcolo', () {
    GiornataPerFattori g(int catture, [VotoPescata? voto, String categoria = 'Valle', String specie = 'Trota']) =>
        GiornataPerFattori(categoria: categoria, specieCercate: [specie], catture: catture, voto: voto);

    test('senza voti nessuna correzione', () {
      final f = FattoriVoto.calcola([g(3), g(5), g(0)]);
      expect(f.attivi, isFalse);
      expect(f.fattore(VotoPescata.bene), 1);
      expect(FattoriVoto.calcola(const []).attivi, isFalse);
    });

    test('calcolo a mano: rapporti sull\'atteso, 10 giornate neutre, fattori rispetto a normale', () {
      // 16 uscite comparabili con media 3: dieci senza voto da 3, due "bene" da 6,
      // due "normale" da 3, due "male" a zero. Rapporti: bene (2 + 2 + 10) / 12,
      // normale (1 + 1 + 10) / 12 = 1, male 10 / 12.
      final f = FattoriVoto.calcola([
        for (var i = 0; i < 10; i++) g(3),
        g(6, VotoPescata.bene),
        g(6, VotoPescata.bene),
        g(3, VotoPescata.normale),
        g(3, VotoPescata.normale),
        g(0, VotoPescata.male),
        g(0, VotoPescata.male),
      ]);
      expect(f.giornate, {VotoPescata.male: 2, VotoPescata.normale: 2, VotoPescata.bene: 2});
      expect(f.fattore(VotoPescata.bene), closeTo(12 / 14, 1e-9));
      expect(f.fattore(VotoPescata.normale), 1);
      expect(f.fattore(VotoPescata.male), closeTo(12 / 10, 1e-9));
    });

    test('una sola giornata non basta a stravolgere i fattori', () {
      // Una giornata "bene" con il quadruplo del solito: senza giornate neutre
      // il fattore sarebbe 0,25
      final f = FattoriVoto.calcola([for (var i = 0; i < 20; i++) g(3), g(12, VotoPescata.bene)]);
      expect(f.fattore(VotoPescata.bene), greaterThan(0.7));
      expect(f.fattore(VotoPescata.bene), lessThan(1));
    });

    test('ogni giornata si confronta con quelle comparabili: lucci e alborelle nello stesso lago', () {
      // Lucci: di solito 1, "bene" con 2. Alborelle: di solito 100, "male" con 50.
      // Confrontate con una media unica le scale si mescolerebbero; così
      // "bene" riduce le catture e "male" le aumenta.
      final giornate = [
        for (var i = 0; i < 4; i++) g(1, VotoPescata.normale, 'Lago', 'Luccio'),
        g(2, VotoPescata.bene, 'Lago', 'Luccio'),
        for (var i = 0; i < 4; i++) g(100, VotoPescata.normale, 'Lago', 'Alborella'),
        g(50, VotoPescata.male, 'Lago', 'Alborella'),
      ];
      final f = FattoriVoto.calcola(giornate);
      expect(f.fattore(VotoPescata.bene), lessThan(1));
      expect(f.fattore(VotoPescata.male), greaterThan(1));

      // E la scala non conta: con dieci volte le catture i fattori sono gli stessi
      final perDieci = FattoriVoto.calcola([
        for (final x in giornate)
          GiornataPerFattori(categoria: x.categoria, specieCercate: x.specieCercate, catture: x.catture * 10, voto: x.voto),
      ]);
      for (final v in VotoPescata.values) {
        expect(perDieci.fattore(v), closeTo(f.fattore(v), 1e-9));
      }
    });

    test('lo sforzo: una giornata "bene" in poche pozze si confronta con quello che quelle pozze permettevano', () {
      // Dieci giornate intere da 3 trote; una "bene" in cui si è pescato poco il
      // tratto, con 2 trote: per un quarto di tratto è tanto. Senza lo sforzo
      // sembrerebbe una giornata scarsa e il fattore di "bene" salirebbe sopra 1.
      final giornate = [for (var i = 0; i < 10; i++) g(3)];
      final conSforzo = FattoriVoto.calcola([
        ...giornate,
        GiornataPerFattori(
          categoria: 'Valle',
          specieCercate: const ['Trota'],
          catture: 2,
          voto: VotoPescata.bene,
          peso: SforzoPescata.poco.peso,
        ),
      ]);
      final senzaSforzo = FattoriVoto.calcola([...giornate, g(2, VotoPescata.bene)]);
      // A mano: 32 trote in 10 + 1/4 uscite; atteso per un quarto di tratto 32 / 41;
      // rapporto 2 / (32 / 41) = 2,5625; fattore 11 / (2,5625 + 10)
      expect(conSforzo.fattore(VotoPescata.bene), closeTo(11 / (2 * 41 / 32 + 10), 1e-9));
      expect(conSforzo.fattore(VotoPescata.bene), lessThan(1));
      expect(senzaSforzo.fattore(VotoPescata.bene), greaterThan(1));
    });

    test('una giornata senza altre comparabili non dice niente sulla forma', () {
      // L'unica uscita a lucci, "bene": rapporto 1 come la normale, fattore 1
      final f = FattoriVoto.calcola([
        for (var i = 0; i < 10; i++) g(100, VotoPescata.normale, 'Lago', 'Alborella'),
        g(1, VotoPescata.bene, 'Lago', 'Luccio'),
      ]);
      expect(f.fattore(VotoPescata.bene), closeTo(1, 1e-9));
    });
  });

  group('StatisticheService - Condizioni', () {
    test('una classifica per condizione usata, nei valori della scala; contano le pescate in cui è indicata', () async {
      await db.insert('Categoria', {'nome': 'Valle A'});
      await db.insert('Spot', {'nome': 'Ponte Ruga', 'ambiente': 'Torrente', 'categoria_nome': 'Valle A'});
      await db.insert('Specie', {'nome': 'Trota'});
      final livello = await db.insert('Condizione', {'nome': 'Livello', 'ordine': 5});
      // Una condizione mai indicata non compare
      await db.insert('Condizione', {'nome': 'Trasparenza', 'ordine': 6});
      final valori = {
        for (final (i, nome) in ['Basso', 'Normale', 'Alto'].indexed)
          nome: await db.insert('ValoreCondizione', {'condizione_id': livello, 'nome': nome, 'ordine': i}),
      };
      final meteo = (await db.query('Condizione', where: 'nome = ?', whereArgs: ['Meteo'])).single['id'] as int;
      final sereno = (await db.query('ValoreCondizione', where: 'condizione_id = ? AND nome = ?', whereArgs: [meteo, 'Sereno']))
          .single['id'] as int;

      Future<void> pescata(String data, int trote, {String? livelloAcqua, bool conSereno = false}) async {
        final id = await db.insert('Pescata', {'data': data, 'fasciaOraria': 'mattina', 'spot_nome': 'Ponte Ruga'});
        if (trote > 0) await db.insert('RiepilogoSpecie', {'pescata_id': id, 'specie_nome': 'Trota', 'quantita': trote});
        if (livelloAcqua != null) {
          await db.insert('Pescata_Condizione', {'pescata_id': id, 'condizione_id': livello, 'valore_id': valori[livelloAcqua]});
        }
        if (conSereno) await db.insert('Pescata_Condizione', {'pescata_id': id, 'condizione_id': meteo, 'valore_id': sereno});
      }

      await pescata('2026-04-01', 4, livelloAcqua: 'Alto');
      await pescata('2026-04-02', 0, livelloAcqua: 'Alto'); // cappotto: conta come uscita
      await pescata('2026-04-03', 1, livelloAcqua: 'Basso');
      await pescata('2026-04-04', 10); // livello non indicato: fuori dalla sua classifica
      await pescata('2026-04-05', 2, conSereno: true);

      final classifiche = await statistiche.getStatisticheCondizioni(const FiltroStatistiche(), fattori: FattoriVoto.nessuno);
      expect(classifiche.map((c) => c.nome).toSet(), {'Meteo', 'Livello'});

      final l = classifiche.singleWhere((c) => c.nome == 'Livello');
      expect(l.valori, ['Basso', 'Normale', 'Alto']);
      expect({for (final g in l.medie.gruppi) g.chiave: (g.uscite, g.catture)}, {'Alto': (2, 4), 'Basso': (1, 1)});
      expect((l.usciteConValore, l.usciteTotali), (3, 5));

      final m = classifiche.singleWhere((c) => c.nome == 'Meteo');
      expect({for (final g in m.medie.gruppi) g.chiave: (g.uscite, g.catture)}, {'Sereno': (1, 2)});
      expect((m.usciteConValore, m.usciteTotali), (1, 5));

      // Il filtro vale anche qui
      final nel2025 = await statistiche.getStatisticheCondizioni(
        const FiltroStatistiche(anno: 2025),
        fattori: FattoriVoto.nessuno,
      );
      expect(nel2025.singleWhere((c) => c.nome == 'Livello').medie.gruppi, isEmpty);
      expect(nel2025.singleWhere((c) => c.nome == 'Livello').usciteTotali, 0);
    });
  });
}
