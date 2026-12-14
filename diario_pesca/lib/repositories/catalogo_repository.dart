import 'package:sqflite/sqflite.dart';

import '../data/archivio_foto.dart';
import '../data/database_helper.dart';
import '../data/db_mappers.dart';
import '../models/catalogo/caratteristica.dart';
import '../models/catalogo/condizione.dart';
import '../models/catalogo/esca.dart';
import '../models/catalogo/specie.dart';
import '../models/catalogo/valore_condizione.dart';
import '../models/foto.dart';
import 'eccezioni.dart';

/// Nome della condizione *Meteo*: c'è in ogni database (la crea l'app alla
/// prima apertura) e non si può rinominare né eliminare. È l'unica
/// condizione i cui valori hanno un'icona.
const nomeCondizioneMeteo = 'Meteo';

/// `true` se [nome] è quello della condizione Meteo (senza distinguere
/// maiuscole e spazi, come il vincolo UNIQUE NOCASE del database).
bool eMeteo(String? nome) => nome?.trim().toLowerCase() == nomeCondizioneMeteo.toLowerCase();

/// Anagrafiche personali del pescatore: specie, caratteristiche, esche e
/// condizioni registrabili nelle pescate (con i loro valori e i collegamenti
/// agli ambienti).
///
/// È l'unico componente che scrive le tabelle `Specie`, `Caratteristica`,
/// `Esca` (con le foto delle esche), `Condizione`, `ValoreCondizione` e
/// `Ambiente_Condizione`. Quando una pescata, una cattura o un
/// obiettivo vogliono creare al volo un'esca o una caratteristica, gli altri
/// repository chiamano i metodi `assicura...` passando la propria
/// transazione, così la creazione resta atomica con il resto del salvataggio.
/// Se il nome è già usato da un elemento con dati diversi, la creazione al
/// volo lancia [NomeDuplicatoException] invece di perdere quei dati.
class CatalogoRepository {
  final DatabaseHelper _dbHelper;
  final ArchivioFoto _archivioFoto;

  CatalogoRepository({
    DatabaseHelper? dbHelper,
    ArchivioFoto archivioFoto = const ArchivioFoto(),
  })  : _dbHelper = dbHelper ?? DatabaseHelper.instance,
        _archivioFoto = archivioFoto;

  // ===========================================================================
  // SPECIE
  // ===========================================================================

  /// Elenco specie in ordine alfabetico, con filtro testuale opzionale sul
  /// nome. Con [soloAttive] esclude le specie nascoste.
  Future<List<Specie>> getSpecie({String? filtroNome, bool soloAttive = false}) async {
    final db = await _dbHelper.database;
    final (where, args) = _filtri(filtroNome: filtroNome, soloAttive: soloAttive);

    final righe = await db.query(
      'Specie',
      where: where,
      whereArgs: args,
      orderBy: 'nome ASC',
    );
    return righe.map(DbMappers.specieFromMap).toList();
  }

  Future<void> inserisciSpecie(Specie specie) async {
    final db = await _dbHelper.database;
    await db.insert('Specie', DbMappers.specieToMap(specie));
  }

  /// Rinomina o aggiorna una specie; il nuovo nome si propaga a tutte le
  /// tabelle collegate (ON UPDATE CASCADE).
  Future<void> aggiornaSpecie({
    required String nomeOriginale,
    required Specie specieAggiornata,
  }) async {
    final db = await _dbHelper.database;
    await db.update(
      'Specie',
      DbMappers.specieToMap(specieAggiornata),
      where: 'nome = ?',
      whereArgs: [nomeOriginale],
    );
  }

  /// Nasconde ([attiva] = false) o mostra di nuovo una specie.
  Future<void> impostaSpecieAttiva(String nome, bool attiva) async {
    final db = await _dbHelper.database;
    await db.update('Specie', {'attiva': attiva ? 1 : 0}, where: 'nome = ?', whereArgs: [nome]);
  }

  /// Elimina una specie mai usata, con le sue caratteristiche e i suoi
  /// obiettivi (a cascata). Se la specie compare in qualche pescata
  /// (riepiloghi, catture memorabili o specie cercate) lancia
  /// [ElementoInUsoException]: va nascosta.
  Future<void> eliminaSpecie(String nome) async {
    final db = await _dbHelper.database;
    await db.transaction((txn) async {
      final pescate = (await _pescatePerSpecie(txn, nome: nome))[nome] ?? 0;
      if (pescate > 0) {
        throw ElementoInUsoException(tipo: 'Specie', nome: nome, pescate: pescate);
      }
      await txn.delete('Specie', where: 'nome = ?', whereArgs: [nome]);
    });
  }

  // ===========================================================================
  // CARATTERISTICHE
  // ===========================================================================

