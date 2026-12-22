import 'package:sqflite/sqflite.dart';

/// Un passaggio di aggiornamento dello schema: porta un database dalla
/// versione precedente a quella sotto cui è registrato in [migrazioni].
///
/// Viene eseguito dentro la transazione dell'aggiornamento, con le chiavi
/// esterne spente; al termine `DatabaseHelper.aggiornaSchema` controlla che
/// nessuna riga le violi.
typedef Migrazione = Future<void> Function(DatabaseExecutor db);

/// Passaggi di aggiornamento, indicizzati per **versione di arrivo**: il
/// passaggio `2` porta un database dalla versione 1 alla 2, e così via.
/// Ogni volta che si alza `DatabaseHelper.versioneSchema` qui va aggiunto il
/// passaggio corrispondente, che fa sul database esistente le stesse
/// modifiche fatte in `DatabaseHelper.onCreate`.
///
/// La versione 1 è lo schema di partenza: non ha un passaggio.
///
/// Le istruzioni di un passaggio sono una **copia** di quelle di `onCreate`
/// al momento della modifica, non un riferimento: se `onCreate` cambierà di
/// nuovo, il passaggio deve continuare a produrre la versione di allora.
///
/// Esempio, aggiungere una colonna:
///
/// ```dart
/// const migrazioni = <int, Migrazione>{
///   2: _versione2,
/// };
///
/// /// Versione 2: lo spot ricorda se il primo punto viene dal GPS.
/// Future<void> _versione2(DatabaseExecutor db) async {
///   await db.execute(
///     'ALTER TABLE Spot ADD COLUMN posizioneDaGps INTEGER NOT NULL DEFAULT 0 '
///     'CHECK (posizioneDaGps IN (0, 1))',
///   );
/// }
/// ```
const Map<int, Migrazione> migrazioni = {
  2: _versione2,
  3: _versione3,
  4: _versione4,
  5: _versione5,
  6: _versione6,
  7: _versione7,
  8: _versione8,
  9: _versione9,
  10: _versione10,
  11: _versione11,
  12: _versione12,
};

/// Versione 2: i divieti, tratti in cui non si può pescare, con i loro punti.
Future<void> _versione2(DatabaseExecutor db) async {
  await db.execute('''
    CREATE TABLE Divieto (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      nome TEXT NOT NULL,
      note TEXT,
      CHECK (length(trim(nome)) > 0)
    )
  ''');
  await db.execute('''
    CREATE TABLE CoordinataDivieto (
      divieto_id INTEGER NOT NULL,
      ordine INTEGER NOT NULL,
      latitudine REAL NOT NULL,
      longitudine REAL NOT NULL,
      PRIMARY KEY (divieto_id, ordine),
      FOREIGN KEY (divieto_id) REFERENCES Divieto (id) ON DELETE CASCADE,
      CHECK (ordine >= 0),
      CHECK (latitudine BETWEEN -90 AND 90),
      CHECK (longitudine BETWEEN -180 AND 180)
    )
  ''');
}

/// Versione 3: i cataloghi.
///
/// * Esche, specie e caratteristiche si possono **nascondere** (`attiva`
///   = 0): spariscono dai moduli ma restano nelle pescate in cui sono già
///   state usate. Un elemento già usato non si elimina.
/// * Il meteo scaricato salva anche il **codice del tempo** WMO di
///   Open-Meteo (`weather_code`: 0 sereno, 61 pioggia debole…), da cui
///   l'app ricava l'icona del meteo.
///
/// `ALTER TABLE … ADD COLUMN` mette la colonna dopo l'ultima colonna e
/// prima dei vincoli di tabella: in `onCreate` le colonne nuove stanno
/// nella stessa posizione.
Future<void> _versione3(DatabaseExecutor db) async {
  const attiva = 'attiva INTEGER NOT NULL DEFAULT 1 CHECK (attiva IN (0, 1))';
  for (final tabella in ['Esca', 'Specie', 'Caratteristica']) {
    await db.execute('ALTER TABLE $tabella ADD COLUMN $attiva');
  }
  await db.execute('ALTER TABLE MeteoGiornaliero ADD COLUMN codice_meteo INTEGER');
  await db.execute('ALTER TABLE MeteoOrario ADD COLUMN codice_meteo INTEGER');
}

