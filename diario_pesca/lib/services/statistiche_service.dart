import '../data/database_helper.dart';
import '../data/query_condivise.dart';
import '../models/enums.dart';
import '../models/pescate/riepilogo_specie.dart';
import '../models/statistiche/filtro_statistiche.dart';
import '../models/statistiche/risultati_statistiche.dart';
import '../repositories/meteo_repository.dart';
import 'vento.dart';

/// Statistiche e riepiloghi calcolati sullo storico: medie, conteggi,
/// confronti tra anni, progresso degli obiettivi.
///
/// È un servizio di sola lettura: interroga direttamente il livello dati con
/// query di aggregazione che attraversano più aggregati (pescate, spot,
/// specie, obiettivi) e non scrive mai nel database. I dati si modificano
/// solo tramite i repository.
class StatisticheService {
  final DatabaseHelper _dbHelper;
  final MeteoRepository _meteo;

  StatisticheService({DatabaseHelper? dbHelper, MeteoRepository? meteo})
      : _dbHelper = dbHelper ?? DatabaseHelper.instance,
        _meteo = meteo ?? MeteoRepository(dbHelper: dbHelper);

  /// Riepiloghi specie (con dettagli per caratteristica) filtrabili per
  /// pescata e/o specie: ad esempio tutte le catture di trota registrate.
  Future<List<RiepilogoSpecie>> getRiepiloghi({
    int? pescataId,
    String? specieNome,
  }) async {
    final db = await _dbHelper.database;
    return QueryCondivise.riepiloghiConDettagli(
      db,
      pescataId: pescataId,
      specieNome: specieNome,
    );
  }

  /// Pioggia caduta (mm) nei [giorni] giorni precedenti la pescata
  /// [pescataId], escluso il giorno della pescata: per esempio 3 per i dati
  /// recenti, 14 per il recupero di un torrente, 30 per un fiume.
  ///
  /// Restituisce `null` se il meteo della pescata non è scaricato. [giorni]
  /// deve essere tra 1 e [MeteoRepository.giorniPrecedenti].
  Future<double?> getPioggiaCumulata(int pescataId, {required int giorni}) async {
    if (giorni < 1 || giorni > MeteoRepository.giorniPrecedenti) {
      throw ArgumentError.value(
        giorni,
        'giorni',
        'deve essere tra 1 e ${MeteoRepository.giorniPrecedenti}',
      );
    }
    if (await _meteo.getStatoMeteo(pescataId) != StatoMeteo.scaricato) {
      return null;
    }

    final db = await _dbHelper.database;
    final righe = await db.rawQuery('''
      SELECT SUM(mg.pioggia_mm) AS totale
      FROM PescataMeteo pm
      INNER JOIN MeteoGiornaliero mg ON mg.cella_id = pm.cella_id
      WHERE pm.pescata_id = ?
        AND mg.data >= date(pm.data, ?)
        AND mg.data < pm.data
    ''', [pescataId, '-$giorni days']);
    return (righe.single['totale'] as num?)?.toDouble();
  }

  // ---------------------------------------------------------------------
  // Statistiche filtrate (schermata Statistiche)
  // ---------------------------------------------------------------------
  //
  // Regola delle specie: con una o più specie nel filtro, una cattura conta
  // per media e cappotti solo se la SUA specie si cercava in quella
  // pescata; le altre catture delle specie scelte si contano a parte come
  // "non cercate". Una giornata conta se vi si cercava almeno una delle
  // specie scelte. La regola è la stessa per una specie o per un gruppo.

  /// Anni in cui c'è almeno una pescata, dal più recente: le scelte del
  /// filtro per anno.
  Future<List<int>> getAnniConPescate() async {
    final db = await _dbHelper.database;
    final righe = await db.rawQuery('''
      SELECT DISTINCT CAST(substr(data, 1, 4) AS INTEGER) AS anno
      FROM Pescata
      ORDER BY anno DESC
    ''');
    return [for (final r in righe) r['anno'] as int];
  }

