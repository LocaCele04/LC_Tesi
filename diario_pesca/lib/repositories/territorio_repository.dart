import 'dart:math';

import 'package:sqflite/sqflite.dart';

import '../data/database_helper.dart';
import '../data/db_mappers.dart';
import '../data/query_condivise.dart';
import '../models/catalogo/condizione.dart';
import '../models/enums.dart';
import '../models/territorio/altitudine_spot.dart';
import '../models/territorio/ambiente.dart';
import '../models/territorio/categoria.dart';
import '../models/territorio/coordinata.dart';
import '../models/territorio/divieto.dart';
import '../models/territorio/spot.dart';

class TerritorioRepository {
  final DatabaseHelper _dbHelper;

  TerritorioRepository({DatabaseHelper? dbHelper})
      : _dbHelper = dbHelper ?? DatabaseHelper.instance;

  // ===========================================================================
  // LETTURA
  // ===========================================================================

  Future<List<Categoria>> getCategorie() async {
    final db = await _dbHelper.database;
    final righe = await db.query('Categoria', orderBy: 'nome ASC');
    return righe.map(DbMappers.categoriaFromMap).toList();
  }

  /// Elenco degli ambienti (di base e aggiunti dall'utente), in ordine
  /// alfabetico senza distinzione tra maiuscole e minuscole.
  Future<List<Ambiente>> getAmbienti() async {
    final db = await _dbHelper.database;
    final righe = await db.query('Ambiente', orderBy: 'nome ASC');
    return righe.map(DbMappers.ambienteFromMap).toList();
  }

  /// Elenco spot con filtri opzionali combinabili (senza caricare le coordinate).
  Future<List<Spot>> getSpots({
    String? categoriaNome,
    String? ambiente,
    double? votoMinimo,
    double? lunghezzaMassima,
    Difficolta? difficolta,
    bool? battuto,
    Accessibilita? accessibilita,
  }) async {
    final db = await _dbHelper.database;

    final condizioni = <String>[];
    final argomenti = <Object?>[];

    if (categoriaNome != null) {
      condizioni.add('categoria_nome = ?');
      argomenti.add(categoriaNome);
    }
    if (ambiente != null) {
      condizioni.add('LOWER(ambiente) = LOWER(?)');
      argomenti.add(ambiente.trim());
    }
    if (votoMinimo != null) {
      condizioni.add('voto >= ?');
      argomenti.add(votoMinimo);
    }
    if (lunghezzaMassima != null) {
      condizioni.add('lunghezzaMetri <= ?');
      argomenti.add(lunghezzaMassima);
    }
    if (difficolta != null) {
      condizioni.add('difficolta = ?');
      argomenti.add(difficolta.name);
    }
    if (battuto != null) {
      condizioni.add('battuto = ?');
      argomenti.add(battuto ? 1 : 0);
    }
    if (accessibilita != null) {
      condizioni.add('accessibilita = ?');
      argomenti.add(accessibilita.name);
    }

    final righe = await db.query(
      'Spot',
      where: condizioni.isEmpty ? null : condizioni.join(' AND '),
      whereArgs: argomenti.isEmpty ? null : argomenti,
      orderBy: 'nome ASC',
    );
    return righe.map((r) => DbMappers.spotFromMap(r)).toList();
  }

  /// Dettaglio singolo spot completo delle sue coordinate ordinate.
  Future<Spot?> getSpotConCoordinate(String nome) async {
    final db = await _dbHelper.database;
    final righeSpot = await db.query(
      'Spot',
      where: 'nome = ?',
      whereArgs: [nome],
      limit: 1,
    );
    if (righeSpot.isEmpty) return null;

    final righeCoord = await db.query(
      'Coordinata',
      where: 'spot_nome = ?',
      whereArgs: [nome],
      orderBy: 'ordine ASC',
    );

    return DbMappers.spotFromMap(
      righeSpot.first,
      coordinate: righeCoord.map(DbMappers.coordinataFromMap).toList(),
    );
  }