  /// Elenco caratteristiche filtrabili per specie e/o nome.
  Future<List<Caratteristica>> getCaratteristiche({
    String? specieNome,
    String? filtroNome,
    bool soloAttive = false,
  }) async {
    final db = await _dbHelper.database;

    final condizioni = <String>[];
    final argomenti = <Object?>[];

    if (specieNome != null) {
      condizioni.add('specie_nome = ?');
      argomenti.add(specieNome);
    }
    if (filtroNome != null && filtroNome.trim().isNotEmpty) {
      condizioni.add('LOWER(nome) LIKE LOWER(?)');
      argomenti.add('%${filtroNome.trim()}%');
    }
    if (soloAttive) condizioni.add('attiva = 1');

    final righe = await db.query(
      'Caratteristica',
      where: condizioni.isEmpty ? null : condizioni.join(' AND '),
      whereArgs: argomenti.isEmpty ? null : argomenti,
      orderBy: 'specie_nome ASC, nome ASC',
    );
    return righe.map(DbMappers.caratteristicaFromMap).toList();
  }

  /// Caratteristica di [specieNome] con il nome indicato, senza distinzione
  /// di maiuscole e spazi; `null` se non esiste. Utile all'interfaccia per
  /// avvisare l'utente prima di creare un doppione.
  Future<Caratteristica?> getCaratteristicaPerNome({
    required String specieNome,
    required String nome,
  }) async {
    final db = await _dbHelper.database;
    final righe = await db.query(
      'Caratteristica',
      where: 'specie_nome = ? AND LOWER(TRIM(nome)) = LOWER(TRIM(?))',
      whereArgs: [specieNome, nome],
      limit: 1,
    );
    return righe.isEmpty ? null : DbMappers.caratteristicaFromMap(righe.first);
  }

  /// Inserisce o aggiorna una caratteristica. Il cambio di specie è bloccato
  /// se la caratteristica è già usata in catture, riepiloghi o obiettivi.
  Future<Caratteristica> salvaCaratteristica(Caratteristica c) async {
    final db = await _dbHelper.database;
    if (c.isNuovo) {
      final id =
          await db.insert('Caratteristica', DbMappers.caratteristicaToMap(c));
      return c.copyWith(id: id);
    }

    final esistente = await db.query(
      'Caratteristica',
      columns: ['specie_nome'],
      where: 'id = ?',
      whereArgs: [c.id],
      limit: 1,
    );
    if (esistente.isNotEmpty &&
        esistente.first['specie_nome'] != c.specieNome) {
      final usata = await db.rawQuery('''
        SELECT 1 FROM Cattura_Caratteristica WHERE caratteristica_id = ?
        UNION ALL
        SELECT 1 FROM DettaglioRiepilogo WHERE caratteristica_id = ?
        UNION ALL
        SELECT 1 FROM Obiettivo WHERE caratteristica_id = ?
        LIMIT 1
      ''', [c.id, c.id, c.id]);

      if (usata.isNotEmpty) {
        throw StateError(
          'Impossibile cambiare la specie di una caratteristica già usata in catture, riepiloghi o obiettivi',
        );
      }
    }

    await db.update(
      'Caratteristica',
      DbMappers.caratteristicaToMap(c),
      where: 'id = ?',
      whereArgs: [c.id],
    );
    return c;
  }

  /// Nasconde ([attiva] = false) o mostra di nuovo una caratteristica.
  Future<void> impostaCaratteristicaAttiva(int id, bool attiva) async {
    final db = await _dbHelper.database;
    await db.update('Caratteristica', {'attiva': attiva ? 1 : 0}, where: 'id = ?', whereArgs: [id]);
  }

  /// Elimina una caratteristica mai usata nelle pescate, con gli obiettivi
  /// che la riguardano (a cascata). Se qualche pescata la usa lancia
  /// [ElementoInUsoException]: eliminarla cancellerebbe quei conteggi.
  Future<void> eliminaCaratteristica(int id) async {
    final db = await _dbHelper.database;
    await db.transaction((txn) async {
      final pescate = (await _pescatePerCaratteristica(txn, id: id))[id] ?? 0;
      if (pescate > 0) {
        final nome = await txn.query('Caratteristica', columns: ['nome'], where: 'id = ?', whereArgs: [id]);
        throw ElementoInUsoException(
          tipo: 'Caratteristica',
          nome: nome.isEmpty ? '$id' : nome.first['nome'] as String,
          pescate: pescate,
        );
      }
      await txn.delete('Caratteristica', where: 'id = ?', whereArgs: [id]);
    });
  }

  // ===========================================================================
  // ESCHE
  // ===========================================================================

