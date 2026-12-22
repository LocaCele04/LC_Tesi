import 'dart:convert';

import 'package:diario_pesca/data/database_helper.dart';
import 'package:diario_pesca/models/assistente/risposta_assistente.dart';
import 'package:diario_pesca/services/assistente/controllo_query.dart';
import 'package:diario_pesca/services/assistente/istruzioni_assistente.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Dati di fantasia: Ponte Ruga, trote e cavedani.

const _catalogo = CatalogoPerAssistente(
  specie: {
    'Trota': ['Over 30', 'Over 40', 'Marmorata'],
    'Cavedano': [],
  },
  ambienti: ['Torrente', 'Laterale', 'Lago'],
  condizioni: {
    'Meteo': ['Sereno', 'Coperto', 'Pioggia'],
  },
);

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Assistente - controllo delle query', () {
    test('ammette una SELECT o un WITH, anche con il punto e virgola finale', () {
      expect(problemaQuery('SELECT COUNT(*) FROM Pescata'), isNull);
      expect(problemaQuery('  with x AS (SELECT 1) SELECT * FROM x ;  '), isNull);
      // Le parole dentro le stringhe non contano, e REPLACE come funzione va bene
      expect(problemaQuery("SELECT replace(nome, 'a', 'b') FROM Esca WHERE nome = 'Delete; drop'"), isNull);
      expect(problemaQuery("SELECT 'l''esca' AS x"), isNull);
    });

    test('rifiuta tutto ciò che non è una lettura', () {
      for (final sql in [
        'DELETE FROM Pescata',
        'UPDATE Pescata SET note = 1',
        'WITH x AS (SELECT 1) DELETE FROM Pescata',
        'SELECT 1; DROP TABLE Pescata',
        'PRAGMA table_info(Pescata)',
        "ATTACH 'altro.db' AS a",
        'SELECT 1 -- commento',
        'SELECT /* commento */ 1',
        "SELECT 'stringa aperta",
        '',
      ]) {
        expect(problemaQuery(sql), isNotNull, reason: sql);
      }
    });

    test('il limite chiede una riga in più per capire se il risultato è tagliato', () {
      expect(conLimite('SELECT 1;', massimo: 10), 'SELECT * FROM (SELECT 1) LIMIT 11');
    });
  });

  group('Assistente - risposta e frase', () {
    test('il piano si legge dal JSON; l\'AI può dire che non si può rispondere', () {
      final piano = PianoRisposta.daJson(
        jsonDecode('{"sql": "SELECT 1 AS n", "tipo": "numero", "frase": "Sono {n}.", "colonne": {"n": "Numero"}}')
            as Map<String, Object?>,
      );
      expect((piano.sql, piano.tipo, piano.frase, piano.etichetta('n')), ('SELECT 1 AS n', TipoRisposta.numero, 'Sono {n}.', 'Numero'));
      expect(PianoRisposta.daJson(piano.inJson()).sql, piano.sql);
      // Un piano senza spiegazione (salvato prima che ci fosse) si legge lo stesso
      expect(piano.spiegazione, '');
      final spiegato = PianoRisposta.daJson({...piano.inJson(), 'spiegazione': ' Ho contato le pescate. '});
      expect(PianoRisposta.daJson(spiegato.inJson()).spiegazione, 'Ho contato le pescate.');

      expect(
        () => PianoRisposta.daJson({'errore': 'Il diario non ha dati sulle maree.'}),
        throwsA(isA<RispostaNonValida>().having((e) => e.dallAssistente, 'dallAssistente', isTrue)),
      );
      expect(() => PianoRisposta.daJson({'sql': 'SELECT 1', 'tipo': 'torta'}), throwsA(isA<RispostaNonValida>()));
      expect(() => PianoRisposta.daJson({'tipo': 'numero'}), throwsA(isA<RispostaNonValida>()));
    });

    test('la frase si compila sul telefono: prima riga, numero di righe, totale', () {
      final righe = [
        {'spot': 'Ponte Ruga', 'catture': 12, 'media': 0.238},
        {'spot': 'Lago Nero', 'catture': 5, 'media': 2.5},
      ];
      expect(
        compilaFrase('Primo {spot} con {catture} (media {media}); {righe} spot, {totale:catture} in tutto.', righe),
        'Primo Ponte Ruga con 12 (media 0,24); 2 spot, 17 in tutto.',
      );
      // Un segnaposto sconosciuto resta, così l'errore si vede
      expect(compilaFrase('{boh}', righe), '{boh}');
      expect(compilaFrase('Trovate {righe} pescate.', const []), 'Trovate 0 pescate.');
      expect([formattaValore(3.0), formattaValore(2.54), formattaValore(null)], ['3', '2,5', '–']);
    });
  });

  group('Assistente - istruzioni', () {
    final istruzioni = istruzioniAssistente(_catalogo, oggi: DateTime(2026, 12, 21));

    test('contengono la data, il catalogo e il formato, e nessun dato delle pescate', () {
      expect(istruzioni, contains('Oggi è il 2026-12-21'));
      expect(istruzioni, contains('- Trota: Over 30, Over 40, Marmorata'));
      expect(istruzioni, contains('- Cavedano'));
      expect(istruzioni, contains('Tipi di ambiente: Torrente, Laterale, Lago'));
      expect(istruzioni, contains('- Meteo: Sereno, Coperto, Pioggia'));
      expect(istruzioni, contains('{totale:nome_colonna}'));
      expect(istruzioni, contains("('sera', 20, 24)"));
    });

    test('le query degli esempi passano il controllo e funzionano sul database vero', () async {
      final esempi = RegExp(r'^\{"sql": "(SELECT|WITH).*\}$', multiLine: true)
          .allMatches(istruzioni)
          .map((m) => PianoRisposta.daJson(jsonDecode(m.group(0)!) as Map<String, Object?>))
          .toList();
      expect(esempi, hasLength(5));
      final dbHelper = DatabaseHelper.inMemory();
      final db = await dbHelper.database;
      addTearDown(dbHelper.close);
      for (final piano in esempi) {
        expect(problemaQuery(piano.sql), isNull, reason: piano.sql);
        // Sul database vuoto non ci sono righe, ma la query deve essere giusta
        await db.rawQuery(conLimite(piano.sql));
        expect(piano.spiegazione, isNotEmpty, reason: piano.sql);
        // Ogni segnaposto della frase è una colonna, {righe} o un totale
        for (final m in RegExp(r'\{([^{}]+)\}').allMatches(piano.frase)) {
          final s = m.group(1)!;
          final colonna = s.startsWith('totale:') ? s.substring(7) : s;
          expect(s == 'righe' || piano.colonne.containsKey(colonna), isTrue, reason: '$s in ${piano.frase}');
        }
      }
    });

    test('la correzione rimanda la query e l\'errore di SQLite', () {
      final testo = richiestaCorrezione('SELECT x FROM Pescata', 'no such column: x');
      expect(testo, contains('SELECT x FROM Pescata'));
      expect(testo, contains('no such column: x'));
    });
  });
}