  /// L'altitudine calcolata dello spot ([REQ-FUN-23]), o `null` se non è
  /// ancora stata calcolata (o lo spot non esiste).
  Future<AltitudineSpot?> getAltitudine(String nome) async {
    final db = await _dbHelper.database;
    final righe = await db.query(
      'Spot',
      columns: ['altitudine', 'altitudine_min', 'altitudine_max'],
      where: 'nome = ?',
      whereArgs: [nome],
    );
    if (righe.isEmpty || righe.single['altitudine'] == null) return null;
    final r = righe.single;
    return AltitudineSpot(
      altitudine: r['altitudine'] as int,
      minima: (r['altitudine_min'] ?? r['altitudine']) as int,
      massima: (r['altitudine_max'] ?? r['altitudine']) as int,
    );
  }

  /// Salva l'altitudine calcolata. Non tocca il resto dello spot.
  Future<void> salvaAltitudine(String nome, AltitudineSpot altitudine) async {
    final db = await _dbHelper.database;
    await db.update(
      'Spot',
      {
        'altitudine': altitudine.altitudine,
        'altitudine_min': altitudine.minima,
        'altitudine_max': altitudine.massima,
      },
      where: 'nome = ?',
      whereArgs: [nome],
    );
  }

  /// Carica tutte le coordinate di tutti gli spot in una sola query,
  /// raggruppate per `spotNome` e ordinate per `ordine ASC` (per la mappa).
  Future< Map<String, List<Coordinata>> > getTutteLeCoordinate() async {
    final db = await _dbHelper.database;
    final righe = await db.query(
      'Coordinata',
      orderBy: 'spot_nome ASC, ordine ASC',
    );

    final mappa = <String, List<Coordinata>>{};
    for (final riga in righe) {
      final coord = DbMappers.coordinataFromMap(riga);
      final spotNome = coord.spotNome;
      if (spotNome != null) {
        mappa.putIfAbsent(spotNome, () => []).add(coord);
      }
    }
    return mappa;
  }

  // ===========================================================================
  // SCRITTURA ED ELIMINAZIONE
  // ===========================================================================

  Future<void> inserisciCategoria(Categoria categoria) async {
    final db = await _dbHelper.database;
    await db.insert('Categoria', DbMappers.categoriaToMap(categoria));
  }

  Future<void> aggiornaCategoria({
    required String nomeOriginale,
    required Categoria categoriaAggiornata,
  }) async {
    final db = await _dbHelper.database;
    await db.update(
      'Categoria',
      DbMappers.categoriaToMap(categoriaAggiornata),
      where: 'nome = ?',
      whereArgs: [nomeOriginale],
    );
  }

  /// Elimina una categoria. Se è usata da qualche spot l'eliminazione è
  /// bloccata (ON DELETE RESTRICT), a meno di indicare [spostaSpotIn]: gli
  /// spot passano prima a quella categoria, tutto in un'unica transazione.
  Future<void> eliminaCategoria(String nome, {String? spostaSpotIn}) async {
    final db = await _dbHelper.database;
    await db.transaction((txn) async {
      if (spostaSpotIn != null) {
        await txn.update(
          'Spot',
          {'categoria_nome': spostaSpotIn},
          where: 'categoria_nome = ?',
          whereArgs: [nome],
        );
      }
      await txn.delete('Categoria', where: 'nome = ?', whereArgs: [nome]);
    });
  }

  /// Numero di spot per categoria (nome → spot); le categorie senza spot
  /// non compaiono.
  Future<Map<String, int>> spotPerCategoria() async {
    final db = await _dbHelper.database;
    final righe = await db.rawQuery(
      'SELECT categoria_nome AS chiave, COUNT(*) AS n FROM Spot GROUP BY categoria_nome',
    );
    return {for (final r in righe) r['chiave'] as String: r['n'] as int};
  }

  /// Numero di spot per ambiente (nome → spot); gli ambienti senza spot
  /// non compaiono.
  Future<Map<String, int>> spotPerAmbiente() async {
    final db = await _dbHelper.database;
    final righe = await db.rawQuery(
      'SELECT ambiente AS chiave, COUNT(*) AS n FROM Spot GROUP BY ambiente',
    );
    return {for (final r in righe) r['chiave'] as String: r['n'] as int};
  }