  /// Elenco esche in ordine alfabetico con relative foto e filtro opzionale
  /// sul nome. Con [soloAttive] esclude le esche nascoste.
  Future<List<Esca>> getEsche({String? filtroNome, bool soloAttive = false}) async {
    final db = await _dbHelper.database;
    final (where, args) = _filtri(filtroNome: filtroNome, soloAttive: soloAttive);

    final righe = await db.query(
      'Esca',
      where: where,
      whereArgs: args,
      orderBy: 'nome ASC',
    );
    if (righe.isEmpty) return [];

    final escaIds = righe.map((r) => r['id'] as int).toList();
    final fotoPerEsca = await caricaFotoPerEsche(db, escaIds);

    return righe.map((r) {
      final id = r['id'] as int;
      return DbMappers.escaFromMap(
        r,
        foto: fotoPerEsca[id] ?? const [],
      );
    }).toList();
  }

  /// Esca con il nome indicato (con le sue foto), senza distinzione di
  /// maiuscole e spazi; `null` se non esiste. Utile all'interfaccia per
  /// avvisare l'utente prima di creare un doppione.
  Future<Esca?> getEscaPerNome(String nome) async {
    final db = await _dbHelper.database;
    final righe = await db.query(
      'Esca',
      where: 'LOWER(TRIM(nome)) = LOWER(TRIM(?))',
      whereArgs: [nome],
      limit: 1,
    );
    if (righe.isEmpty) return null;
    final id = righe.first['id'] as int;
    final fotoMap = await caricaFotoPerEsche(db, [id]);
    return DbMappers.escaFromMap(righe.first, foto: fotoMap[id] ?? const []);
  }

  /// Inserisce o aggiorna atomicamente un'Esca insieme alle sue foto,
  /// rimuovendo dal disco eventuali file immagine scollegati.
  Future<Esca> salvaEsca(Esca esca) async {
    final db = await _dbHelper.database;
    final percorsiFotoDaRimuovere = <String>{};

    final risultato = await db.transaction((txn) async {
      final int escaId;
      if (esca.isNuovo) {
        escaId = await txn.insert('Esca', DbMappers.escaToMap(esca));
      } else {
        escaId = esca.id!;

        final vecchieFoto = await txn.query(
          'Foto',
          columns: ['percorso', 'percorsoThumbnail'],
          where: 'esca_id = ?',
          whereArgs: [escaId],
        );
        for (final f in vecchieFoto) {
          percorsiFotoDaRimuovere.add(f['percorso'] as String);
          percorsiFotoDaRimuovere.add(f['percorsoThumbnail'] as String);
        }

        await txn.delete(
          'Foto',
          where: 'esca_id = ?',
          whereArgs: [escaId],
        );

        await txn.update(
          'Esca',
          DbMappers.escaToMap(esca),
          where: 'id = ?',
          whereArgs: [escaId],
        );
      }

      final fotoSalvate = await _inserisciFotoEsca(txn, escaId, esca.foto);
      for (final f in fotoSalvate) {
        percorsiFotoDaRimuovere.remove(f.percorso);
        percorsiFotoDaRimuovere.remove(f.percorsoThumbnail);
      }

      return esca.copyWith(id: escaId, foto: fotoSalvate);
    });

    await _archivioFoto.eliminaFile(percorsiFotoDaRimuovere);
    return risultato;
  }

  /// Nasconde ([attiva] = false) o mostra di nuovo un'esca.
  Future<void> impostaEscaAttiva(int id, bool attiva) async {
    final db = await _dbHelper.database;
    await db.update('Esca', {'attiva': attiva ? 1 : 0}, where: 'id = ?', whereArgs: [id]);
  }

  /// Elimina un'esca mai usata e le sue foto (anche dal disco). Se qualche
  /// pescata la usa (anche solo in una cattura memorabile) lancia
  /// [ElementoInUsoException]: eliminarla la toglierebbe da quelle pescate,
  /// quindi va nascosta.
  Future<void> eliminaEsca(int id) async {
    final db = await _dbHelper.database;
    final percorsiFotoDaRimuovere = <String>[];

    await db.transaction((txn) async {
      final pescate = (await _pescatePerEsca(txn, id: id))[id] ?? 0;
      if (pescate > 0) {
        final nome = await txn.query('Esca', columns: ['nome'], where: 'id = ?', whereArgs: [id]);
        throw ElementoInUsoException(
          tipo: 'Esca',
          nome: nome.isEmpty ? '$id' : nome.first['nome'] as String,
          pescate: pescate,
        );
      }

      final fotoRows = await txn.query(
        'Foto',
        columns: ['percorso', 'percorsoThumbnail'],
        where: 'esca_id = ?',
        whereArgs: [id],
      );
      for (final f in fotoRows) {
        percorsiFotoDaRimuovere.add(f['percorso'] as String);
        percorsiFotoDaRimuovere.add(f['percorsoThumbnail'] as String);
      }

      await txn.delete('Esca', where: 'id = ?', whereArgs: [id]);
    });

    await _archivioFoto.eliminaFile(percorsiFotoDaRimuovere);
  }