  /// Giornate, pescate, catture e giornate senza catture nel [filtro].
  ///
  /// Una giornata è un giorno con almeno una pescata: più spot nello stesso
  /// giorno sono un'uscita sola, senza catture solo se nessuno spot ha dato
  /// niente. Con il filtro per specie giornate, pescate e giornate senza
  /// catture contano solo le pescate in cui si cercava almeno una delle
  /// specie scelte; le catture sono tutte quelle delle specie scelte, e
  /// quelle prese senza cercare la loro specie (un persico mentre si
  /// cercavano lucci) sono anche in [RiepilogoGenerale.cattureNonCercate] e
  /// non alterano media e cappotti.
  Future<RiepilogoGenerale> getRiepilogoGenerale(FiltroStatistiche filtro) async {
    final db = await _dbHelper.database;
    final base = _PescateFiltrate(filtro);
    final righe = await db.rawQuery('''
      ${base.conCatturePerPescata}
      , giornate AS (
        SELECT data, SUM(cercate) AS catture
        FROM catture_per_pescata
        WHERE cercata = 1
        GROUP BY data
      )
      SELECT
        (SELECT COUNT(*) FROM pescate WHERE cercata = 1) AS pescate,
        (SELECT COUNT(*) FROM giornate) AS giornate,
        (SELECT COUNT(*) FROM giornate WHERE catture = 0) AS senza_catture,
        COALESCE(SUM(cercate), 0) AS cercate,
        COALESCE(SUM(non_cercate), 0) AS non_cercate
      FROM catture_per_pescata
    ''', base.argomentiConCatture);
    final r = righe.single;
    final nonCercate = r['non_cercate'] as int;
    return RiepilogoGenerale(
      giornate: r['giornate'] as int,
      pescate: r['pescate'] as int,
      catture: (r['cercate'] as int) + nonCercate,
      giornateSenzaCatture: r['senza_catture'] as int,
      cattureNonCercate: nonCercate,
    );
  }

  /// Catture per specie nel [filtro], dalla specie più catturata, con le
  /// caratteristiche contate e le giornate in cui la specie è stata presa.
  /// Contano tutte le catture, cercate o no. Con il filtro per specie ci
  /// sono solo le specie scelte; le specie senza catture non compaiono.
  Future<List<StatisticaSpecie>> getStatisticheSpecie(FiltroStatistiche filtro) async {
    final db = await _dbHelper.database;
    final base = _PescateFiltrate(filtro);
    final perSpecie = filtro.specie.isEmpty ? '' : 'WHERE r.specie_nome IN (${base.segnaposti})';
    final argomenti = [...base.argomenti, ...base.specie];

    final righeSpecie = await db.rawQuery('''
      ${base.pescate}
      SELECT r.specie_nome,
             SUM(r.quantita) AS catture,
             COUNT(DISTINCT CASE WHEN r.quantita > 0 THEN p.data END) AS giornate
      FROM RiepilogoSpecie r
      INNER JOIN pescate p ON p.id = r.pescata_id
      $perSpecie
      GROUP BY r.specie_nome
      HAVING SUM(r.quantita) > 0
      ORDER BY catture DESC, r.specie_nome ASC
    ''', argomenti);

    final righeCaratteristiche = await db.rawQuery('''
      ${base.pescate}
      SELECT r.specie_nome, c.nome, SUM(d.quantita) AS catture
      FROM DettaglioRiepilogo d
      INNER JOIN RiepilogoSpecie r ON r.id = d.riepilogo_specie_id
      INNER JOIN pescate p ON p.id = r.pescata_id
      INNER JOIN Caratteristica c ON c.id = d.caratteristica_id
      $perSpecie
      GROUP BY r.specie_nome, c.id
      HAVING SUM(d.quantita) > 0
      ORDER BY catture DESC, c.nome ASC
    ''', argomenti);

    final caratteristiche = <String, List<CattureCaratteristica>>{};
    for (final r in righeCaratteristiche) {
      (caratteristiche[r['specie_nome'] as String] ??= []).add(
        CattureCaratteristica(nome: r['nome'] as String, catture: r['catture'] as int),
      );
    }
    return [
      for (final r in righeSpecie)
        StatisticaSpecie(
          specieNome: r['specie_nome'] as String,
          catture: r['catture'] as int,
          giornate: r['giornate'] as int,
          caratteristiche: caratteristiche[r['specie_nome']] ?? const [],
        ),
    ];
  }

