import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../../data/database_helper.dart';
import '../../models/assistente/richiesta_salvata.dart';
import '../../models/assistente/risposta_assistente.dart';
import 'cliente_ai.dart';
import 'controllo_query.dart';
import 'istruzioni_assistente.dart';

/// L'assistente del diario ([REQ-FUN-22]): una domanda in italiano diventa
/// una query, scritta dall'AI ed eseguita sul telefono.
///
/// All'AI vanno solo la domanda, le istruzioni (schema e regole) e i nomi
/// del catalogo; mai i dati delle pescate né il risultato. La query passa
/// dal controllo ([problemaQuery]) e gira su una connessione in sola
/// lettura ([DatabaseHelper.apriInLettura]): anche una query sbagliata non
/// può cambiare il diario.
class AssistenteService {
  AssistenteService({required DatabaseHelper dbHelper}) : _dbHelper = dbHelper;

  final DatabaseHelper _dbHelper;

  /// I nomi del catalogo da mettere nelle istruzioni.
  Future<CatalogoPerAssistente> leggiCatalogo() async {
    final db = await _dbHelper.database;
    final specie = await db.query('Specie', columns: ['nome'], orderBy: 'nome COLLATE NOCASE');
    final caratteristiche = await db.query(
      'Caratteristica',
      columns: ['specie_nome', 'nome'],
      orderBy: 'specie_nome COLLATE NOCASE, nome COLLATE NOCASE',
    );
    final ambienti = await db.query('Ambiente', columns: ['nome'], orderBy: 'nome COLLATE NOCASE');
    final valori = await db.rawQuery('''
      SELECT c.nome AS condizione, v.nome AS valore
      FROM Condizione c INNER JOIN ValoreCondizione v ON v.condizione_id = c.id
      ORDER BY c.ordine, c.id, v.ordine, v.id
    ''');
    return CatalogoPerAssistente(
      specie: {
        for (final s in specie)
          s['nome'] as String: [
            for (final c in caratteristiche)
              if (c['specie_nome'] == s['nome']) c['nome'] as String,
          ],
      },
      ambienti: [for (final a in ambienti) a['nome'] as String],
      condizioni: {
        for (final v in valori)
          v['condizione'] as String: [
            for (final w in valori)
              if (w['condizione'] == v['condizione']) w['valore'] as String,
          ],
      },
    );
  }

  /// Chiede all'AI il piano per la [domanda] e lo esegue. Prova i [modelli]
  /// in ordine: se uno ha finito le richieste, è sovraccarico o non esiste
  /// più, passa al successivo. Se la query non passa il controllo o SQLite la rifiuta,
  /// chiede all'AI di correggerla, una volta sola.
  ///
  /// Lancia [ErroreAi] (rete, chiave, limiti) o [RispostaNonValida].
  Future<RisultatoAssistente> chiedi(
    String domanda, {
    required ClienteAi ai,
    required List<String> modelli,
    required DateTime oggi,
  }) async {
    final istruzioni = istruzioniAssistente(await leggiCatalogo(), oggi: oggi);
    final messaggi = [MessaggioAi.utente(domanda.trim())];

    Future<PianoRisposta> pianifica() async {
      final testo = await _generaConRiserva(ai, modelli, istruzioni, messaggi);
      messaggi.add(MessaggioAi.ai(testo));
      return PianoRisposta.daJson(leggiJson(testo));
    }

    var piano = await pianifica();
    for (var tentativo = 0;; tentativo++) {
      final problema = problemaQuery(piano.sql);
      try {
        if (problema != null) throw RispostaNonValida(problema);
        return await esegui(domanda, piano);
      } on Exception catch (e) {
        // RispostaNonValida dal controllo o DatabaseException da SQLite
        if (tentativo >= 1 || (e is! RispostaNonValida && e is! DatabaseException)) rethrow;
        final errore = e is DatabaseException ? _messaggioSqlite(e) : '$e';
        messaggi.add(MessaggioAi.utente(richiestaCorrezione(piano.sql, errore)));
        piano = await pianifica();
      }
    }
  }