  // ===========================================================================
  // CONDIZIONI
  // ===========================================================================

  /// Elenco condizioni con i loro valori, nell'ordine del form.
  ///
  /// Con [ambienteNome] restituisce solo le condizioni collegate a
  /// quell'ambiente. Con [soloAttive] esclude condizioni e valori disattivati.
  Future<List<Condizione>> getCondizioni({
    String? ambienteNome,
    bool soloAttive = false,
  }) async {
    final db = await _dbHelper.database;

    final condizioni = <String>[];
    final argomenti = <Object?>[];
    if (ambienteNome != null) {
      condizioni.add(
        'id IN (SELECT condizione_id FROM Ambiente_Condizione WHERE ambiente_nome = ?)',
      );
      argomenti.add(ambienteNome);
    }
    if (soloAttive) condizioni.add('attiva = 1');

    final righe = await db.query(
      'Condizione',
      where: condizioni.isEmpty ? null : condizioni.join(' AND '),
      whereArgs: argomenti.isEmpty ? null : argomenti,
      orderBy: 'ordine ASC, nome ASC',
    );
    return _completaConValori(
      db,
      righe,
      includiValore: (v) => !soloAttive || v.attivo,
    );
  }

  /// Condizioni da mostrare nel form di una pescata: quelle attive collegate
  /// all'ambiente dello spot, più quelle che la pescata [pescataId] ha già
  /// compilato (anche se non più previste o disattivate), così nessun dato
  /// salvato sparisce dal form.
  ///
  /// Per ogni condizione restituisce i valori attivi più l'eventuale valore
  /// già scelto nella pescata.
  Future<List<Condizione>> getCondizioniPerForm({
    String? ambienteNome,
    int? pescataId,
  }) async {
    final db = await _dbHelper.database;

    final valoriUsati = <int>{};
    if (pescataId != null) {
      final righe = await db.query(
        'Pescata_Condizione',
        columns: ['valore_id'],
        where: 'pescata_id = ?',
        whereArgs: [pescataId],
      );
      valoriUsati.addAll(righe.map((r) => r['valore_id'] as int));
    }

    final righe = await db.rawQuery('''
      SELECT * FROM Condizione
      WHERE (attiva = 1 AND id IN (
               SELECT condizione_id FROM Ambiente_Condizione WHERE ambiente_nome = ?))
         OR id IN (SELECT condizione_id FROM Pescata_Condizione WHERE pescata_id = ?)
      ORDER BY ordine ASC, nome ASC
    ''', [ambienteNome, pescataId]);

    return _completaConValori(
      db,
      righe,
      includiValore: (v) => v.attivo || valoriUsati.contains(v.id),
    );
  }

  /// Inserisce o aggiorna una condizione insieme ai suoi valori.
  ///
  /// L'ordine dei valori nella lista diventa l'ordine della scala. I valori
  /// nuovi vengono inseriti, quelli esistenti aggiornati (nome, ordine,
  /// attivazione). Un valore esistente tolto dalla lista viene eliminato solo
  /// se nessuna pescata lo usa; altrimenti lancia [StateError]: un valore
  /// usato si disattiva (`attivo: false`) invece di eliminarlo.
  Future<Condizione> salvaCondizione(Condizione condizione) async {
    final db = await _dbHelper.database;

    // Solo i valori del Meteo hanno un'icona.
    if (!eMeteo(condizione.nome)) {
      condizione = condizione.copyWith(valori: [
        for (final v in condizione.valori) v.copyWith(togliIcona: true),
      ]);
    }

    return await db.transaction((txn) async {
      if (!condizione.isNuovo) {
        final attuale = await _nomeCondizione(txn, condizione.id!);
        if (eMeteo(attuale) && !eMeteo(condizione.nome)) {
          throw StateError('La condizione $nomeCondizioneMeteo non si può rinominare.');
        }
      }
      final int condizioneId;
      if (condizione.isNuovo) {
        condizioneId = await txn.insert(
          'Condizione',
          DbMappers.condizioneToMap(condizione),
        );
      } else {
        condizioneId = condizione.id!;
        await txn.update(
          'Condizione',
          DbMappers.condizioneToMap(condizione),
          where: 'id = ?',
          whereArgs: [condizioneId],
        );
      }

      // Valori esistenti tolti dalla lista: eliminabili solo se mai usati
      final idsMantenuti =
          condizione.valori.where((v) => !v.isNuovo).map((v) => v.id!).toSet();
      final esistenti = await txn.query(
        'ValoreCondizione',
        columns: ['id', 'nome'],
        where: 'condizione_id = ?',
        whereArgs: [condizioneId],
      );
      final daEliminare = esistenti
          .where((r) => !idsMantenuti.contains(r['id'] as int))
          .toList();
      if (daEliminare.isNotEmpty) {
        final ids = daEliminare.map((r) => r['id'] as int).toList();
        final segnaposto = List.filled(ids.length, '?').join(', ');
        final usati = await txn.rawQuery('''
          SELECT DISTINCT v.nome FROM ValoreCondizione v
          INNER JOIN Pescata_Condizione pc ON pc.valore_id = v.id
          WHERE v.id IN ($segnaposto)
        ''', ids);
        if (usati.isNotEmpty) {
          final nomi = usati.map((r) => r['nome']).join(', ');
          throw StateError(
            'I valori $nomi sono usati in alcune pescate: disattivali invece di eliminarli',
          );
        }
        await txn.delete(
          'ValoreCondizione',
          where: 'id IN ($segnaposto)',
          whereArgs: ids,
        );
      }

      // Inserimento o aggiornamento dei valori, con l'ordine della lista
      for (var i = 0; i < condizione.valori.length; i++) {
        final valore = condizione.valori[i];
        if (!valore.isNuovo &&
            valore.condizioneId != null &&
            valore.condizioneId != condizioneId) {
          throw ArgumentError(
            'Il valore "${valore.nome}" appartiene a un\'altra condizione',
          );
        }
        final allineato = valore.copyWith(condizioneId: condizioneId, ordine: i);
        if (allineato.isNuovo) {
          await txn.insert(
            'ValoreCondizione',
            DbMappers.valoreCondizioneToMap(allineato),
          );
        } else {
          await txn.update(
            'ValoreCondizione',
            DbMappers.valoreCondizioneToMap(allineato),
            where: 'id = ? AND condizione_id = ?',
            whereArgs: [allineato.id, condizioneId],
          );
        }
      }

      final righe = await txn.query(
        'Condizione',
        where: 'id = ?',
        whereArgs: [condizioneId],
      );
      return (await _completaConValori(txn, righe)).single;
    });
  }