  /// Giornate e catture mese per mese nel [filtro], in ordine di tempo, con
  /// la stessa regola delle specie di [getRiepilogoGenerale]. Compaiono solo
  /// i mesi con almeno una pescata nel filtro: chi disegna il grafico mette
  /// a zero gli altri.
  Future<List<AndamentoMese>> getAndamentoMensile(FiltroStatistiche filtro) async {
    final db = await _dbHelper.database;
    final base = _PescateFiltrate(filtro);
    final righe = await db.rawQuery('''
      ${base.conCatturePerPescata}
      SELECT CAST(substr(data, 1, 4) AS INTEGER) AS anno,
             CAST(substr(data, 6, 2) AS INTEGER) AS mese,
             COUNT(DISTINCT CASE WHEN cercata = 1 THEN data END) AS giornate,
             SUM(cercate + non_cercate) AS catture,
             SUM(non_cercate) AS non_cercate
      FROM catture_per_pescata
      GROUP BY anno, mese
      ORDER BY anno ASC, mese ASC
    ''', base.argomentiConCatture);
    return [
      for (final r in righe)
        AndamentoMese(
          anno: r['anno'] as int,
          mese: r['mese'] as int,
          giornate: r['giornate'] as int,
          catture: r['catture'] as int,
          cattureNonCercate: r['non_cercate'] as int,
        ),
    ];
  }

  /// Uscite, catture e medie per spot, categoria o fascia oraria nel
  /// [filtro] (vedi [MediaPerGruppo]: l'unità è la pescata, e vale la
  /// stessa regola delle specie del riepilogo). Restano fuori le pescate
  /// senza spot (per spot e categoria) e i gruppi senza uscite in cui si
  /// cercava una delle specie scelte.
  ///
  /// La stima usa le catture corrette con i [fattori] del voto (calcolati
  /// qui se non indicati) e le uscite pesate per lo sforzo.
  Future<MedieRaggruppate> getMediePer(Raggruppamento per, FiltroStatistiche filtro, {FattoriVoto? fattori}) async {
    final db = await _dbHelper.database;
    final base = _PescateFiltrate(filtro);
    final chiave = switch (per) {
      Raggruppamento.spot => 'p.spot_nome',
      Raggruppamento.categoria => 's.categoria_nome',
      Raggruppamento.fasciaOraria => 'p.fasciaOraria',
    };
    final f = fattori ?? await getFattoriVoto();
    final righe = await db.rawQuery('''
      ${base.conCatturePerPescata}
      SELECT $chiave AS chiave,
             SUM(c.cercata) AS uscite,
             SUM(c.cercate) AS catture,
             SUM(c.non_cercate) AS non_cercate,
             SUM(c.cercate * CASE p.voto WHEN 'male' THEN ? WHEN 'normale' THEN ? WHEN 'bene' THEN ? ELSE 1.0 END)
               AS corrette,
             SUM(c.cercata * CASE p.sforzo WHEN 'poco' THEN ? WHEN 'parte' THEN ? WHEN 'tutto' THEN ? ELSE 1.0 END)
               AS uscite_pesate
      FROM catture_per_pescata c
      INNER JOIN Pescata p ON p.id = c.id
      LEFT JOIN Spot s ON s.nome = p.spot_nome
      WHERE $chiave IS NOT NULL
      GROUP BY $chiave
      HAVING SUM(c.cercata) > 0
    ''', [
      ...base.argomentiConCatture,
      for (final v in VotoPescata.values) f.fattore(v),
      for (final s in SforzoPescata.values) s.peso,
    ]);
    return MedieRaggruppate([
      for (final r in righe)
        MediaPerGruppo(
          chiave: r['chiave'] as String,
          uscite: r['uscite'] as int,
          catture: r['catture'] as int,
          cattureNonCercate: r['non_cercate'] as int,
          cattureCorrette: f.attivi ? (r['corrette'] as num).toDouble() : null,
          uscitePesate: _sePesate((r['uscite_pesate'] as num).toDouble(), r['uscite'] as int),
        ),
    ]);
  }