  /// Aggiunge un nuovo ambiente. Un nome già presente, anche con maiuscole
  /// diverse, viene rifiutato dal database (PRIMARY KEY COLLATE NOCASE).
  Future<void> inserisciAmbiente(Ambiente ambiente) async {
    final db = await _dbHelper.database;
    await db.insert(
      'Ambiente',
      DbMappers.ambienteToMap(ambiente.copyWith(nome: ambiente.nome.trim())),
    );
  }

  /// Rinomina un ambiente; il nuovo nome si propaga agli spot (ON UPDATE CASCADE).
  Future<void> aggiornaAmbiente({
    required String nomeOriginale,
    required Ambiente ambienteAggiornato,
  }) async {
    final db = await _dbHelper.database;
    await db.update(
      'Ambiente',
      DbMappers.ambienteToMap(
        ambienteAggiornato.copyWith(nome: ambienteAggiornato.nome.trim()),
      ),
      where: 'nome = ?',
      whereArgs: [nomeOriginale],
    );
  }

  /// Elimina un ambiente. Bloccata (ON DELETE RESTRICT) se è usato da almeno uno spot.
  Future<void> eliminaAmbiente(String nome) async {
    final db = await _dbHelper.database;
    await db.delete('Ambiente', where: 'nome = ?', whereArgs: [nome]);
  }

  /// Sposta tutti gli spot (oppure solo `spotNome` se specificato) da una
  /// categoria a un'altra. Utile prima di eliminare una categoria.
  Future<int> spostaSpot({
    required String daCategoria,
    required String aCategoria,
    String? spotNome,
  }) async {
    final db = await _dbHelper.database;
    if (spotNome != null) {
      return await db.update(
        'Spot',
        {'categoria_nome': aCategoria},
        where: 'nome = ? AND categoria_nome = ?',
        whereArgs: [spotNome, daCategoria],
      );
    }
    return await db.update(
      'Spot',
      {'categoria_nome': aCategoria},
      where: 'categoria_nome = ?',
      whereArgs: [daCategoria],
    );
  }

  /// Inserisce (se [nomeOriginale] è null) o aggiorna uno Spot e le sue coordinate.
  /// Ricalcola automaticamente `lunghezzaMetri` ogni volta che ci sono almeno
  /// 2 coordinate e allinea `battuto` alla presenza reale di pescate.
  Future<void> salvaSpotConCoordinate(
    Spot spot, {
    String? nomeOriginale,
  }) async {
    final db = await _dbHelper.database;

    final lunghezzaEffettiva = spot.coordinate.length >= 2
        ? calcolaLunghezzaMetri(spot.coordinate)
        : spot.lunghezzaMetri;
    final spotDaSalvare = spot.copyWith(lunghezzaMetri: lunghezzaEffettiva);

    await db.transaction((txn) async {
      // Una categoria scritta al momento nel modulo dello spot nasce qui,
      // con lo spot; se esiste già (anche con maiuscole diverse) si usa quella.
      final categoria = await _assicuraCategoria(txn, spotDaSalvare.categoriaNome);
      final salvato = spotDaSalvare.copyWith(categoriaNome: categoria);

      if (nomeOriginale == null) {
        await txn.insert('Spot', DbMappers.spotToMap(salvato));
      } else {
        final prima = await txn.query(
          'Coordinata',
          where: 'spot_nome = ?',
          whereArgs: [nomeOriginale],
          orderBy: 'ordine ASC',
        );
        // Con i punti cambiati l'altitudine calcolata non vale più: si
        // svuota e si ricalcola. Cambiando altro (nome, note…) resta.
        final puntiCambiati = prima.length != salvato.coordinate.length ||
            [
              for (var i = 0; i < prima.length; i++)
                prima[i]['latitudine'] != salvato.coordinate[i].latitudine ||
                    prima[i]['longitudine'] != salvato.coordinate[i].longitudine,
            ].any((diverso) => diverso);
        await txn.update(
          'Spot',
          {
            ...DbMappers.spotToMap(salvato),
            if (puntiCambiati) ...{'altitudine': null, 'altitudine_min': null, 'altitudine_max': null},
          },
          where: 'nome = ?',
          whereArgs: [nomeOriginale],
        );
        await txn.delete(
          'Coordinata',
          where: 'spot_nome = ?',
          whereArgs: [salvato.nome],
        );
      }

      for (var i = 0; i < salvato.coordinate.length; i++) {
        final coord = salvato.coordinate[i].copyWith(
          spotNome: salvato.nome,
          ordine: i,
        );
        await txn.insert('Coordinata', DbMappers.coordinataToMap(coord));
      }

      await QueryCondivise.aggiornaStatoBattutoSpot(txn, salvato.nome);
    });
  }