  /// Elimina una condizione con i suoi valori e collegamenti. Se almeno una
  /// pescata la usa lancia [ElementoInUsoException]: la condizione va
  /// disattivata.
  Future<void> eliminaCondizione(int id) async {
    final db = await _dbHelper.database;
    await db.transaction((txn) async {
      if (eMeteo(await _nomeCondizione(txn, id))) {
        throw StateError('La condizione $nomeCondizioneMeteo non si può eliminare.');
      }
      final pescate = Sqflite.firstIntValue(await txn.rawQuery(
            'SELECT COUNT(DISTINCT pescata_id) FROM Pescata_Condizione WHERE condizione_id = ?',
            [id],
          )) ??
          0;
      if (pescate > 0) {
        final nome = await txn.query('Condizione', columns: ['nome'], where: 'id = ?', whereArgs: [id]);
        throw ElementoInUsoException(
          tipo: 'Condizione',
          nome: nome.isEmpty ? '$id' : nome.first['nome'] as String,
          pescate: pescate,
        );
      }
      await txn.delete('Condizione', where: 'id = ?', whereArgs: [id]);
    });
  }

  /// Dà alle condizioni l'ordine di [ids] (la prima è la prima del modulo
  /// della pescata). Le condizioni non elencate restano dopo, nel loro ordine.
  Future<void> riordinaCondizioni(List<int> ids) async {
    final db = await _dbHelper.database;
    await db.transaction((txn) async {
      final tutte = await txn.query('Condizione', columns: ['id'], orderBy: 'ordine ASC, nome ASC');
      final resto = [
        for (final r in tutte)
          if (!ids.contains(r['id'] as int)) r['id'] as int,
      ];
      final ordinate = [...ids, ...resto];
      for (var i = 0; i < ordinate.length; i++) {
        await txn.update('Condizione', {'ordine': i}, where: 'id = ?', whereArgs: [ordinate[i]]);
      }
    });
  }

  /// Ambienti collegati a ogni condizione (id condizione → nomi degli
  /// ambienti, in ordine alfabetico).
  Future<Map<int, List<String>>> getAmbientiPerCondizione() async {
    final db = await _dbHelper.database;
    final righe = await db.query(
      'Ambiente_Condizione',
      orderBy: 'ambiente_nome COLLATE NOCASE ASC',
    );
    final mappa = <int, List<String>>{};
    for (final r in righe) {
      mappa.putIfAbsent(r['condizione_id'] as int, () => []).add(r['ambiente_nome'] as String);
    }
    return mappa;
  }

  /// Sostituisce gli ambienti in cui proporre la condizione [condizioneId].
  Future<void> impostaAmbientiCondizione(int condizioneId, List<String> ambienti) async {
    final db = await _dbHelper.database;
    await db.transaction((txn) async {
      await txn.delete('Ambiente_Condizione', where: 'condizione_id = ?', whereArgs: [condizioneId]);
      for (final a in ambienti.toSet()) {
        await txn.insert('Ambiente_Condizione', {'ambiente_nome': a, 'condizione_id': condizioneId});
      }
    });
  }