  /// Classifiche dei valori di ogni condizione usata in almeno una pescata
  /// (anche disattivata nel catalogo: i dati restano validi), nell'ordine
  /// del catalogo, Meteo compreso. Come [getMediePer], con la pescata come
  /// unità, la stessa regola delle specie, la stima con i [fattori] del
  /// voto e lo sforzo; contano solo le pescate in cui la condizione è
  /// indicata, e per ognuna si dice quante sono sul totale del filtro.
  Future<List<ClassificaCondizione>> getStatisticheCondizioni(FiltroStatistiche filtro, {FattoriVoto? fattori}) async {
    final db = await _dbHelper.database;
    final condizioni = await db.rawQuery('''
      SELECT c.id, c.nome FROM Condizione c
      WHERE EXISTS (SELECT 1 FROM Pescata_Condizione pc WHERE pc.condizione_id = c.id)
      ORDER BY c.ordine, c.id
    ''');
    if (condizioni.isEmpty) return const [];
    final valori = await db.query('ValoreCondizione', columns: ['condizione_id', 'nome'], orderBy: 'ordine, id');
    final base = _PescateFiltrate(filtro);
    final f = fattori ?? await getFattoriVoto();
    final righe = await db.rawQuery('''
      ${base.conCatturePerPescata}
      SELECT pc.condizione_id AS condizione,
             v.nome AS chiave,
             SUM(c.cercata) AS uscite,
             SUM(c.cercate) AS catture,
             SUM(c.non_cercate) AS non_cercate,
             SUM(c.cercate * CASE p.voto WHEN 'male' THEN ? WHEN 'normale' THEN ? WHEN 'bene' THEN ? ELSE 1.0 END)
               AS corrette,
             SUM(c.cercata * CASE p.sforzo WHEN 'poco' THEN ? WHEN 'parte' THEN ? WHEN 'tutto' THEN ? ELSE 1.0 END)
               AS uscite_pesate
      FROM catture_per_pescata c
      INNER JOIN Pescata p ON p.id = c.id
      INNER JOIN Pescata_Condizione pc ON pc.pescata_id = p.id
      INNER JOIN ValoreCondizione v ON v.id = pc.valore_id
      GROUP BY pc.condizione_id, v.id
      HAVING SUM(c.cercata) > 0
    ''', [
      ...base.argomentiConCatture,
      for (final v in VotoPescata.values) f.fattore(v),
      for (final s in SforzoPescata.values) s.peso,
    ]);
    final totale = await db.rawQuery(
      '${base.pescate} SELECT COALESCE(SUM(cercata), 0) AS uscite FROM pescate',
      base.argomenti,
    );
    final conValore = await db.rawQuery('''
      ${base.pescate}
      SELECT pc.condizione_id AS condizione, SUM(p.cercata) AS uscite
      FROM pescate p INNER JOIN Pescata_Condizione pc ON pc.pescata_id = p.id
      GROUP BY pc.condizione_id
    ''', base.argomenti);
    final usciteTotali = (totale.single['uscite'] as num).toInt();
    return [
      for (final c in condizioni)
        ClassificaCondizione(
          condizioneId: c['id'] as int,
          nome: c['nome'] as String,
          valori: [
            for (final v in valori)
              if (v['condizione_id'] == c['id']) v['nome'] as String,
          ],
          medie: MedieRaggruppate([
            for (final r in righe)
              if (r['condizione'] == c['id'])
                MediaPerGruppo(
                  chiave: r['chiave'] as String,
                  uscite: r['uscite'] as int,
                  catture: r['catture'] as int,
                  cattureNonCercate: r['non_cercate'] as int,
                  cattureCorrette: f.attivi ? (r['corrette'] as num).toDouble() : null,
                  uscitePesate: _sePesate((r['uscite_pesate'] as num).toDouble(), r['uscite'] as int),
                ),
          ]),
          usciteConValore: [
            for (final r in conValore)
              if (r['condizione'] == c['id']) (r['uscite'] as num).toInt(),
          ].fold(0, (a, b) => a + b),
          usciteTotali: usciteTotali,
        ),
    ];
  }