  /// Esegue il piano sul telefono, senza AI: è anche come si rilancia una
  /// richiesta salvata. Lancia [RispostaNonValida] se la query non passa il
  /// controllo, `DatabaseException` se SQLite la rifiuta.
  Future<RisultatoAssistente> esegui(String domanda, PianoRisposta piano) async {
    final problema = problemaQuery(piano.sql);
    if (problema != null) throw RispostaNonValida(problema);
    final righe = await _dbHelper.conLettura((db) => db.rawQuery(conLimite(piano.sql)));
    final troncato = righe.length > massimoRigheAssistente;
    return RisultatoAssistente(
      domanda: domanda,
      piano: piano,
      righe: [
        for (final r in troncato ? righe.take(massimoRigheAssistente) : righe) Map<String, Object?>.of(r),
      ],
      troncato: troncato,
    );
  }

  // ---------------------------------------------------------------------
  // Richieste salvate
  // ---------------------------------------------------------------------

  Future<List<RichiestaSalvata>> getRichieste() async {
    final db = await _dbHelper.database;
    final righe = await db.query('RichiestaSalvata', orderBy: 'id DESC');
    return [
      for (final r in righe)
        RichiestaSalvata(
          id: r['id'] as int,
          domanda: r['domanda'] as String,
          piano: PianoRisposta.daJson(jsonDecode(r['piano'] as String) as Map<String, Object?>),
          creata: DateTime.parse(r['creata'] as String),
        ),
    ];
  }

  Future<RichiestaSalvata> salvaRichiesta(String domanda, PianoRisposta piano, {required DateTime adesso}) async {
    final db = await _dbHelper.database;
    final id = await db.insert('RichiestaSalvata', {
      'domanda': domanda.trim(),
      'piano': jsonEncode(piano.inJson()),
      'creata': adesso.toIso8601String(),
    });
    return RichiestaSalvata(id: id, domanda: domanda.trim(), piano: piano, creata: adesso);
  }

  Future<void> eliminaRichiesta(int id) async {
    final db = await _dbHelper.database;
    await db.delete('RichiestaSalvata', where: 'id = ?', whereArgs: [id]);
  }

  Future<String> _generaConRiserva(
    ClienteAi ai,
    List<String> modelli,
    String istruzioni,
    List<MessaggioAi> messaggi,
  ) async {
    if (modelli.isEmpty) throw const ErroreAi(TipoErroreAi.modello);
    ErroreAi? ultimo;
    for (final modello in modelli) {
      try {
        return await ai.genera(modello: modello, istruzioni: istruzioni, messaggi: List.of(messaggi));
      } on ErroreAi catch (e) {
        const passaOltre = {TipoErroreAi.limite, TipoErroreAi.occupato, TipoErroreAi.modello};
        if (!passaOltre.contains(e.tipo)) rethrow;
        ultimo = e;
      }
    }
    throw ultimo!;
  }

  /// Il messaggio di SQLite (es. "no such column: x"). Parla solo della
  /// query, non dei dati: si può rimandare all'AI.
  static String _messaggioSqlite(DatabaseException e) {
    final testo = e.toString();
    return testo.length > 400 ? testo.substring(0, 400) : testo;
  }
}

/// L'oggetto JSON nella risposta dell'AI, anche se l'ha messo in un blocco
/// di codice o con del testo intorno.
Map<String, Object?> leggiJson(String testo) {
  final inizio = testo.indexOf('{');
  final fine = testo.lastIndexOf('}');
  if (inizio < 0 || fine <= inizio) throw const RispostaNonValida('La risposta dell\'AI non contiene un JSON.');
  try {
    final json = jsonDecode(testo.substring(inizio, fine + 1));
    if (json is Map<String, Object?>) return json;
  } on FormatException {
    // sotto
  }
  throw const RispostaNonValida('La risposta dell\'AI non è un JSON valido.');
}