  // ===========================================================================
  // UTILIZZO NELLE PESCATE
  // ===========================================================================
  // Quante pescate usano ogni elemento: le schermate dei cataloghi lo
  // mostrano e decidono se proporre "Elimina" (mai usato) o "Nascondi".

  /// Numero di pescate per esca (id → pescate), contando anche le catture
  /// memorabili. Le esche mai usate non compaiono.
  Future<Map<int, int>> pescatePerEsca() async => _pescatePerEsca(await _dbHelper.database);

  /// Numero di pescate per specie (nome → pescate): riepiloghi, catture
  /// memorabili e specie cercate.
  Future<Map<String, int>> pescatePerSpecie() async =>
      _pescatePerSpecie(await _dbHelper.database);

  /// Numero di pescate per caratteristica (id → pescate): conteggi nei
  /// riepiloghi e catture memorabili.
  Future<Map<int, int>> pescatePerCaratteristica() async =>
      _pescatePerCaratteristica(await _dbHelper.database);

  /// Numero di pescate per valore di condizione (id valore → pescate).
  Future<Map<int, int>> pescatePerValore() async {
    final db = await _dbHelper.database;
    final righe = await db.rawQuery('''
      SELECT valore_id AS chiave, COUNT(DISTINCT pescata_id) AS n
      FROM Pescata_Condizione GROUP BY valore_id
    ''');
    return {for (final r in righe) r['chiave'] as int: r['n'] as int};
  }

  /// Numero di obiettivi per specie (nome → obiettivi): eliminando la
  /// specie si eliminano anche loro.
  Future<Map<String, int>> obiettiviPerSpecie() async {
    final db = await _dbHelper.database;
    final righe = await db.rawQuery(
      'SELECT specie_nome AS chiave, COUNT(*) AS n FROM Obiettivo GROUP BY specie_nome',
    );
    return {for (final r in righe) r['chiave'] as String: r['n'] as int};
  }

  /// Numero di obiettivi per caratteristica (id → obiettivi).
  Future<Map<int, int>> obiettiviPerCaratteristica() async {
    final db = await _dbHelper.database;
    final righe = await db.rawQuery('''
      SELECT caratteristica_id AS chiave, COUNT(*) AS n FROM Obiettivo
      WHERE caratteristica_id IS NOT NULL GROUP BY caratteristica_id
    ''');
    return {for (final r in righe) r['chiave'] as int: r['n'] as int};
  }

  Future<Map<int, int>> _pescatePerEsca(DatabaseExecutor db, {int? id}) async {
    final filtro = id == null ? '' : 'WHERE esca_id = ?';
    final righe = await db.rawQuery('''
      SELECT esca_id AS chiave, COUNT(DISTINCT pescata_id) AS n FROM (
        SELECT esca_id, pescata_id FROM Pescata_Esca
        UNION
        SELECT esca_id, pescata_id FROM CatturaMemorabile WHERE esca_id IS NOT NULL
      ) $filtro
      GROUP BY esca_id
    ''', [?id]);
    return {for (final r in righe) r['chiave'] as int: r['n'] as int};
  }

  Future<Map<String, int>> _pescatePerSpecie(DatabaseExecutor db, {String? nome}) async {
    final filtro = nome == null ? '' : 'WHERE specie_nome = ?';
    final righe = await db.rawQuery('''
      SELECT specie_nome AS chiave, COUNT(DISTINCT pescata_id) AS n FROM (
        SELECT specie_nome, pescata_id FROM RiepilogoSpecie
        UNION
        SELECT specie_nome, pescata_id FROM CatturaMemorabile
        UNION
        SELECT specie_nome, pescata_id FROM Pescata_SpecieCercata
      ) $filtro
      GROUP BY specie_nome
    ''', [?nome]);
    return {for (final r in righe) r['chiave'] as String: r['n'] as int};
  }

  Future<Map<int, int>> _pescatePerCaratteristica(DatabaseExecutor db, {int? id}) async {
    final filtro = id == null ? '' : 'WHERE caratteristica_id = ?';
    final righe = await db.rawQuery('''
      SELECT caratteristica_id AS chiave, COUNT(DISTINCT pescata_id) AS n FROM (
        SELECT dr.caratteristica_id, rs.pescata_id
        FROM DettaglioRiepilogo dr
        INNER JOIN RiepilogoSpecie rs ON rs.id = dr.riepilogo_specie_id
        UNION
        SELECT cc.caratteristica_id, cm.pescata_id
        FROM Cattura_Caratteristica cc
        INNER JOIN CatturaMemorabile cm ON cm.id = cc.cattura_memorabile_id
      ) $filtro
      GROUP BY caratteristica_id
    ''', [?id]);
    return {for (final r in righe) r['chiave'] as int: r['n'] as int};
  }

