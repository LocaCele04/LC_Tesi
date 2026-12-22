import 'dart:io';

import 'package:diario_pesca/data/database_helper.dart';
import 'package:diario_pesca/data/migrazioni.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'supporto/fotografia_schema.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  // Le migrazioni si provano su file veri: un database in memoria sparisce
  // quando si chiude, e non si potrebbe riaprirlo con una versione nuova.
  late Directory cartella;
  late String percorso;

  setUp(() {
    cartella = Directory.systemTemp.createTempSync('diario_pesca_migrazioni_');
    percorso = p.join(cartella.path, 'diario_pesca.db');
  });

  tearDown(() {
    try {
      cartella.deleteSync(recursive: true);
    } on FileSystemException {
      // Su Windows un file ancora aperto non si cancella: è una cartella
      // temporanea, la ripulirà il sistema.
    }
  });

  Future<Map<String, Object?>> databaseNuovo() async {
    final db = await DatabaseHelper.apri(inMemoryDatabasePath, singleInstance: false);
    try {
      return await descriviDatabase(db);
    } finally {
      await db.close();
    }
  }

  group('Migrazioni - Schema attuale', () {
    test('onCreate crea esattamente lo schema della fotografia della versione attuale', () async {
      const versione = DatabaseHelper.versioneSchema;
      final file = fileFotografia(versione);
      if (!file.existsSync()) {
        // Prima esecuzione dopo aver alzato la versione: si scatta la
        // fotografia, che va controllata e aggiunta al repository.
        final db = await DatabaseHelper.apri(inMemoryDatabasePath, singleInstance: false);
        await salvaFotografia(db, versione);
        await db.close();
        fail('Creata ${file.path}: controllala, aggiungila al repository e rilancia i test.');
      }

      await creaDaFotografia(percorso, versione);
      final fotografato = await databaseFactory.openDatabase(
        percorso,
        options: OpenDatabaseOptions(singleInstance: false),
      );
      final daFotografia = await descriviDatabase(fotografato);
      await fotografato.close();

      expect(
        await databaseNuovo(),
        daFotografia,
        reason: 'onCreate è cambiato rispetto alla versione $versione: alza '
            'DatabaseHelper.versioneSchema e aggiungi la migrazione in migrazioni.dart',
      );
    });

    test('ogni versione precedente, aggiornata, diventa uguale a un database nuovo', () async {
      final nuovo = await databaseNuovo();
      final precedenti = versioniFotografate().where((v) => v < DatabaseHelper.versioneSchema);
      // Con la sola versione 1 non c'è ancora nulla da aggiornare.
      for (final versione in precedenti) {
        final file = p.join(cartella.path, 'v$versione.db');
        await creaDaFotografia(file, versione);
        final db = await DatabaseHelper.apri(file, singleInstance: false);
        expect(await db.getVersion(), DatabaseHelper.versioneSchema);
        expect(await descriviDatabase(db), nuovo, reason: 'aggiornamento dalla versione $versione');
        await db.close();
      }
    });

    test('la versione 4 toglie la colonna icona lasciata dalla prima stesura della versione 3', () async {
      final nuovo = await databaseNuovo();
      // Database v3 con la colonna `icona` e un valore usato in una pescata
      // (dati di fantasia).
      await creaDaFotografia(percorso, 3);
      final vecchio = await databaseFactory.openDatabase(percorso, options: OpenDatabaseOptions(singleInstance: false));
      await vecchio.execute('ALTER TABLE ValoreCondizione ADD COLUMN icona TEXT');
      await vecchio.execute("UPDATE ValoreCondizione SET icona = 'vecchia'");
      await vecchio.insert('Categoria', {'nome': 'Valle'});
      await vecchio.insert('Spot', {'nome': 'Valbrina', 'ambiente': 'Torrente', 'categoria_nome': 'Valle'});
      final pescata = await vecchio.insert('Pescata', {'data': '2026-02-10', 'fasciaOraria': 'alba', 'spot_nome': 'Valbrina'});
      final sereno = (await vecchio.rawQuery("SELECT id, condizione_id FROM ValoreCondizione WHERE nome = 'Sereno'")).single;
      await vecchio.insert('Pescata_Condizione', {
        'pescata_id': pescata,
        'condizione_id': sereno['condizione_id'],
        'valore_id': sereno['id'],
      });
      await vecchio.close();

      final db = await DatabaseHelper.apri(percorso, singleInstance: false);
      // La 4 ha tolto la colonna con i suoi valori; la 6 l'ha rimessa vuota e
      // ha dato le icone solo ai valori di base del Meteo.
      final icone = await db.rawQuery('SELECT DISTINCT icona FROM ValoreCondizione WHERE icona IS NOT NULL');
      expect(icone.map((r) => r['icona']), isNot(contains('vecchia')));
      // La pescata tiene il suo valore (per nome: dalla versione 10 i valori del
      // Meteo hanno gli id di un database nuovo) e la chiave esterna funziona ancora.
      final usato = (await db.rawQuery(
        'SELECT v.id, v.nome FROM Pescata_Condizione pc JOIN ValoreCondizione v ON v.id = pc.valore_id',
      )).single;
      expect(usato['nome'], 'Sereno');
      await expectLater(
        db.delete('ValoreCondizione', where: 'id = ?', whereArgs: [usato['id']]),
        throwsA(isA<DatabaseException>()),
      );
      // Tolti i dati di prova, il database è identico a uno nuovo.
      await db.delete('Pescata');
      await db.delete('Spot');
      await db.delete('Categoria');
      expect((await descriviDatabase(db))['schema'], nuovo['schema']);
      await db.close();
    });

    test('la versione 5 svuota l\'archivio meteo scaricato senza codice del tempo', () async {
      await creaDaFotografia(percorso, 4);
      final vecchio = await databaseFactory.openDatabase(percorso, options: OpenDatabaseOptions(singleInstance: false));
      await vecchio.insert('Categoria', {'nome': 'Valle'});
      await vecchio.insert('Spot', {'nome': 'Valbrina', 'ambiente': 'Torrente', 'categoria_nome': 'Valle'});
      final pescata = await vecchio.insert('Pescata', {'data': '2026-02-10', 'fasciaOraria': 'alba', 'spot_nome': 'Valbrina'});
      final cella = await vecchio.insert('CellaMeteo', {'latitudine': 44.25, 'longitudine': 8.125, 'elevazione': 820.0});
      // Un giorno con il codice e uno senza (scaricato prima della versione 3).
      await vecchio.insert('MeteoGiornaliero', {'cella_id': cella, 'data': '2026-02-09', 'pioggia_mm': 1.0});
      await vecchio.insert('MeteoGiornaliero', {'cella_id': cella, 'data': '2026-02-10', 'pioggia_mm': 0.0, 'codice_meteo': 3});
      await vecchio.insert('MeteoOrario', {'cella_id': cella, 'data_ora': '2026-02-10T05:00', 'temperatura': 4.0});
      await vecchio.insert('PescataMeteo', {
        'pescata_id': pescata,
        'cella_id': cella,
        'data': '2026-02-10',
        'latitudine': 44.2612,
        'longitudine': 8.1401,
      });
      await vecchio.close();

      final db = await DatabaseHelper.apri(percorso, singleInstance: false);
      expect(await db.query('PescataMeteo'), isEmpty);
      expect(await db.query('MeteoGiornaliero'), isEmpty);
      expect(await db.query('MeteoOrario'), isEmpty);
      // La pescata e la cella restano.
      expect(await db.query('Pescata'), hasLength(1));
      expect(await db.query('CellaMeteo'), hasLength(1));
      await db.close();
    });

    test('la versione 5 non tocca un archivio meteo che ha già il codice del tempo', () async {
      await creaDaFotografia(percorso, 4);
      final vecchio = await databaseFactory.openDatabase(percorso, options: OpenDatabaseOptions(singleInstance: false));
      final cella = await vecchio.insert('CellaMeteo', {'latitudine': 44.25, 'longitudine': 8.125, 'elevazione': 820.0});
      await vecchio.insert('MeteoGiornaliero', {'cella_id': cella, 'data': '2026-02-10', 'codice_meteo': 61});
      await vecchio.close();

      final db = await DatabaseHelper.apri(percorso, singleInstance: false);
      expect(await db.query('MeteoGiornaliero'), hasLength(1));
      await db.close();
    });

    test('la versione 6 toglie Plumbeo e Ventoso solo se mai usati e dà le icone al Meteo', () async {
      await creaDaFotografia(percorso, 5);
      final vecchio = await databaseFactory.openDatabase(percorso, options: OpenDatabaseOptions(singleInstance: false));
      await vecchio.insert('Categoria', {'nome': 'Valle'});
      await vecchio.insert('Spot', {'nome': 'Valbrina', 'ambiente': 'Torrente', 'categoria_nome': 'Valle'});
      Future<void> usa(int pescata, String valore) async {
        final v = (await vecchio.rawQuery(
          "SELECT v.id, v.condizione_id FROM ValoreCondizione v JOIN Condizione c ON c.id = v.condizione_id "
          "WHERE c.nome = 'Meteo' AND v.nome = ?",
          [valore],
        )).single;
        await vecchio.insert('Pescata', {'id': pescata, 'data': '2026-02-1$pescata', 'fasciaOraria': 'alba', 'spot_nome': 'Valbrina'});
        await vecchio.insert('Pescata_Condizione', {
          'pescata_id': pescata,
          'condizione_id': v['condizione_id'],
          'valore_id': v['id'],
        });
      }

      // Dati di fantasia: una pescata con Plumbeo e una con Pioggia.
      await usa(1, 'Plumbeo');
      await usa(2, 'Pioggia');
      await vecchio.close();

      final db = await DatabaseHelper.apri(percorso, singleInstance: false);
      final meteo = await db.rawQuery(
        "SELECT v.nome, v.ordine, v.icona FROM ValoreCondizione v JOIN Condizione c ON c.id = v.condizione_id "
        "WHERE c.nome = 'Meteo' ORDER BY v.ordine",
      );
      expect(meteo.map((r) => (r['nome'], r['ordine'], r['icona'])), [
        ('Sereno', 0, 'sole'),
        ('Velato', 1, 'velato'),
        ('Variabile', 2, 'variabile'),
        ('Coperto', 3, 'coperto'),
        ('Plumbeo', 4, null), // usato: resta
        ('Pioggia', 5, 'pioggia'),
      ]);
      // Le pescate hanno ancora i loro valori.
      final usati = await db.rawQuery(
        'SELECT pc.pescata_id, v.nome FROM Pescata_Condizione pc '
        'JOIN ValoreCondizione v ON v.id = pc.valore_id ORDER BY pc.pescata_id',
      );
      expect(usati.map((r) => r['nome']), ['Plumbeo', 'Pioggia']);
      await db.close();
    });

    test('la versione 6 rinumera i valori rimasti e le pescate li seguono', () async {
      await creaDaFotografia(percorso, 5);
      final vecchio = await databaseFactory.openDatabase(percorso, options: OpenDatabaseOptions(singleInstance: false));
      await vecchio.insert('Categoria', {'nome': 'Valle'});
      await vecchio.insert('Spot', {'nome': 'Valbrina', 'ambiente': 'Torrente', 'categoria_nome': 'Valle'});
      await vecchio.insert('Pescata', {'id': 1, 'data': '2026-02-10', 'fasciaOraria': 'alba', 'spot_nome': 'Valbrina'});
      final pioggia = (await vecchio.rawQuery(
        "SELECT v.id, v.condizione_id FROM ValoreCondizione v JOIN Condizione c ON c.id = v.condizione_id "
        "WHERE c.nome = 'Meteo' AND v.nome = 'Pioggia'",
      )).single;
      await vecchio.insert('Pescata_Condizione', {
        'pescata_id': 1,
        'condizione_id': pioggia['condizione_id'],
        'valore_id': pioggia['id'],
      });
      await vecchio.close();

      final db = await DatabaseHelper.apri(percorso, singleInstance: false);
      final nuovoId = (await db.rawQuery(
        "SELECT v.id FROM ValoreCondizione v JOIN Condizione c ON c.id = v.condizione_id "
        "WHERE c.nome = 'Meteo' AND v.nome = 'Pioggia'",
      )).single['id'];
      // Plumbeo è stato tolto e, con la versione 10, anche Livello, Trasparenza e
      // Fondo (mai usati): Pioggia prende il numero che ha in un database nuovo.
      expect(nuovoId, 5);
      expect((await db.query('Pescata_Condizione')).single['valore_id'], nuovoId);
      expect(await db.rawQuery('PRAGMA foreign_key_check'), isEmpty);
      await db.close();
    });

    test('la versione 7 ricava le specie cercate dalle specie prese nello spot', () async {
      // Database v6 con uno storico di fantasia:
      //   Valbrina:     pescata 1 con 2 trote, pescata 2 senza catture
      //   Riva Bassa:   pescata 3 senza catture (lì non si è mai preso niente)
      //   senza spot:   pescata 4 con 1 cavedano
      await creaDaFotografia(percorso, 6);
      final vecchio = await databaseFactory.openDatabase(percorso, options: OpenDatabaseOptions(singleInstance: false));
      await vecchio.insert('Categoria', {'nome': 'Valle'});
      await vecchio.insert('Spot', {'nome': 'Valbrina', 'ambiente': 'Torrente', 'categoria_nome': 'Valle'});
      await vecchio.insert('Spot', {'nome': 'Riva Bassa', 'ambiente': 'Torrente', 'categoria_nome': 'Valle'});
      await vecchio.insert('Specie', {'nome': 'Trota'});
      await vecchio.insert('Specie', {'nome': 'Cavedano'});
      for (final (id, data, spot) in [
        (1, '2026-02-10', 'Valbrina'),
        (2, '2026-02-11', 'Valbrina'),
        (3, '2026-02-12', 'Riva Bassa'),
        (4, '2026-02-13', null),
      ]) {
        await vecchio.insert('Pescata', {'id': id, 'data': data, 'fasciaOraria': 'alba', 'spot_nome': spot});
      }
      await vecchio.insert('RiepilogoSpecie', {'pescata_id': 1, 'specie_nome': 'Trota', 'quantita': 2});
      await vecchio.insert('RiepilogoSpecie', {'pescata_id': 4, 'specie_nome': 'Cavedano', 'quantita': 1});
      await vecchio.close();

      final db = await DatabaseHelper.apri(percorso, singleInstance: false);
      final cercate = await db.query('Pescata_SpecieCercata', orderBy: 'pescata_id, specie_nome');
      expect([for (final r in cercate) '${r['pescata_id']}:${r['specie_nome']}'], [
        '1:Trota',
        '2:Trota', // il cappotto a Valbrina conta per la trota
        '4:Cavedano',
      ]);
      expect(await db.rawQuery('PRAGMA foreign_key_check'), isEmpty);
      await db.close();
    });

    test('la versione 8 aggiunge il voto e lascia senza voto le pescate già registrate', () async {
      await creaDaFotografia(percorso, 7);
      final vecchio = await databaseFactory.openDatabase(percorso, options: OpenDatabaseOptions(singleInstance: false));
      await vecchio.insert('Pescata', {'id': 1, 'data': '2026-02-10', 'fasciaOraria': 'alba'});
      await vecchio.close();

      final db = await DatabaseHelper.apri(percorso, singleInstance: false);
      expect((await db.query('Pescata')).single['voto'], isNull);
      await db.update('Pescata', {'voto': 'bene'}, where: 'id = 1');
      expect(() => db.update('Pescata', {'voto': 'ottimo'}, where: 'id = 1'), throwsA(isA<DatabaseException>()));
      await db.close();
    });

    test('la versione 9 aggiunge lo sforzo e lascia senza sforzo le pescate già registrate', () async {
      await creaDaFotografia(percorso, 8);
      final vecchio = await databaseFactory.openDatabase(percorso, options: OpenDatabaseOptions(singleInstance: false));
      await vecchio.insert('Pescata', {'id': 1, 'data': '2026-02-10', 'fasciaOraria': 'alba', 'voto': 'bene'});
      await vecchio.close();

      final db = await DatabaseHelper.apri(percorso, singleInstance: false);
      final riga = (await db.query('Pescata')).single;
      expect((riga['voto'], riga['sforzo']), ('bene', null));
      await db.update('Pescata', {'sforzo': 'parte'}, where: 'id = 1');
      expect(() => db.update('Pescata', {'sforzo': 'metà'}, where: 'id = 1'), throwsA(isA<DatabaseException>()));
      await db.close();
    });

    test('un database nuovo ha come unica condizione il Meteo, in tutti gli ambienti e con le icone', () async {
      final db = await DatabaseHelper.apri(inMemoryDatabasePath, singleInstance: false);
      expect((await db.query('Condizione')).map((r) => r['nome']), ['Meteo']);
      final valori = await db.query('ValoreCondizione', orderBy: 'ordine');
      expect(valori.map((r) => (r['nome'], r['icona'])), [
        ('Sereno', 'sole'),
        ('Velato', 'velato'),
        ('Variabile', 'variabile'),
        ('Coperto', 'coperto'),
        ('Pioggia', 'pioggia'),
      ]);
      expect(
        (await db.query('Ambiente_Condizione', orderBy: 'ambiente_nome')).map((r) => r['ambiente_nome']),
        ['Fiume', 'Lago', 'Mare', 'Torrente'],
      );
      await db.close();
    });

    test('la versione 10 toglie Livello, Trasparenza e Fondo solo se mai usati', () async {
      // Database v9 con una pescata di fantasia che usa Livello = Morbida e Meteo = Velato
      await creaDaFotografia(percorso, 9);
      final vecchio = await databaseFactory.openDatabase(percorso, options: OpenDatabaseOptions(singleInstance: false));
      await vecchio.insert('Categoria', {'nome': 'Valle'});
      await vecchio.insert('Spot', {'nome': 'Valbrina', 'ambiente': 'Torrente', 'categoria_nome': 'Valle'});
      await vecchio.insert('Pescata', {'id': 1, 'data': '2026-02-10', 'fasciaOraria': 'alba', 'spot_nome': 'Valbrina'});
      Future<void> usa(String condizione, String valore) async {
        final v = (await vecchio.rawQuery(
          'SELECT v.id, v.condizione_id FROM ValoreCondizione v JOIN Condizione c ON c.id = v.condizione_id '
          'WHERE c.nome = ? AND v.nome = ?',
          [condizione, valore],
        )).single;
        await vecchio.insert('Pescata_Condizione', {
          'pescata_id': 1,
          'condizione_id': v['condizione_id'],
          'valore_id': v['id'],
        });
      }

      await usa('Livello', 'Morbida');
      await usa('Meteo', 'Velato');
      await vecchio.close();

      final db = await DatabaseHelper.apri(percorso, singleInstance: false);
      // Il Livello usato resta, con tutti i suoi valori; Trasparenza e Fondo, mai usati, no
      expect(
        (await db.query('Condizione', orderBy: 'ordine')).map((r) => (r['nome'], r['ordine'])),
        [('Livello', 0), ('Meteo', 1)],
      );
      final livello = await db.rawQuery(
        "SELECT v.nome FROM ValoreCondizione v JOIN Condizione c ON c.id = v.condizione_id "
        "WHERE c.nome = 'Livello' ORDER BY v.ordine",
      );
      expect(livello.map((r) => r['nome']), ['Secca', 'Magra', 'Normale', 'Morbida', 'Piena']);
      // La pescata ha ancora i suoi valori
      final usati = await db.rawQuery(
        'SELECT v.nome FROM Pescata_Condizione pc JOIN ValoreCondizione v ON v.id = pc.valore_id '
        'AND v.condizione_id = pc.condizione_id ORDER BY v.nome',
      );
      expect(usati.map((r) => r['nome']), ['Morbida', 'Velato']);
      expect(await db.rawQuery('PRAGMA foreign_key_check'), isEmpty);
      await db.close();
    });

    test('le versioni dei passaggi vanno da 2 alla versione attuale, senza buchi', () {
      expect(
        migrazioni.keys.toList()..sort(),
        [for (var v = 2; v <= DatabaseHelper.versioneSchema; v++) v],
      );
    });
  });

  group('Migrazioni - Meccanismo', () {
    /// Database installato con la versione 1 (dalla sua fotografia) con uno spot, due coordinate, una pescata e
    /// una pianificazione: le tabelle figlie di Spot, con azioni CASCADE e
    /// SET NULL che una ricostruzione sbagliata farebbe partire.
    Future<void> creaVersione1ConDati() async {
      await creaDaFotografia(percorso, 1);
      final db = await databaseFactory.openDatabase(
        percorso,
        options: OpenDatabaseOptions(singleInstance: false),
      );
      await db.insert('Categoria', {'nome': 'Valle'});
      await db.insert('Spot', {'nome': 'Valbrina', 'ambiente': 'Torrente', 'categoria_nome': 'Valle'});
      for (var i = 0; i < 2; i++) {
        await db.insert('Coordinata', {
          'spot_nome': 'Valbrina',
          'ordine': i,
          'latitudine': 44.26 + i / 1000,
          'longitudine': 8.14,
        });
      }
      await db.insert('Pescata', {'data': '2026-02-10', 'fasciaOraria': 'alba', 'spot_nome': 'Valbrina'});
      await db.insert('Pianificazione', {'data': '2026-03-01', 'fasciaOraria': 'alba', 'spot_nome': 'Valbrina'});
      await db.close();
    }

    Future<Database> apriAllaVersione(int versione, Map<int, Migrazione> passaggi) =>
        DatabaseHelper.apri(percorso, singleInstance: false, versione: versione, passaggi: passaggi);

    Future<int> conta(Database db, String tabella) async =>
        (await db.rawQuery('SELECT COUNT(*) AS n FROM $tabella')).single['n'] as int;

    test('ricostruire una tabella non tocca le tabelle figlie e mantiene le chiavi esterne', () async {
      await creaVersione1ConDati();

      // Versione 2 finta: Spot riceve un CHECK in più sul nome.
      final db = await apriAllaVersione(2, {
        2: (db) async {
          final sql = (await db.rawQuery("SELECT sql FROM sqlite_master WHERE name = 'Spot'")).single['sql'] as String;
          final colonne = [
            for (final c in await db.rawQuery('PRAGMA table_info(Spot)')) c['name'] as String,
          ];
          await ricostruisciTabella(
            db,
            tabella: 'Spot',
            creaTabella: sql.replaceFirst(RegExp(r'\)\s*$'), ', CHECK (length(nome) <= 60))'),
            colonne: colonne,
            indici: const [
              'CREATE INDEX idx_spot_categoria ON Spot (categoria_nome)',
              'CREATE INDEX idx_spot_ambiente ON Spot (ambiente)',
            ],
          );
        },
      });

      expect(await db.getVersion(), 2);
      // Le azioni a cascata non sono partite: figlie intatte
      expect(await conta(db, 'Coordinata'), 2);
      expect(await conta(db, 'Pianificazione'), 1);
      expect((await db.query('Pescata')).single['spot_nome'], 'Valbrina');
      // Indici ricreati, chiavi esterne di nuovo attive
      final indici = await db.rawQuery("SELECT name FROM sqlite_master WHERE type = 'index' AND tbl_name = 'Spot'");
      expect(indici.map((r) => r['name']), containsAll(['idx_spot_categoria', 'idx_spot_ambiente']));
      expect((await db.rawQuery('PRAGMA foreign_keys')).first['foreign_keys'], 1);
      // Il nuovo vincolo vale
      await expectLater(
        db.insert('Spot', {'nome': 'x' * 61, 'ambiente': 'Torrente', 'categoria_nome': 'Valle'}),
        throwsA(isA<DatabaseException>()),
      );
      // Le tabelle figlie puntano alla tabella nuova: le azioni ora funzionano
      await db.delete('Spot', where: 'nome = ?', whereArgs: ['Valbrina']);
      expect(await conta(db, 'Coordinata'), 0);
      expect(await conta(db, 'Pianificazione'), 0);
      expect((await db.query('Pescata')).single['spot_nome'], isNull);
      await db.close();
    });

    test('un passaggio che fallisce annulla tutto l\'aggiornamento', () async {
      await creaVersione1ConDati();

      await expectLater(
        apriAllaVersione(2, {
          2: (db) async {
            await db.execute('ALTER TABLE Spot ADD COLUMN prova INTEGER');
            throw StateError('passaggio guasto');
          },
        }),
        throwsA(isA<StateError>()),
      );

      final db = await apriAllaVersione(1, const {});
      expect(await db.getVersion(), 1);
      final colonne = (await db.rawQuery('PRAGMA table_info(Spot)')).map((c) => c['name']);
      expect(colonne, isNot(contains('prova')));
      expect(await conta(db, 'Coordinata'), 2);
      await db.close();
    });

    test('un passaggio che lascia righe senza padre viene annullato', () async {
      await creaVersione1ConDati();

      // Con le chiavi esterne spente il DELETE riesce, ma lascia lo spot
      // senza categoria: il controllo finale lo scopre.
      await expectLater(
        apriAllaVersione(2, {2: (db) => db.execute('DELETE FROM Categoria')}),
        throwsA(isA<StateError>().having((e) => e.message, 'message', contains('chiavi esterne'))),
      );

      final db = await apriAllaVersione(1, const {});
      expect(await conta(db, 'Categoria'), 1);
      await db.close();
    });

    test('un passaggio mancante blocca l\'aggiornamento', () async {
      await creaVersione1ConDati();

      await expectLater(
        apriAllaVersione(3, {2: (db) async {}}),
        throwsA(isA<StateError>().having((e) => e.message, 'message', contains('versione 3'))),
      );

      final db = await apriAllaVersione(1, const {});
      expect(await db.getVersion(), 1);
      await db.close();
    });

    test('un database più recente dell\'app non viene aperto né modificato', () async {
      await creaVersione1ConDati();
      final futuro = await apriAllaVersione(2, {2: (db) async {}});
      await futuro.close();

      await expectLater(apriAllaVersione(1, const {}), throwsA(isA<StateError>()));

      final db = await apriAllaVersione(2, const {});
      expect(await db.getVersion(), 2);
      expect(await conta(db, 'Spot'), 1);
      await db.close();
    });
  });
}