/// Versione 4: toglie la colonna `icona` di `ValoreCondizione`, se c'è.
///
/// Una prima stesura della versione 3 dava un'icona ai valori delle
/// condizioni; la funzione è stata tolta prima del rilascio, ma il database
/// del telefono di sviluppo era già stato aggiornato con quella stesura.
/// Su ogni altro database (versione 3 definitiva, o versioni precedenti
/// aggiornate) la colonna non c'è e il passaggio non fa nulla.
///
/// La tabella si ricostruisce invece di usare `ALTER TABLE … DROP COLUMN`,
/// che richiede SQLite 3.35 (non disponibile su tutti i telefoni Android).
Future<void> _versione4(DatabaseExecutor db) async {
  final colonne = [
    for (final c in await db.rawQuery('PRAGMA table_info(ValoreCondizione)')) c['name'] as String,
  ];
  if (!colonne.contains('icona')) return;
  await ricostruisciTabella(
    db,
    tabella: 'ValoreCondizione',
    creaTabella: '''
      CREATE TABLE ValoreCondizione (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        condizione_id INTEGER NOT NULL,
        nome TEXT NOT NULL COLLATE NOCASE,
        ordine INTEGER NOT NULL DEFAULT 0,
        attivo INTEGER NOT NULL DEFAULT 1,
        FOREIGN KEY (condizione_id) REFERENCES Condizione (id) ON DELETE CASCADE,
        UNIQUE (condizione_id, nome),
        UNIQUE (id, condizione_id),
        CHECK (length(trim(nome)) > 0),
        CHECK (attivo IN (0, 1))
      )
    ''',
    colonne: const ['id', 'condizione_id', 'nome', 'ordine', 'attivo'],
  );
}

/// Versione 5: meteo da riscaricare, senza cambiare lo schema.
///
/// Il meteo scaricato prima della versione 3 non
/// ha il codice del tempo (`codice_meteo`), da cui l'app ricava l'icona.
/// Se nell'archivio c'è anche un solo giorno senza codice, l'archivio
/// meteo viene svuotato (giorni, ore e collegamenti delle pescate; le
/// celle restano e vengono riusate): tutte le pescate tornano *da
/// scaricare* e il pulsante "Scarica il meteo mancante" le riscarica
/// complete. Si svuota tutto e non solo i giorni senza codice perché una
/// pescata usa i 30 giorni precedenti, che possono essere in comune con
/// altre: togliendone solo alcuni resterebbero pescate *scaricate* con dati
/// mancanti. I dati si possono riscaricare: vengono dall'archivio delle
/// previsioni passate di Open-Meteo, da cui erano già stati scaricati.
///
/// (Il passaggio era nato dentro la versione 4, ma il telefono di sviluppo
/// era già alla 4: per questo è una versione a sé.)
Future<void> _versione5(DatabaseExecutor db) async {
  final senzaCodice = await db.rawQuery(
    'SELECT 1 FROM MeteoGiornaliero WHERE codice_meteo IS NULL LIMIT 1',
  );
  if (senzaCodice.isNotEmpty) {
    await db.delete('PescataMeteo');
    await db.delete('MeteoOrario');
    await db.delete('MeteoGiornaliero');
  }
}