  /// Le uscite pesate per lo sforzo, o `null` se sono tutte intere.
  static double? _sePesate(double pesate, int uscite) => (pesate - uscite).abs() < 1e-9 ? null : pesate;

  /// Fattori del voto su come si è pescato, calcolati su **tutto lo
  /// storico** (vedi [FattoriVoto.calcola]): per ogni pescata la categoria
  /// dello spot, le specie cercate, le catture di quelle specie e il voto.
  Future<FattoriVoto> getFattoriVoto() async {
    final db = await _dbHelper.database;
    final righe = await db.rawQuery('''
      SELECT p.id, p.voto, p.sforzo, s.categoria_nome AS categoria,
             (SELECT group_concat(c.specie_nome, char(1)) FROM Pescata_SpecieCercata c WHERE c.pescata_id = p.id)
               AS specie,
             COALESCE((
               SELECT SUM(r.quantita) FROM RiepilogoSpecie r
               WHERE r.pescata_id = p.id AND EXISTS (
                 SELECT 1 FROM Pescata_SpecieCercata c WHERE c.pescata_id = p.id AND c.specie_nome = r.specie_nome
               )
             ), 0) AS catture
      FROM Pescata p
      LEFT JOIN Spot s ON s.nome = p.spot_nome
    ''');
    return FattoriVoto.calcola([
      for (final r in righe)
        GiornataPerFattori(
          categoria: r['categoria'] as String?,
          specieCercate: ((r['specie'] as String?)?.split('\u0001') ?? <String>[])..sort(),
          catture: r['catture'] as int,
          voto: switch (r['voto']) {
            final String v => VotoPescata.values.byName(v),
            _ => null,
          },
          peso: switch (r['sforzo']) {
            final String s => SforzoPescata.values.byName(s).peso,
            _ => 1,
          },
        ),
    ]);
  }

  // ---------------------------------------------------------------------
  // Obiettivi
  // ---------------------------------------------------------------------

  /// Catture fatte per ogni obiettivo (id → catture), solo per quelli
  /// dell'[anno] o per tutti se `null`.
  ///
  /// Per un obiettivo sull'intera specie è la somma dei riepiloghi di quella
  /// specie nelle pescate del suo anno; per uno legato a una caratteristica
  /// la somma dei dettagli con quella caratteristica. Conta ogni cattura,
  /// anche quando la specie non si cercava: per un obiettivo un pesce preso
  /// è un pesce preso. Sforzo e voto non c'entrano, e le catture da
  /// ricordare non si contano a parte (sono già nei riepiloghi).
  Future<Map<int, int>> getCatturePerObiettivo({int? anno}) async {
    final db = await _dbHelper.database;
    final righe = await db.rawQuery('''
      SELECT o.id,
             CASE WHEN o.caratteristica_id IS NULL THEN (
               SELECT COALESCE(SUM(r.quantita), 0)
               FROM RiepilogoSpecie r
               INNER JOIN Pescata p ON p.id = r.pescata_id
               WHERE r.specie_nome = o.specie_nome
                 AND CAST(substr(p.data, 1, 4) AS INTEGER) = o.anno
             ) ELSE (
               SELECT COALESCE(SUM(d.quantita), 0)
               FROM DettaglioRiepilogo d
               INNER JOIN RiepilogoSpecie r ON r.id = d.riepilogo_specie_id
               INNER JOIN Pescata p ON p.id = r.pescata_id
               WHERE d.caratteristica_id = o.caratteristica_id
                 AND CAST(substr(p.data, 1, 4) AS INTEGER) = o.anno
             ) END AS catture
      FROM Obiettivo o
      ${anno == null ? '' : 'WHERE o.anno = ?'}
    ''', [?anno]);
    return {for (final r in righe) r['id'] as int: r['catture'] as int};
  }