  /// Sostituisce l'insieme delle condizioni collegate all'ambiente [ambienteNome].
  Future<void> impostaCondizioniAmbiente(
    String ambienteNome,
    List<int> condizioneIds,
  ) async {
    final db = await _dbHelper.database;
    await db.transaction((txn) async {
      await txn.delete(
        'Ambiente_Condizione',
        where: 'ambiente_nome = ?',
        whereArgs: [ambienteNome],
      );
      for (final id in condizioneIds.toSet()) {
        await txn.insert('Ambiente_Condizione', {
          'ambiente_nome': ambienteNome,
          'condizione_id': id,
        });
      }
    });
  }

  /// Collega ad [aAmbiente] tutte le condizioni di [daAmbiente], mantenendo
  /// quelle che [aAmbiente] ha già (es. un nuovo ambiente "Laterale" che parte
  /// con le condizioni del "Torrente").
  Future<void> copiaCondizioniAmbiente({
    required String daAmbiente,
    required String aAmbiente,
  }) async {
    final db = await _dbHelper.database;
    await db.rawInsert('''
      INSERT OR IGNORE INTO Ambiente_Condizione (ambiente_nome, condizione_id)
      SELECT ?, condizione_id FROM Ambiente_Condizione WHERE ambiente_nome = ?
    ''', [aAmbiente, daAmbiente]);
  }

  // ===========================================================================
  // OPERAZIONI PER GLI ALTRI REPOSITORY (dentro una transazione esistente)
  // ===========================================================================

  /// Foto di più esche, raggruppate per id esca.
  Future<Map<int, List<Foto>>> caricaFotoPerEsche(
    DatabaseExecutor db,
    List<int> escaIds,
  ) async {
    if (escaIds.isEmpty) return {};

    final placeholders = List.filled(escaIds.length, '?').join(', ');
    final rows = await db.query(
      'Foto',
      where: 'esca_id IN ($placeholders)',
      whereArgs: escaIds,
      orderBy: 'id ASC',
    );

    final mappa = <int, List<Foto>>{};
    for (final r in rows) {
      final foto = DbMappers.fotoFromMap(r);
      mappa.putIfAbsent(foto.escaId!, () => []).add(foto);
    }
    return mappa;
  }

  /// Restituisce il nome della specie [nome] come è salvato, creandola se
  /// non esiste, dentro la transazione [txn]: è il caso di una specie scritta
  /// al momento nel modulo di una pescata, che nasce solo se la pescata viene
  /// salvata. Se esiste già con maiuscole o spazi diversi viene riusata
  /// quella, senza creare un doppione.
  Future<String> assicuraSpecieSalvata(DatabaseExecutor txn, String nome) async {
    final esistente = await txn.query(
      'Specie',
      columns: ['nome'],
      where: 'LOWER(TRIM(nome)) = LOWER(TRIM(?))',
      whereArgs: [nome],
      limit: 1,
    );
    if (esistente.isNotEmpty) return esistente.first['nome'] as String;
    final pulito = nome.trim();
    await txn.insert('Specie', {'nome': pulito});
    return pulito;
  }

  /// Restituisce l'esca con il suo id, creandola se è nuova, dentro la
  /// transazione [txn].
  ///
  /// Se esiste già un'esca con lo stesso nome (senza distinzione di maiuscole
  /// e spazi) viene riusata quella, ma solo se così non si perde nulla: la
  /// nuova non deve avere una descrizione diversa né foto che l'esistente non
  /// ha. Altrimenti lancia [NomeDuplicatoException] e la transazione viene
  /// annullata.
  Future<Esca> assicuraEscaSalvata(DatabaseExecutor txn, Esca esca) async {
    if (!esca.isNuovo) return esca;

    final esistente = await txn.query(
      'Esca',
      where: 'LOWER(TRIM(nome)) = LOWER(TRIM(?))',
      whereArgs: [esca.nome],
      limit: 1,
    );
    if (esistente.isNotEmpty) {
      final idEsistente = esistente.first['id'] as int;
      final fotoMap = await caricaFotoPerEsche(txn, [idEsistente]);
      final escaEsistente = DbMappers.escaFromMap(
        esistente.first,
        foto: fotoMap[idEsistente] ?? const [],
      );

      final percorsiEsistenti =
          escaEsistente.foto.map((f) => f.percorso).toSet();
      final descrizioneDiversa = esca.descrizione != null &&
          esca.descrizione != escaEsistente.descrizione;
      final fotoNuove =
          esca.foto.any((f) => !percorsiEsistenti.contains(f.percorso));

      if (descrizioneDiversa || fotoNuove) {
        throw NomeDuplicatoException(
          tipo: 'Esca',
          nome: esca.nome,
          idEsistente: idEsistente,
        );
      }
      return escaEsistente;
    }

    final id = await txn.insert('Esca', DbMappers.escaToMap(esca));
    final fotoSalvate = await _inserisciFotoEsca(txn, id, esca.foto);
    return esca.copyWith(id: id, foto: fotoSalvate);
  }

