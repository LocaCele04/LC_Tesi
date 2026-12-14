import '../data/database_helper.dart';
import '../data/query_condivise.dart';
import '../models/enums.dart';
import '../models/pescate/riepilogo_specie.dart';
import '../models/statistiche/filtro_statistiche.dart';
import '../models/statistiche/risultati_statistiche.dart';
import '../repositories/meteo_repository.dart';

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
  /// niente. Con il filtro per specie contano solo le sue catture, tutte;
  /// giornate, pescate e giornate senza catture invece contano solo le
  /// pescate in cui la specie **si cercava**, così una cattura casuale (un
  /// persico mentre si cercavano lucci) non altera media e cappotti.
  Future<RiepilogoGenerale> getRiepilogoGenerale(FiltroStatistiche filtro) async {
    final db = await _dbHelper.database;
    final base = _PescateFiltrate(filtro);
    final righe = await db.rawQuery('''
      ${base.conCatturePerPescata}
      , giornate AS (
        SELECT data, SUM(catture) AS catture
        FROM catture_per_pescata
        WHERE cercata = 1
        GROUP BY data
      )
      SELECT
        (SELECT COUNT(*) FROM pescate WHERE cercata = 1) AS pescate,
        COUNT(*) AS giornate,
        COALESCE(SUM(catture), 0) AS catture_cercate,
        COALESCE(SUM(CASE WHEN catture = 0 THEN 1 ELSE 0 END), 0) AS senza_catture,
        (SELECT COALESCE(SUM(catture), 0) FROM catture_per_pescata WHERE cercata = 0) AS non_cercate
      FROM giornate
    ''', base.argomentiConCatture);
    final r = righe.single;
    final nonCercate = r['non_cercate'] as int;
    return RiepilogoGenerale(
      giornate: r['giornate'] as int,
      pescate: r['pescate'] as int,
      catture: (r['catture_cercate'] as int) + nonCercate,
      giornateSenzaCatture: r['senza_catture'] as int,
      cattureNonCercate: nonCercate,
    );
  }

  /// Catture per specie nel [filtro], dalla specie più catturata, con le
  /// caratteristiche contate. Le specie senza catture non compaiono.
  Future<List<StatisticaSpecie>> getStatisticheSpecie(FiltroStatistiche filtro) async {
    final db = await _dbHelper.database;
    final base = _PescateFiltrate(filtro);
    final perSpecie = filtro.specie == null ? '' : 'WHERE r.specie_nome = ?';
    final argomenti = [...base.argomenti, if (filtro.specie != null) filtro.specie];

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

  /// Giornate e catture mese per mese nel [filtro], in ordine di tempo.
  /// Compaiono solo i mesi con almeno una giornata di pesca: chi disegna il
  /// grafico mette a zero gli altri.
  Future<List<AndamentoMese>> getAndamentoMensile(FiltroStatistiche filtro) async {
    final db = await _dbHelper.database;
    final base = _PescateFiltrate(filtro);
    final righe = await db.rawQuery('''
      ${base.conCatturePerPescata}
      SELECT CAST(substr(data, 1, 4) AS INTEGER) AS anno,
             CAST(substr(data, 6, 2) AS INTEGER) AS mese,
             COUNT(DISTINCT CASE WHEN cercata = 1 THEN data END) AS giornate,
             SUM(catture) AS catture,
             SUM(CASE WHEN cercata = 0 THEN catture ELSE 0 END) AS non_cercate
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
}

/// Parte comune delle query delle statistiche: le pescate che rientrano nel
/// filtro (`pescate`, con `id`, `data` e `cercata`) e, se servono,
/// le loro catture (`catture_per_pescata`, con `id`, `data`, `cercata` e `catture`;
/// zero per le pescate senza catture).
///
/// Le date nel database sono testi `AAAA-MM-GG`, quindi il confronto tra
/// testi segue l'ordine del calendario e usa l'indice su `Pescata.data`.
class _PescateFiltrate {
  final FiltroStatistiche filtro;

  _PescateFiltrate(this.filtro);

  String get _condizioni {
    final condizioni = <String>[
      if (filtro.anno != null) 'p.data >= ? AND p.data < ?',
      if (filtro.finoA != null) 'p.data <= ?',
      if (filtro.ambiente != null) 's.ambiente = ?',
      if (filtro.categoria != null) 's.categoria_nome = ?',
      if (filtro.specie != null)
        '(EXISTS (SELECT 1 FROM Pescata_SpecieCercata c WHERE c.pescata_id = p.id AND c.specie_nome = ?) '
            'OR EXISTS (SELECT 1 FROM RiepilogoSpecie r WHERE r.pescata_id = p.id AND r.specie_nome = ? '
            'AND r.quantita > 0))',
    ];
    return condizioni.isEmpty ? '' : 'WHERE ${condizioni.join(' AND ')}';
  }

  /// Colonna `cercata` di [pescate]: 1 se la specie del filtro si cercava
  /// nella pescata (sempre 1 senza filtro per specie).
  String get _cercata => filtro.specie == null
      ? '1'
      : 'EXISTS (SELECT 1 FROM Pescata_SpecieCercata c WHERE c.pescata_id = p.id AND c.specie_nome = ?)';

  /// Argomenti di [pescate], nell'ordine in cui compaiono: prima la colonna
  /// `cercata`, poi le condizioni.
  List<Object?> get argomenti => [
        if (filtro.specie != null) filtro.specie,
        if (filtro.anno != null) ...['${filtro.anno}-01-01', '${filtro.anno! + 1}-01-01'],
        if (filtro.finoA != null) _data(filtro.finoA!),
        if (filtro.ambiente != null) filtro.ambiente,
        if (filtro.categoria != null) filtro.categoria,
        if (filtro.specie != null) ...[filtro.specie, filtro.specie],
      ];

  /// `WITH pescate AS (...)`: le pescate nel filtro. Con un filtro sul luogo
  /// le pescate senza spot restano fuori (il `LEFT JOIN` dà `NULL`). Con il
  /// filtro per specie restano le pescate in cui la specie si cercava o è
  /// stata presa, con la colonna `cercata` che le distingue.
  String get pescate => '''
      WITH pescate AS (
        SELECT p.id, p.data, $_cercata AS cercata
        FROM Pescata p
        LEFT JOIN Spot s ON s.nome = p.spot_nome
        $_condizioni
      )''';

  /// [pescate] più `catture_per_pescata`; con il filtro per specie contano
  /// solo le catture di quella specie.
  String get conCatturePerPescata => '''
      $pescate
      , catture_per_pescata AS (
        SELECT p.id, p.data, p.cercata,
               COALESCE((
                 SELECT SUM(r.quantita) FROM RiepilogoSpecie r
                 WHERE r.pescata_id = p.id${filtro.specie == null ? '' : ' AND r.specie_nome = ?'}
               ), 0) AS catture
        FROM pescate p
      )''';

  /// Argomenti di [conCatturePerPescata].
  List<Object?> get argomentiConCatture => [...argomenti, if (filtro.specie != null) filtro.specie];

  static String _data(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