  /// Catture secondo il meteo delle pescate nel [filtro] (vedi
  /// [StatisticheMeteo]): pioggia dei [giorniPioggia] giorni prima, giorni
  /// dall'ultima pioggia significativa, andamento
  /// e livello della pressione, vento e temperatura dell'aria nelle ore della
  /// fascia oraria. L'unità è la pescata, come per gli spot, e vale la stessa
  /// regola delle specie; le pescate senza meteo scaricato sono solo contate.
  ///
  /// Le ore della fascia dipendono da alba e tramonto (vedi
  /// `periodoDellaFascia`), quindi le classi si calcolano qui e non in SQL.
  ///
  /// Come per [getMediePer], la stima usa le catture corrette con i
  /// [fattori] del voto (calcolati qui se non indicati).
  Future<StatisticheMeteo> getStatisticheMeteo(
    FiltroStatistiche filtro, {
    int giorniPioggia = 7,
    FattoriVoto? fattori,
  }) async {
    if (giorniPioggia < 1 || giorniPioggia > MeteoRepository.giorniPrecedenti) {
      throw ArgumentError.value(giorniPioggia, 'giorniPioggia', 'deve essere tra 1 e ${MeteoRepository.giorniPrecedenti}');
    }
    final db = await _dbHelper.database;
    final base = _PescateFiltrate(filtro);
    final righe = await db.rawQuery('''
      ${base.conCatturePerPescata}
      SELECT c.id, c.data, c.cercate, c.non_cercate, p.fasciaOraria, p.voto, p.sforzo
      FROM catture_per_pescata c
      INNER JOIN Pescata p ON p.id = c.id
      WHERE c.cercata = 1
    ''', base.argomentiConCatture);
    final f = fattori ?? await getFattoriVoto();

    // Per classe: uscite, catture, catture non cercate, catture corrette,
    // uscite pesate per lo sforzo.
    final gruppi = {
      for (final g in ['pioggia', 'giorniDallaPioggia', 'andamento', 'pressione', 'vento', 'temperatura'])
        g: <String, List<num>>{},
    };
    void conta(String grandezza, String classe, Map<String, Object?> r) {
      final t = gruppi[grandezza]!.putIfAbsent(classe, () => <num>[0, 0, 0, 0.0, 0.0]);
      final voto = r['voto'] as String?;
      final sforzo = r['sforzo'] as String?;
      t[0] += 1;
      t[1] += r['cercate'] as int;
      t[2] += r['non_cercate'] as int;
      t[3] += (r['cercate'] as int) * f.fattore(voto == null ? null : VotoPescata.values.byName(voto));
      t[4] += sforzo == null ? 1 : SforzoPescata.values.byName(sforzo).peso;
    }

    var senzaMeteo = 0;
    var conMeteo = 0;
    for (final r in righe) {
      final meteo = await _meteo.getMeteoPescata(r['id'] as int);
      final cella = meteo.cella;
      if (meteo.stato != StatoMeteo.scaricato || cella == null) {
        senzaMeteo++;
        continue;
      }
      conMeteo++;
      final giorno = DateTime.parse(r['data'] as String);

      // Pioggia dei giorni prima (il giorno della pescata escluso).
      final dal = DateTime(giorno.year, giorno.month, giorno.day - giorniPioggia);
      final piogge = [
        for (final g in meteo.giorni)
          if (g.pioggiaMm != null && !g.data.isBefore(dal) && g.data.isBefore(giorno)) g.pioggiaMm!,
      ];
      if (piogge.isNotEmpty) {
        conta('pioggia', StatisticheMeteo.classePioggia(piogge.reduce((a, b) => a + b), giorniPioggia), r);
      }

      // Giorni dall'ultimo giorno con pioggia significativa (1 = ieri). Se
      // nei giorni scaricati non c'è, conta come "oltre 14" solo se i dati
      // arrivano abbastanza indietro da dirlo.
      int? giorniDallaPioggia;
      var giorniNoti = 0;
      for (final g in meteo.giorni) {
        if (g.pioggiaMm == null || !g.data.isBefore(giorno)) continue;
        final distanza = _giorniTra(g.data, giorno);
        if (distanza > giorniNoti) giorniNoti = distanza;
        if (g.pioggiaMm! >= StatisticheMeteo.sogliaPioggiaSignificativa &&
            (giorniDallaPioggia == null || distanza < giorniDallaPioggia)) {
          giorniDallaPioggia = distanza;
        }
      }
      final ultimaSoglia = StatisticheMeteo.soglieGiorniDallaPioggia.last.toInt();
      if (giorniDallaPioggia == null && giorniNoti >= ultimaSoglia) giorniDallaPioggia = ultimaSoglia;
      if (giorniDallaPioggia != null) {
        conta('giorniDallaPioggia', StatisticheMeteo.classeGiorniDallaPioggia(giorniDallaPioggia), r);
      }

      // Pressione, vento e temperatura nelle ore della fascia oraria.
      final fascia = FasciaOraria.values.byName(r['fasciaOraria'] as String);
      final periodo = periodoDellaFascia(fascia, giorno, cella.latitudine, cella.longitudine);
      final pressione = pressioneNelPeriodo(meteo.ore, periodo.inizio, periodo.fine);
      if (pressione != null) {
        conta('pressione', StatisticheMeteo.classePressione(pressione.valore), r);
        if (pressione.variazione != null) {
          conta('andamento', StatisticheMeteo.classeAndamento(pressione.variazione!, soglia: sogliaPressioneStabile), r);
        }
      }
      final vento = ventoNelPeriodo(meteo.ore, periodo.inizio, periodo.fine);
      if (vento != null) conta('vento', StatisticheMeteo.classeVento(vento.velocita), r);
      final temperature = [
        for (final o in meteo.ore)
          if (o.temperatura != null && !o.dataOra.isBefore(periodo.inizio) && o.dataOra.isBefore(periodo.fine))
            o.temperatura!,
      ];
      if (temperature.isNotEmpty) {
        conta('temperatura', StatisticheMeteo.classeTemperatura(temperature.reduce((a, b) => a + b) / temperature.length), r);
      }
    }

    MedieRaggruppate medie(String grandezza) => MedieRaggruppate([
          for (final MapEntry(key: classe, value: t) in gruppi[grandezza]!.entries)
            MediaPerGruppo(
              chiave: classe,
              uscite: t[0].toInt(),
              catture: t[1].toInt(),
              cattureNonCercate: t[2].toInt(),
              cattureCorrette: f.attivi ? t[3].toDouble() : null,
              uscitePesate: _sePesate(t[4].toDouble(), t[0].toInt()),
            ),
        ]);
    return StatisticheMeteo(
      giorniPioggia: giorniPioggia,
      pioggia: medie('pioggia'),
      giorniDallaPioggia: medie('giorniDallaPioggia'),
      andamentoPressione: medie('andamento'),
      pressione: medie('pressione'),
      vento: medie('vento'),
      temperatura: medie('temperatura'),
      usciteConMeteo: conMeteo,
      usciteSenzaMeteo: senzaMeteo,
    );
  }