/// Versione 6: le icone dei valori delle condizioni e un Meteo più semplice.
///
/// * Ogni valore di una condizione può avere un'**icona**, scelta
///   dall'utente nel catalogo (`icona`, il nome dell'icona).
/// * Tra i valori di base del Meteo non ci sono più *Plumbeo* e *Ventoso*:
///   si tolgono solo se nessuna pescata li usa (altrimenti restano, e
///   l'utente li può disattivare). I valori rimasti vengono rinumerati
///   (ordine e, dove il numero è libero, id) come in un database nuovo; le
///   pescate che li usano seguono il nuovo id, con le chiavi esterne
///   controllate alla fine della transazione.
/// * I valori di base del Meteo ricevono la loro icona.
Future<void> _versione6(DatabaseExecutor db) async {
  await db.execute('ALTER TABLE ValoreCondizione ADD COLUMN icona TEXT');

  final meteo = await db.query('Condizione', columns: ['id'], where: "nome = 'Meteo'");
  if (meteo.isEmpty) return;
  final meteoId = meteo.first['id'] as int;

  for (final nome in ['Plumbeo', 'Ventoso']) {
    await db.rawDelete(
      'DELETE FROM ValoreCondizione WHERE condizione_id = ? AND nome = ? '
      'AND id NOT IN (SELECT valore_id FROM Pescata_Condizione)',
      [meteoId, nome],
    );
  }

  final valori = await db.query(
    'ValoreCondizione',
    columns: ['id'],
    where: 'condizione_id = ?',
    whereArgs: [meteoId],
    orderBy: 'ordine ASC, id ASC',
  );
  if (valori.isNotEmpty) {
    await db.execute('PRAGMA defer_foreign_keys = ON');
    final primo = valori.map((v) => v['id'] as int).reduce((a, b) => a < b ? a : b);
    for (var i = 0; i < valori.length; i++) {
      final vecchio = valori[i]['id'] as int;
      var nuovo = primo + i;
      if (nuovo != vecchio) {
        final occupato = await db.query('ValoreCondizione', columns: ['id'], where: 'id = ?', whereArgs: [nuovo]);
        if (occupato.isNotEmpty) {
          nuovo = vecchio;
        } else {
          await db.update('Pescata_Condizione', {'valore_id': nuovo}, where: 'valore_id = ?', whereArgs: [vecchio]);
          await db.update('ValoreCondizione', {'id': nuovo}, where: 'id = ?', whereArgs: [vecchio]);
        }
      }
      await db.update('ValoreCondizione', {'ordine': i}, where: 'id = ?', whereArgs: [nuovo]);
    }
  }

  const icone = {
    'Sereno': 'sole',
    'Velato': 'velato',
    'Variabile': 'variabile',
    'Coperto': 'coperto',
    'Pioggia': 'pioggia',
  };
  for (final MapEntry(key: valore, value: icona) in icone.entries) {
    await db.update(
      'ValoreCondizione',
      {'icona': icona},
      where: 'condizione_id = ? AND nome = ?',
      whereArgs: [meteoId, valore],
    );
  }
}

/// Versione 7: le **specie cercate** in ogni pescata.
///
/// Le statistiche di una specie contano le pescate in cui la si cercava o
/// la si è presa: così un'uscita al mare non pesa sulle statistiche della
/// trota, e un cappotto in un torrente sì.
///
/// Le pescate già registrate non hanno questo dato. Si ricava una volta
/// sola: le specie cercate di una pescata diventano quelle prese almeno una
/// volta in tutto lo storico nel suo spot, più quelle prese nella pescata
/// stessa (per le pescate rimaste senza spot). Una pescata in uno spot dove
/// non si è mai preso niente resta senza specie cercate: l'utente le indica
/// riaprendola. Lo stesso calcolo, per le pescate importate, è in
/// `PescateRepository.ricavaSpecieCercateMancanti`.
Future<void> _versione7(DatabaseExecutor db) async {
  await db.execute('''
    CREATE TABLE Pescata_SpecieCercata (
      pescata_id INTEGER NOT NULL,
      specie_nome TEXT NOT NULL,
      PRIMARY KEY (pescata_id, specie_nome),
      FOREIGN KEY (pescata_id) REFERENCES Pescata (id) ON DELETE CASCADE,
      FOREIGN KEY (specie_nome) REFERENCES Specie (nome) ON DELETE RESTRICT ON UPDATE CASCADE
    )
  ''');
  await db.execute('CREATE INDEX idx_specie_cercata ON Pescata_SpecieCercata (specie_nome)');
  await db.execute('''
    INSERT OR IGNORE INTO Pescata_SpecieCercata (pescata_id, specie_nome)
    SELECT p.id, r.specie_nome
    FROM Pescata p
    INNER JOIN Pescata altra ON altra.spot_nome = p.spot_nome
    INNER JOIN RiepilogoSpecie r ON r.pescata_id = altra.id
    WHERE r.quantita > 0
    UNION
    SELECT pescata_id, specie_nome FROM RiepilogoSpecie WHERE quantita > 0
  ''');
}