  Future<String> _assicuraCategoria(DatabaseExecutor txn, String nome) async {
    final esistente = await txn.query(
      'Categoria',
      columns: ['nome'],
      where: 'LOWER(TRIM(nome)) = LOWER(TRIM(?))',
      whereArgs: [nome],
      limit: 1,
    );
    if (esistente.isNotEmpty) return esistente.first['nome'] as String;
    final pulito = nome.trim();
    await txn.insert('Categoria', {'nome': pulito});
    return pulito;
  }

  /// Condizioni compilate in almeno una pescata dello spot [spotNome] ma non
  /// collegate all'ambiente [ambienteNome]. Da usare prima di cambiare
  /// l'ambiente di uno spot, per proporre all'utente di collegarle anche al
  /// nuovo ambiente. Le condizioni sono restituite senza valori.
  ///
  /// Cambiare ambiente non cancella mai i valori già salvati nelle pescate:
  /// questo controllo serve solo a mantenere coerente il form.
  Future<List<Condizione>> getCondizioniNonPreviste({
    required String spotNome,
    required String ambienteNome,
  }) async {
    final db = await _dbHelper.database;
    final righe = await db.rawQuery('''
      SELECT DISTINCT c.* FROM Condizione c
      INNER JOIN Pescata_Condizione pc ON pc.condizione_id = c.id
      INNER JOIN Pescata p ON p.id = pc.pescata_id
      WHERE p.spot_nome = ?
        AND c.id NOT IN (
          SELECT condizione_id FROM Ambiente_Condizione WHERE ambiente_nome = ?)
      ORDER BY c.ordine ASC, c.nome ASC
    ''', [spotNome, ambienteNome]);
    return righe.map((r) => DbMappers.condizioneFromMap(r)).toList();
  }

  Future<void> eliminaSpot(String nome) async {
    final db = await _dbHelper.database;
    await db.delete('Spot', where: 'nome = ?', whereArgs: [nome]);
  }

  // ===========================================================================
  // DIVIETI
  // ===========================================================================

  /// Tutti i divieti con i loro punti in ordine (per la mappa), per nome.
  /// Due sole query, qualunque sia il numero di divieti.
  Future<List<Divieto>> getDivieti() async {
    final db = await _dbHelper.database;
    final righe = await db.query('Divieto', orderBy: 'nome COLLATE NOCASE ASC, id ASC');
    final righeCoord = await db.query(
      'CoordinataDivieto',
      orderBy: 'divieto_id ASC, ordine ASC',
    );
    final punti = <int, List<Coordinata>>{};
    for (final r in righeCoord) {
      punti.putIfAbsent(r['divieto_id'] as int, () => []).add(DbMappers.coordinataDivietoFromMap(r));
    }
    return [
      for (final r in righe)
        DbMappers.divietoFromMap(r, coordinate: punti[r['id'] as int] ?? const []),
    ];
  }