  /// Giorni di calendario da [da] ad [a] (in UTC, per non sbagliare di uno
  /// al cambio dell'ora legale).
  static int _giorniTra(DateTime da, DateTime a) =>
      DateTime.utc(a.year, a.month, a.day).difference(DateTime.utc(da.year, da.month, da.day)).inDays;
}

/// Parte comune delle query delle statistiche.
///
/// * `pescate` (`id`, `data`, `cercata`): le pescate nel filtro. Con le
///   specie nel filtro restano quelle in cui se ne cercava o se ne è presa
///   almeno una; `cercata` è 1 se se ne cercava almeno una (sempre 1 senza
///   specie nel filtro).
/// * `catture_per_pescata` (`id`, `data`, `cercata`, `cercate`,
///   `non_cercate`): per ogni pescata le catture delle specie scelte (di
///   tutte, senza specie nel filtro), divise tra quelle la cui specie si
///   cercava in quella pescata e le altre.
///
/// Le date nel database sono testi `AAAA-MM-GG`, quindi il confronto tra
/// testi segue l'ordine del calendario e usa l'indice su `Pescata.data`.
class _PescateFiltrate {
  final FiltroStatistiche filtro;

  _PescateFiltrate(this.filtro);

  /// Le specie del filtro, in un ordine fisso.
  List<String> get specie => filtro.specieOrdinate;

  bool get _conSpecie => specie.isNotEmpty;