/// Versione 8: il voto su come si è pescato (*male*, *normale*, *bene*),
/// facoltativo. Le pescate già registrate restano senza voto: non si mettono
/// a *normale*, perché una pescata senza voto non dà informazioni sulla
/// forma del pescatore (vedi `FattoriVoto`).
Future<void> _versione8(DatabaseExecutor db) async {
  await db.execute("ALTER TABLE Pescata ADD COLUMN voto TEXT CHECK (voto IN ('male', 'normale', 'bene'))");
}

/// Versione 9: quanto si è pescato il tratto (*poco*, *parte*, *tutto*),
/// facoltativo. Le pescate già registrate restano senza: nella stima contano
/// come un'uscita intera, come prima.
Future<void> _versione9(DatabaseExecutor db) async {
  await db.execute("ALTER TABLE Pescata ADD COLUMN sforzo TEXT CHECK (sforzo IN ('poco', 'parte', 'tutto'))");
}

/// Versione 10: un database nuovo parte con il solo **Meteo** tra le
/// condizioni; Livello, Trasparenza e Fondo non sono più di base.
///
/// * Livello, Trasparenza e Fondo si tolgono (con i valori e i collegamenti
///   agli ambienti) **solo se nessuna pescata li usa**: chi li ha usati li
///   ritrova come prima, come per *Plumbeo* e *Ventoso* nella versione 6.
/// * Le condizioni rimaste vengono riordinate da 0.
/// * Il Meteo prende, dove il numero è libero, l'id 1 e i valori gli id da 1
///   come in un database nuovo; le pescate seguono i nuovi id, con le chiavi
///   esterne controllate alla fine della transazione.
Future<void> _versione10(DatabaseExecutor db) async {
  await db.execute('PRAGMA defer_foreign_keys = ON');
  Future<bool> libero(String tabella, int id) async =>
      (await db.query(tabella, columns: ['id'], where: 'id = ?', whereArgs: [id])).isEmpty;

  for (final nome in ['Livello', 'Trasparenza', 'Fondo']) {
    final righe = await db.query('Condizione', columns: ['id'], where: 'nome = ?', whereArgs: [nome]);
    if (righe.isEmpty) continue;
    final id = righe.first['id'] as int;
    final usi = await db.query('Pescata_Condizione', columns: ['pescata_id'], where: 'condizione_id = ?', whereArgs: [id]);
    if (usi.isNotEmpty) continue;
    await db.delete('ValoreCondizione', where: 'condizione_id = ?', whereArgs: [id]);
    await db.delete('Ambiente_Condizione', where: 'condizione_id = ?', whereArgs: [id]);
    await db.delete('Condizione', where: 'id = ?', whereArgs: [id]);
  }

  final condizioni = await db.query('Condizione', columns: ['id'], orderBy: 'ordine ASC, id ASC');
  for (var i = 0; i < condizioni.length; i++) {
    await db.update('Condizione', {'ordine': i}, where: 'id = ?', whereArgs: [condizioni[i]['id']]);
  }

  final meteo = await db.query('Condizione', columns: ['id'], where: "nome = 'Meteo'");
  if (meteo.isEmpty) return;
  var meteoId = meteo.first['id'] as int;
  if (meteoId != 1 && await libero('Condizione', 1)) {
    await db.update('Condizione', {'id': 1}, where: 'id = ?', whereArgs: [meteoId]);
    for (final tabella in ['ValoreCondizione', 'Ambiente_Condizione', 'Pescata_Condizione']) {
      await db.update(tabella, {'condizione_id': 1}, where: 'condizione_id = ?', whereArgs: [meteoId]);
    }
    meteoId = 1;
  }

  final valori = await db.query(
    'ValoreCondizione',
    columns: ['id'],
    where: 'condizione_id = ?',
    whereArgs: [meteoId],
    orderBy: 'ordine ASC, id ASC',
  );
  for (var i = 0; i < valori.length; i++) {
    final vecchio = valori[i]['id'] as int;
    final nuovo = i + 1;
    if (nuovo == vecchio || !await libero('ValoreCondizione', nuovo)) continue;
    await db.update('ValoreCondizione', {'id': nuovo}, where: 'id = ?', whereArgs: [vecchio]);
    await db.update('Pescata_Condizione', {'valore_id': nuovo}, where: 'valore_id = ?', whereArgs: [vecchio]);
  }
}

