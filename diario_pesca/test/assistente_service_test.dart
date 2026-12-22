import 'dart:convert';

import 'package:diario_pesca/data/database_helper.dart';
import 'package:diario_pesca/models/assistente/risposta_assistente.dart';
import 'package:diario_pesca/services/assistente/assistente_service.dart';
import 'package:diario_pesca/services/assistente/cliente_ai.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Dati di fantasia: Ponte Ruga e Lago Nero, trote e cavedani.

/// AI finta: restituisce le risposte preparate, in ordine, e ricorda le
/// richieste. Una risposta può essere un [ErroreAi] da lanciare.
class AiFinta implements ClienteAi {
  AiFinta(this.risposte);

  final List<Object> risposte;
  final richieste = <({String modello, String istruzioni, List<MessaggioAi> messaggi})>[];

  @override
  Future<String> genera({
    required String modello,
    required String istruzioni,
    required List<MessaggioAi> messaggi,
  }) async {
    richieste.add((modello: modello, istruzioni: istruzioni, messaggi: messaggi));
    final r = risposte.removeAt(0);
    if (r is ErroreAi) throw r;
    return r as String;
  }

  @override
  Future<List<ModelloAi>> modelli() async => const [];

  @override
  void chiudi() {}
}

String _piano(String sql, {String tipo = 'numero', String frase = '', Map<String, String> colonne = const {}}) =>
    jsonEncode({'sql': sql, 'tipo': tipo, 'frase': frase, 'colonne': colonne});

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late DatabaseHelper dbHelper;
  late AssistenteService servizio;
  final oggi = DateTime(2026, 12, 21);

  setUp(() async {
    dbHelper = DatabaseHelper.inMemory();
    final db = await dbHelper.database;
    servizio = AssistenteService(dbHelper: dbHelper);
    await db.insert('Categoria', {'nome': 'Valle A'});
    for (final spot in ['Ponte Ruga', 'Lago Nero']) {
      await db.insert('Spot', {'nome': spot, 'ambiente': 'Torrente', 'categoria_nome': 'Valle A'});
    }
    await db.insert('Specie', {'nome': 'Trota'});
    await db.insert('Specie', {'nome': 'Cavedano'});
    await db.insert('Caratteristica', {'specie_nome': 'Trota', 'nome': 'Over 30'});
    final p1 = await db.insert('Pescata', {'data': '2026-04-20', 'fasciaOraria': 'mattina', 'spot_nome': 'Ponte Ruga'});
    final p2 = await db.insert('Pescata', {'data': '2026-05-03', 'fasciaOraria': 'alba', 'spot_nome': 'Lago Nero'});
    await db.insert('RiepilogoSpecie', {'pescata_id': p1, 'specie_nome': 'Trota', 'quantita': 7});
    await db.insert('RiepilogoSpecie', {'pescata_id': p2, 'specie_nome': 'Trota', 'quantita': 3});
  });

  tearDown(() async => dbHelper.close());

  group('AssistenteService', () {
    test('il catalogo per le istruzioni ha specie, caratteristiche, ambienti e condizioni, non gli spot', () async {
      final catalogo = await servizio.leggiCatalogo();
      expect(catalogo.specie, {'Cavedano': <String>[], 'Trota': ['Over 30']});
      expect(catalogo.ambienti, containsAll(['Torrente', 'Lago']));
      expect(catalogo.condizioni['Meteo'], contains('Sereno'));
    });

    test('una domanda: la query gira sul telefono e la frase si compila con i valori veri', () async {
      final ai = AiFinta([
        _piano(
          "SELECT p.spot_nome AS spot, SUM(r.quantita) AS catture FROM Pescata p JOIN RiepilogoSpecie r "
          "ON r.pescata_id = p.id GROUP BY p.spot_nome ORDER BY catture DESC",
          tipo: 'classifica',
          frase: 'Lo spot migliore è {spot}, con {catture} catture su {totale:catture}.',
        ),
      ]);
      final risultato = await servizio.chiedi('Dove ho preso di più?', ai: ai, modelli: ['principale'], oggi: oggi);
      expect(risultato.frase, 'Lo spot migliore è Ponte Ruga, con 7 catture su 10.');
      expect(risultato.righe, hasLength(2));
      expect(risultato.piano.tipo, TipoRisposta.classifica);
      // All'AI va la domanda, con le istruzioni: non i dati
      final richiesta = ai.richieste.single;
      expect(richiesta.messaggi.single.testo, 'Dove ho preso di più?');
      expect(richiesta.istruzioni, contains('- Trota: Over 30'));
      expect(richiesta.istruzioni, isNot(contains('Ponte Ruga')));
    });

    test('se il principale è sovraccarico passa a quello di riserva; se lo sono tutti lo dice', () async {
      final ai = AiFinta([
        const ErroreAi(TipoErroreAi.occupato),
        _piano('SELECT COUNT(*) AS n FROM Pescata', frase: '{n} pescate.'),
      ]);
      final risultato = await servizio.chiedi('Quante pescate?', ai: ai, modelli: ['principale', 'riserva'], oggi: oggi);
      expect(risultato.frase, '2 pescate.');

      final tuttiOccupati = AiFinta([const ErroreAi(TipoErroreAi.occupato), const ErroreAi(TipoErroreAi.occupato)]);
      await expectLater(
        servizio.chiedi('?', ai: tuttiOccupati, modelli: ['principale', 'riserva'], oggi: oggi),
        throwsA(isA<ErroreAi>().having((e) => e.tipo, 'tipo', TipoErroreAi.occupato)),
      );
    });

    test('se il principale ha finito le richieste passa a quello di riserva', () async {
      final ai = AiFinta([
        const ErroreAi(TipoErroreAi.limite),
        _piano('SELECT COUNT(*) AS n FROM Pescata', frase: '{n} pescate.'),
      ]);
      final risultato = await servizio.chiedi('Quante pescate?', ai: ai, modelli: ['principale', 'riserva'], oggi: oggi);
      expect(risultato.frase, '2 pescate.');
      expect([for (final r in ai.richieste) r.modello], ['principale', 'riserva']);

      // Una chiave sbagliata non si aggira cambiando modello
      final senzaChiave = AiFinta([const ErroreAi(TipoErroreAi.chiave)]);
      await expectLater(
        servizio.chiedi('Quante pescate?', ai: senzaChiave, modelli: ['principale', 'riserva'], oggi: oggi),
        throwsA(isA<ErroreAi>().having((e) => e.tipo, 'tipo', TipoErroreAi.chiave)),
      );
      expect(senzaChiave.richieste, hasLength(1));
    });

    test('una query che SQLite rifiuta torna all\'AI con l\'errore, una volta sola', () async {
      final ai = AiFinta([
        _piano('SELECT colonna_che_non_esiste FROM Pescata'),
        _piano('SELECT COUNT(*) AS n FROM Pescata', frase: '{n} pescate.'),
      ]);
      final risultato = await servizio.chiedi('Quante pescate?', ai: ai, modelli: ['m'], oggi: oggi);
      expect(risultato.frase, '2 pescate.');
      final correzione = ai.richieste.last.messaggi;
      // Domanda, prima risposta dell'AI, richiesta di correzione con l'errore
      expect(correzione, hasLength(3));
      expect(correzione[1].dellUtente, isFalse);
      expect(correzione[2].testo, contains('colonna_che_non_esiste'));

      final sempreSbagliata = AiFinta([_piano('SELECT x FROM Pescata'), _piano('SELECT y FROM Pescata')]);
      await expectLater(
        servizio.chiedi('?', ai: sempreSbagliata, modelli: ['m'], oggi: oggi),
        throwsA(isA<DatabaseException>()),
      );
    });

    test('una query che modifica il diario non viene eseguita, nemmeno dopo la correzione', () async {
      final ai = AiFinta([_piano('DELETE FROM Pescata'), _piano('UPDATE Pescata SET note = 1')]);
      await expectLater(
        servizio.chiedi('Cancella tutto', ai: ai, modelli: ['m'], oggi: oggi),
        throwsA(isA<RispostaNonValida>()),
      );
      expect((await (await dbHelper.database).query('Pescata')).length, 2);
    });

    test('l\'AI può dire che la domanda non riguarda il diario; il JSON si trova anche in un blocco di codice', () async {
      final ai = AiFinta(['```json\n{"errore": "Il diario non registra le maree."}\n```']);
      await expectLater(
        servizio.chiedi('Com\'era la marea?', ai: ai, modelli: ['m'], oggi: oggi),
        throwsA(isA<RispostaNonValida>()
            .having((e) => e.dallAssistente, 'dallAssistente', isTrue)
            .having((e) => e.messaggio, 'messaggio', 'Il diario non registra le maree.')),
      );
    });

    test('oltre 500 righe il risultato si taglia e lo dice', () async {
      final piano = PianoRisposta.daJson(
        jsonDecode(_piano(
          'WITH RECURSIVE n(i) AS (SELECT 1 UNION ALL SELECT i + 1 FROM n WHERE i < 600) SELECT i FROM n',
          tipo: 'tabella',
          frase: '{righe} righe.',
        )) as Map<String, Object?>,
      );
      final risultato = await servizio.esegui('Numeri', piano);
      expect((risultato.righe.length, risultato.troncato), (500, true));
    });

    test('una richiesta salvata si rilancia senza AI e si elimina', () async {
      final piano = PianoRisposta.daJson(
        jsonDecode(_piano("SELECT SUM(quantita) AS trote FROM RiepilogoSpecie WHERE specie_nome = 'Trota'",
            frase: '{trote} trote.')) as Map<String, Object?>,
      );
      final salvata = await servizio.salvaRichiesta(' Quante trote? ', piano, adesso: oggi);
      final richieste = await servizio.getRichieste();
      expect(richieste.single.domanda, 'Quante trote?');
      expect(richieste.single.piano.sql, piano.sql);

      // Dopo una pescata nuova la richiesta salvata dà il numero aggiornato
      final db = await dbHelper.database;
      final p = await db.insert('Pescata', {'data': '2026-06-01', 'fasciaOraria': 'sera', 'spot_nome': 'Lago Nero'});
      await db.insert('RiepilogoSpecie', {'pescata_id': p, 'specie_nome': 'Trota', 'quantita': 2});
      expect((await servizio.esegui(richieste.single.domanda, richieste.single.piano)).frase, '12 trote.');

      await servizio.eliminaRichiesta(salvata.id!);
      expect(await servizio.getRichieste(), isEmpty);
    });
  });

  group('ClienteGemini', () {
    test('manda chiave, istruzioni e conversazione; la risposta salta le parti di ragionamento', () async {
      late http.Request inviata;
      final gemini = ClienteGemini(
        chiave: 'chiave-di-prova',
        client: MockClient((richiesta) async {
          inviata = richiesta;
          return http.Response(
            jsonEncode({
              'candidates': [
                {
                  'content': {
                    'parts': [
                      {'text': 'ci penso', 'thought': true},
                      {'text': '{"sql": "SELECT 1"}'},
                    ],
                  },
                },
              ],
            }),
            200,
          );
        }),
      );
      final testo = await gemini.genera(
        modello: 'gemini-4-hydrogen',
        istruzioni: 'Istruzioni',
        messaggi: const [MessaggioAi.utente('Domanda'), MessaggioAi.ai('Risposta'), MessaggioAi.utente('Correggi')],
      );
      expect(testo, '{"sql": "SELECT 1"}');
      expect(inviata.url.path, '/v1beta/models/gemini-4-hydrogen:generateContent');
      expect(inviata.headers['x-goog-api-key'], 'chiave-di-prova');
      final corpo = jsonDecode(inviata.body) as Map<String, Object?>;
      expect((corpo['systemInstruction'] as Map)['parts'], [
        {'text': 'Istruzioni'},
      ]);
      expect([for (final c in corpo['contents'] as List) (c as Map)['role']], ['user', 'model', 'user']);
    });

    test('gli errori di Gemini diventano chiave, limite, modello', () {
      expect(erroreDaRisposta(429, {'error': {'status': 'RESOURCE_EXHAUSTED'}}).tipo, TipoErroreAi.limite);
      expect(
        erroreDaRisposta(400, {
          'error': {'message': 'API key not valid. Please pass a valid API key.', 'status': 'INVALID_ARGUMENT'},
        }).tipo,
        TipoErroreAi.chiave,
      );
      expect(erroreDaRisposta(403, null).tipo, TipoErroreAi.chiave);
      expect(erroreDaRisposta(404, null).tipo, TipoErroreAi.modello);
      expect(
        erroreDaRisposta(503, {
          'error': {'message': 'This model is currently experiencing high demand.', 'status': 'UNAVAILABLE'},
        }).tipo,
        TipoErroreAi.occupato,
      );
      expect(erroreDaRisposta(500, null).tipo, TipoErroreAi.altro);
    });

    test('l\'elenco dei modelli tiene solo quelli che generano testo', () async {
      final gemini = ClienteGemini(
        chiave: 'k',
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'models': [
                {
                  'name': 'models/gemini-4-hydrogen',
                  'displayName': 'Gemini 4 Hydrogen',
                  'supportedGenerationMethods': ['generateContent', 'countTokens'],
                },
                {
                  'name': 'models/gemini-embedding-2',
                  'displayName': 'Gemini Embedding 2',
                  'supportedGenerationMethods': ['embedContent'],
                },
              ],
            }),
            200,
          ),
        ),
      );
      final modelli = await gemini.modelli();
      expect([for (final m in modelli) (m.nome, m.nomeVisibile)], [('gemini-4-hydrogen', 'Gemini 4 Hydrogen')]);
    });
  });
}