  bool get _conCaratteristica => filtro.caratteristiche.isNotEmpty;

  /// Le caratteristiche del filtro, in un ordine fisso.
  List<int> get _caratteristiche => filtro.caratteristiche.toList()..sort();

  /// `?, ?, …`: un segnaposto per specie.
  String get segnaposti => List.filled(specie.length, '?').join(', ');

  String get _cercataUna =>
      'EXISTS (SELECT 1 FROM Pescata_SpecieCercata c WHERE c.pescata_id = p.id AND c.specie_nome IN ($segnaposti))';

  String get _condizioni {
    final condizioni = <String>[
      if (filtro.anno != null) 'p.data >= ? AND p.data < ?',
      if (filtro.finoA != null) 'p.data <= ?',
      if (filtro.ambiente != null) 's.ambiente = ?',
      if (filtro.categoria != null) 's.categoria_nome = ?',
      if (_conSpecie)
        '($_cercataUna OR EXISTS (SELECT 1 FROM RiepilogoSpecie r WHERE r.pescata_id = p.id '
            'AND r.specie_nome IN ($segnaposti) AND r.quantita > 0))',
    ];
    return condizioni.isEmpty ? '' : 'WHERE ${condizioni.join(' AND ')}';
  }

  /// Argomenti di [pescate], nell'ordine in cui compaiono: prima la colonna
  /// `cercata`, poi le condizioni.
  List<Object?> get argomenti => [
        ...specie,
        if (filtro.anno != null) ...['${filtro.anno}-01-01', '${filtro.anno! + 1}-01-01'],
        if (filtro.finoA != null) _data(filtro.finoA!),
        if (filtro.ambiente != null) filtro.ambiente,
        if (filtro.categoria != null) filtro.categoria,
        ...specie,
        ...specie,
      ];

  /// `WITH pescate AS (...)`: le pescate nel filtro. Con un filtro sul luogo
  /// le pescate senza spot restano fuori (il `LEFT JOIN` dà `NULL`).
  String get pescate => '''
      WITH pescate AS (
        SELECT p.id, p.data, ${_conSpecie ? _cercataUna : '1'} AS cercata
        FROM Pescata p
        LEFT JOIN Spot s ON s.nome = p.spot_nome
        $_condizioni
      )''';

  /// [pescate] più `catture_per_pescata`.
  String get conCatturePerPescata {
    // Una cattura è "cercata" se la sua specie è tra le specie cercate
    // della sua pescata.
    const cercataLaSua =
        'EXISTS (SELECT 1 FROM Pescata_SpecieCercata c WHERE c.pescata_id = r.pescata_id AND c.specie_nome = r.specie_nome)';
    final traLeScelte = _conSpecie ? ' AND r.specie_nome IN ($segnaposti)' : '';
    // Con delle caratteristiche si sommano i loro dettagli invece dei
    // totali della specie (vedi FiltroStatistiche.caratteristiche).
    final catture = _conCaratteristica
        ? 'SELECT SUM(d.quantita) FROM DettaglioRiepilogo d '
            'INNER JOIN RiepilogoSpecie r ON r.id = d.riepilogo_specie_id '
            'WHERE r.pescata_id = p.id AND d.caratteristica_id IN (${List.filled(_caratteristiche.length, '?').join(', ')})'
        : 'SELECT SUM(r.quantita) FROM RiepilogoSpecie r WHERE r.pescata_id = p.id';
    return '''
      $pescate
      , catture_per_pescata AS (
        SELECT p.id, p.data, p.cercata,
               COALESCE((
                 $catture$traLeScelte${_conSpecie ? ' AND $cercataLaSua' : ''}
               ), 0) AS cercate,
               ${_conSpecie ? '''COALESCE((
                 $catture$traLeScelte AND NOT $cercataLaSua
               ), 0)''' : '0'} AS non_cercate
        FROM pescate p
      )''';
  }

  /// Argomenti di [conCatturePerPescata].
  List<Object?> get argomentiConCatture => [
        ...argomenti,
        ..._caratteristiche,
        ...specie,
        if (_conSpecie) ..._caratteristiche,
        if (_conSpecie) ...specie,
      ];

  static String _data(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