/// Ricostruisce la tabella [tabella] con la nuova definizione [creaTabella]
/// (lo stesso `CREATE TABLE <tabella> (...)` scritto in `onCreate`),
/// copiando le [colonne] indicate, che devono esistere in entrambe le
/// versioni. Serve per le modifiche che SQLite non sa fare con `ALTER TABLE`:
/// togliere o rinominare una colonna con vincoli, cambiare un CHECK, una
/// chiave esterna o un NOT NULL.
///
/// È la procedura raccomandata da SQLite (crea la nuova tabella, copia i
/// dati, elimina la vecchia, rinomina la nuova), sicura solo con le chiavi
/// esterne spente, come durante le migrazioni: altrimenti eliminare la
/// tabella vecchia farebbe partire le azioni a cascata sulle tabelle figlie.
/// Gli [indici] della tabella vanno ricreati: eliminando la tabella vecchia
/// spariscono anche i suoi.
Future<void> ricostruisciTabella(
  DatabaseExecutor db, {
  required String tabella,
  required String creaTabella,
  required List<String> colonne,
  List<String> indici = const [],
}) async {
  final temporanea = '${tabella}_nuova';
  final intestazione = RegExp('CREATE\\s+TABLE\\s+$tabella\\b');
  if (!intestazione.hasMatch(creaTabella)) {
    throw ArgumentError.value(creaTabella, 'creaTabella', 'non crea la tabella $tabella');
  }
  final elenco = colonne.join(', ');
  await db.execute(creaTabella.replaceFirst(intestazione, 'CREATE TABLE $temporanea'));
  await db.execute('INSERT INTO $temporanea ($elenco) SELECT $elenco FROM $tabella');
  await db.execute('DROP TABLE $tabella');
  await db.execute('ALTER TABLE $temporanea RENAME TO $tabella');
  for (final indice in indici) {
    await db.execute(indice);
  }
}

/// Versione 11: le richieste salvate dell'assistente.
Future<void> _versione11(DatabaseExecutor db) async {
  await db.execute('''
      CREATE TABLE RichiestaSalvata (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        domanda TEXT NOT NULL,
        piano TEXT NOT NULL,
        creata TEXT NOT NULL,
        CHECK (length(trim(domanda)) > 0),
        CHECK (length(trim(piano)) > 0)
      )
    ''');
}

/// Versione 12: l'altitudine dello spot (mediana, minima e massima lungo il
/// tratto), calcolata dal modello del terreno; vuota finché non si calcola.
Future<void> _versione12(DatabaseExecutor db) async {
  for (final colonna in ['altitudine', 'altitudine_min', 'altitudine_max']) {
    await db.execute('ALTER TABLE Spot ADD COLUMN $colonna INTEGER CHECK ($colonna BETWEEN -500 AND 9000)');
  }
}
