// Assistente del diario ([REQ-FUN-22]): cosa risponde l'AI e cosa vede
// l'utente. L'AI non vede mai i dati: restituisce un [PianoRisposta] (la
// query e come mostrarne il risultato), la query gira sul telefono e la
// frase si compila qui, con i valori veri.

/// Come mostrare il risultato.
enum TipoRisposta {
  /// Una riga sola: la frase con i numeri.
  numero,

  /// Etichetta e numero, dal più grande: la frase parla del primo, sotto le
  /// barre.
  classifica,

  /// Periodo e numero, in ordine di tempo: sotto un grafico.
  andamento,

  /// Qualsiasi altro risultato: la frase dice quante righe, sotto la tabella.
  tabella,
}

/// Il piano dell'AI per rispondere a una domanda.
class PianoRisposta {
  /// Query SQLite di sola lettura (una `SELECT`, anche con `WITH`).
  final String sql;
  final TipoRisposta tipo;

  /// Frase in italiano con segnaposto da riempire con il risultato (vedi
  /// [compilaFrase]).
  final String frase;

  /// Come l'AI ha scelto e contato i dati, in italiano semplice, per chi
  /// non conosce i database. Vuota nei piani salvati prima che ci fosse.
  final String spiegazione;

  /// Colonne del risultato (nome → etichetta in italiano), nell'ordine.
  final Map<String, String> colonne;

  const PianoRisposta({
    required this.sql,
    required this.tipo,
    required this.frase,
    this.spiegazione = '',
    this.colonne = const {},
  });

  /// Dal JSON dell'AI. Lancia [RispostaNonValida] se manca qualcosa o se
  /// l'AI dice che non si può rispondere (`{"errore": "..."}`).
  factory PianoRisposta.daJson(Map<String, Object?> json) {
    final errore = json['errore'];
    if (errore is String && errore.trim().isNotEmpty) throw RispostaNonValida(errore.trim(), dallAssistente: true);
    final sql = json['sql'];
    final tipo = json['tipo'];
    final frase = json['frase'];
    if (sql is! String || sql.trim().isEmpty) throw const RispostaNonValida('Manca la query.');
    final tipoValido = TipoRisposta.values.where((t) => t.name == tipo);
    if (tipoValido.isEmpty) throw RispostaNonValida('Tipo di risposta sconosciuto: $tipo.');
    final colonne = json['colonne'];
    final spiegazione = json['spiegazione'];
    return PianoRisposta(
      sql: sql.trim(),
      tipo: tipoValido.single,
      frase: frase is String ? frase.trim() : '',
      spiegazione: spiegazione is String ? spiegazione.trim() : '',
      colonne: colonne is Map ? {for (final e in colonne.entries) '${e.key}': '${e.value}'} : const {},
    );
  }

  Map<String, Object?> inJson() =>
      {'sql': sql, 'tipo': tipo.name, 'frase': frase, 'spiegazione': spiegazione, 'colonne': colonne};

  /// Etichetta di una colonna: quella data dall'AI o il nome stesso.
  String etichetta(String colonna) => colonne[colonna] ?? colonna;
}

/// L'AI ha risposto qualcosa che non si può usare, o ha detto che la
/// domanda non riguarda il diario ([dallAssistente]).
class RispostaNonValida implements Exception {
  final String messaggio;
  final bool dallAssistente;

  const RispostaNonValida(this.messaggio, {this.dallAssistente = false});

  @override
  String toString() => messaggio;
}

/// Il risultato da mostrare: il piano, le righe (al massimo il limite) e la
/// frase compilata.
class RisultatoAssistente {
  final String domanda;
  final PianoRisposta piano;
  final List<Map<String, Object?>> righe;

  /// Le righe erano più del limite: se ne mostrano solo le prime.
  final bool troncato;

  const RisultatoAssistente({required this.domanda, required this.piano, required this.righe, this.troncato = false});

  String get frase => compilaFrase(piano.frase, righe);

  /// Colonne del risultato: quelle della prima riga, o quelle del piano se
  /// non ci sono righe.
  List<String> get colonne => righe.isEmpty ? piano.colonne.keys.toList() : righe.first.keys.toList();
}

/// Riempie i segnaposto di [frase] con il risultato:
///
/// * `{colonna}`: il valore nella **prima** riga;
/// * `{righe}`: il numero di righe;
/// * `{totale:colonna}`: la somma della colonna su tutte le righe.
///
/// Senza righe i valori sono vuoti: in quel caso conviene dire "nessun
/// risultato", e lo fa chi mostra la risposta. Un segnaposto sconosciuto
/// resta com'è, così l'errore si vede.
String compilaFrase(String frase, List<Map<String, Object?>> righe) {
  final prima = righe.isEmpty ? const <String, Object?>{} : righe.first;
  return frase.replaceAllMapped(RegExp(r'\{([^{}]+)\}'), (m) {
    final segnaposto = m.group(1)!.trim();
    if (segnaposto == 'righe') return '${righe.length}';
    if (segnaposto.startsWith('totale:')) {
      final colonna = segnaposto.substring('totale:'.length).trim();
      if (righe.isNotEmpty && !righe.first.containsKey(colonna)) return m.group(0)!;
      num somma = 0;
      for (final r in righe) {
        final v = r[colonna];
        if (v is num) somma += v;
      }
      return formattaValore(somma);
    }
    if (righe.isNotEmpty && !prima.containsKey(segnaposto)) return m.group(0)!;
    return formattaValore(prima[segnaposto]);
  });
}

/// Un valore del risultato in italiano: interi così come sono, decimali
/// con la virgola (due cifre sotto 1, una da 1 in su, come le medie delle
/// statistiche), `null` come trattino.
String formattaValore(Object? valore) {
  if (valore == null) return '–';
  if (valore is int) return '$valore';
  if (valore is double) {
    if (valore == valore.roundToDouble() && valore.abs() < 1e15) return '${valore.round()}';
    final testo = valore.toStringAsFixed(valore.abs() < 1 ? 2 : 1);
    return testo.replaceFirst(RegExp(r'\.?0+$'), '').replaceAll('.', ',');
  }
  return '$valore';
}