  /// Restituisce la caratteristica con il suo id, creandola se è nuova,
  /// dentro la transazione [txn]. Una caratteristica nuova deve appartenere
  /// a [specieAttesa].
  ///
  /// Se per la stessa specie esiste già una caratteristica con lo stesso nome
  /// viene riusata quella, a meno che la nuova abbia una descrizione diversa:
  /// in quel caso lancia [NomeDuplicatoException].
  Future<Caratteristica> assicuraCaratteristicaSalvata(
    DatabaseExecutor txn,
    Caratteristica c, {
    required String specieAttesa,
  }) async {
    if (!c.isNuovo) return c;
    if (c.specieNome != specieAttesa) {
      throw ArgumentError(
        'La nuova caratteristica "${c.nome}" appartiene a ${c.specieNome}, non a $specieAttesa',
      );
    }

    final esistente = await txn.query(
      'Caratteristica',
      where: 'specie_nome = ? AND LOWER(TRIM(nome)) = LOWER(TRIM(?))',
      whereArgs: [c.specieNome, c.nome],
      limit: 1,
    );
    if (esistente.isNotEmpty) {
      final carattEsistente = DbMappers.caratteristicaFromMap(esistente.first);
      if (c.descrizione != null &&
          c.descrizione != carattEsistente.descrizione) {
        throw NomeDuplicatoException(
          tipo: 'Caratteristica',
          nome: c.nome,
          idEsistente: carattEsistente.id!,
        );
      }
      return carattEsistente;
    }

    final id = await txn.insert(
      'Caratteristica',
      DbMappers.caratteristicaToMap(c),
    );
    return c.copyWith(id: id);
  }

  // ===========================================================================
  // HELPER PRIVATI
  // ===========================================================================

  Future<String?> _nomeCondizione(DatabaseExecutor txn, int id) async {
    final righe = await txn.query('Condizione', columns: ['nome'], where: 'id = ?', whereArgs: [id]);
    return righe.isEmpty ? null : righe.first['nome'] as String;
  }

  /// Clausola `where` per un filtro sul nome e/o i soli elementi attivi.
  (String?, List<Object?>?) _filtri({String? filtroNome, bool soloAttive = false}) {
    final condizioni = <String>[];
    final argomenti = <Object?>[];
    if (filtroNome != null && filtroNome.trim().isNotEmpty) {
      condizioni.add('LOWER(nome) LIKE LOWER(?)');
      argomenti.add('%${filtroNome.trim()}%');
    }
    if (soloAttive) condizioni.add('attiva = 1');
    return (
      condizioni.isEmpty ? null : condizioni.join(' AND '),
      argomenti.isEmpty ? null : argomenti,
    );
  }

  /// Aggiunge a ogni riga di `Condizione` i suoi valori (in ordine di scala),
  /// tenendo solo quelli per cui [includiValore] restituisce `true`.
  Future<List<Condizione>> _completaConValori(
    DatabaseExecutor db,
    List<Map<String, Object?>> righeCondizioni, {
    bool Function(ValoreCondizione)? includiValore,
  }) async {
    if (righeCondizioni.isEmpty) return [];

    final ids = righeCondizioni.map((r) => r['id'] as int).toList();
    final segnaposto = List.filled(ids.length, '?').join(', ');
    final righeValori = await db.query(
      'ValoreCondizione',
      where: 'condizione_id IN ($segnaposto)',
      whereArgs: ids,
      orderBy: 'ordine ASC, id ASC',
    );

    final valoriPerCondizione = <int, List<ValoreCondizione>>{};
    for (final r in righeValori) {
      final valore = DbMappers.valoreCondizioneFromMap(r);
      if (includiValore != null && !includiValore(valore)) continue;
      valoriPerCondizione.putIfAbsent(valore.condizioneId!, () => []).add(valore);
    }

    return righeCondizioni
        .map((r) => DbMappers.condizioneFromMap(
              r,
              valori: valoriPerCondizione[r['id'] as int] ?? const [],
            ))
        .toList();
  }

  Future<List<Foto>> _inserisciFotoEsca(
    DatabaseExecutor txn,
    int escaId,
    List<Foto> foto,
  ) async {
    final fotoSalvate = <Foto>[];
    for (final f in foto) {
      final fotoAllineata = Foto(
        percorso: f.percorso,
        percorsoThumbnail: f.percorsoThumbnail,
        escaId: escaId,
      );
      final fotoId =
          await txn.insert('Foto', DbMappers.fotoToMap(fotoAllineata));
      fotoSalvate.add(fotoAllineata.copyWith(id: fotoId));
    }
    return fotoSalvate;
  }
}
