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
