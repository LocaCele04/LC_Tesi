// Controllo delle query scritte dall'AI prima di eseguirle (REQ-FUN-22).
// È la prima difesa; la seconda è che l'assistente legge il database da
// una connessione in sola lettura.

/// Righe al massimo mostrate per una risposta.
const int massimoRigheAssistente = 500;

// REPLACE non c'è: è anche una funzione delle stringhe, e un REPLACE INTO
// non comincia con SELECT o WITH. INSERT, UPDATE e DELETE servono perché
// in SQLite possono seguire un WITH.
const _paroleVietate = {
  'insert', 'update', 'delete', 'drop', 'alter', 'create', 'attach', 'detach', //
  'pragma', 'vacuum', 'reindex', 'begin', 'commit', 'rollback', 'savepoint',
};

/// Il problema della query, o `null` se si può eseguire: una sola
/// istruzione, che comincia con `SELECT` o `WITH`, senza commenti e senza
/// parole che modificano il database (fuori dalle stringhe).
String? problemaQuery(String sql) {
  final testo = senzaPuntoEVirgolaFinale(sql);
  if (testo.isEmpty) return 'La query è vuota.';
  final codice = _senzaStringhe(testo);
  if (codice == null) return 'Una stringa della query non è chiusa.';
  if (codice.contains('--') || codice.contains('/*')) return 'La query contiene commenti.';
  if (codice.contains(';')) return 'La query contiene più di un\'istruzione.';
  final parole = RegExp(r'[A-Za-z_]+').allMatches(codice).map((m) => m.group(0)!.toLowerCase()).toList();
  if (parole.isEmpty || (parole.first != 'select' && parole.first != 'with')) {
    return 'La query deve cominciare con SELECT o WITH.';
  }
  final vietata = parole.where(_paroleVietate.contains);
  if (vietata.isNotEmpty) return 'La query contiene un comando non ammesso: ${vietata.first.toUpperCase()}.';
  return null;
}

/// La query senza spazi ai lati e senza il punto e virgola finale.
String senzaPuntoEVirgolaFinale(String sql) {
  var testo = sql.trim();
  while (testo.endsWith(';')) {
    testo = testo.substring(0, testo.length - 1).trimRight();
  }
  return testo;
}

/// La query con un limite: una riga in più del [massimo], per sapere se il
/// risultato è stato tagliato.
String conLimite(String sql, {int massimo = massimoRigheAssistente}) =>
    'SELECT * FROM (${senzaPuntoEVirgolaFinale(sql)}) LIMIT ${massimo + 1}';

/// Il testo con il contenuto delle stringhe ('...' e "...") tolto, perché
/// una parola come 'Delete' dentro un nome non è un comando. `null` se una
/// stringa resta aperta.
String? _senzaStringhe(String sql) {
  final risultato = StringBuffer();
  String? apertura;
  for (var i = 0; i < sql.length; i++) {
    final c = sql[i];
    if (apertura == null) {
      if (c == "'" || c == '"') {
        apertura = c;
        risultato.write(' ');
      } else {
        risultato.write(c);
      }
    } else if (c == apertura) {
      // Due apici di fila sono un apice dentro la stringa
      if (i + 1 < sql.length && sql[i + 1] == apertura) {
        i++;
      } else {
        apertura = null;
        risultato.write(' ');
      }
    }
  }
  return apertura == null ? risultato.toString() : null;
}