  /// Il divieto [id] con i suoi punti in ordine, `null` se non esiste.
  Future<Divieto?> getDivieto(int id) async {
    final db = await _dbHelper.database;
    final righe = await db.query('Divieto', where: 'id = ?', whereArgs: [id], limit: 1);
    if (righe.isEmpty) return null;
    final righeCoord = await db.query(
      'CoordinataDivieto',
      where: 'divieto_id = ?',
      whereArgs: [id],
      orderBy: 'ordine ASC',
    );
    return DbMappers.divietoFromMap(
      righe.first,
      coordinate: righeCoord.map(DbMappers.coordinataDivietoFromMap).toList(),
    );
  }

  /// Inserisce un divieto nuovo (`id` nullo) o aggiorna quello esistente,
  /// sostituendone tutti i punti, e restituisce il divieto salvato con il
  /// suo `id` e i punti numerati nell'ordine della lista.
  ///
  /// Un divieto senza punti non si vedrebbe sulla mappa: viene rifiutato
  /// ([ArgumentError]). Nome e note sono salvati senza spazi iniziali e
  /// finali; note vuote diventano `null`.
  Future<Divieto> salvaDivieto(Divieto divieto) async {
    if (divieto.coordinate.isEmpty) {
      throw ArgumentError('Un divieto deve avere almeno un punto');
    }
    final note = divieto.note?.trim();
    final pulito = Divieto(
      id: divieto.id,
      nome: divieto.nome.trim(),
      note: note == null || note.isEmpty ? null : note,
      coordinate: [
        for (var i = 0; i < divieto.coordinate.length; i++)
          Coordinata(
            ordine: i,
            latitudine: divieto.coordinate[i].latitudine,
            longitudine: divieto.coordinate[i].longitudine,
          ),
      ],
    );

    final db = await _dbHelper.database;
    return db.transaction((txn) async {
      int id;
      if (pulito.id == null) {
        id = await txn.insert('Divieto', DbMappers.divietoToMap(pulito));
      } else {
        id = pulito.id!;
        final aggiornati = await txn.update(
          'Divieto',
          DbMappers.divietoToMap(pulito),
          where: 'id = ?',
          whereArgs: [id],
        );
        if (aggiornati == 0) throw ArgumentError('Divieto $id inesistente');
        await txn.delete('CoordinataDivieto', where: 'divieto_id = ?', whereArgs: [id]);
      }
      for (final c in pulito.coordinate) {
        await txn.insert('CoordinataDivieto', DbMappers.coordinataDivietoToMap(id, c));
      }
      return pulito.copyWith(id: id);
    });
  }

  /// Elimina il divieto [id] con i suoi punti (ON DELETE CASCADE).
  Future<void> eliminaDivieto(int id) async {
    final db = await _dbHelper.database;
    await db.delete('Divieto', where: 'id = ?', whereArgs: [id]);
  }

  // ===========================================================================
  // CALCOLO DISTANZA GEODETICA (FORMULA DI HAVERSINE)
  // ===========================================================================

  /// Calcola la lunghezza totale in metri lungo la spezzata delle coordinate.
  /// Restituisce `null` se ci sono meno di 2 punti o se la distanza è 0.
  static double? calcolaLunghezzaMetri(List<Coordinata> coordinate) {
    if (coordinate.length < 2) return null;

    const raggioTerraMetri = 6371000.0;
    var totale = 0.0;

    for (var i = 0; i < coordinate.length - 1; i++) {
      final p1 = coordinate[i];
      final p2 = coordinate[i + 1];

      final dLat = _gradiInRadianti(p2.latitudine - p1.latitudine);
      final dLon = _gradiInRadianti(p2.longitudine - p1.longitudine);
      final lat1 = _gradiInRadianti(p1.latitudine);
      final lat2 = _gradiInRadianti(p2.latitudine);

      final a = sin(dLat / 2) * sin(dLat / 2) +
          cos(lat1) * cos(lat2) * sin(dLon / 2) * sin(dLon / 2);
      final c = 2 * atan2(sqrt(a), sqrt(1 - a));

      totale += raggioTerraMetri * c;
    }

    if (totale <= 0) return null;
    return double.parse(totale.toStringAsFixed(1));
  }

  static double _gradiInRadianti(double gradi) => gradi * pi / 180.0;
}