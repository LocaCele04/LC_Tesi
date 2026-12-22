import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

// Collegamento all'AI dell'assistente (REQ-FUN-22). L'interfaccia
// [ClienteAi] tiene l'assistente indipendente dal servizio: oggi Gemini
// di Google ([ClienteGemini]), domani un altro, senza cambiare il resto.
// Nei test si usa una versione finta.

/// Un messaggio della conversazione con l'AI: della persona (domanda,
/// richiesta di correzione) o dell'AI (la sua risposta precedente).
class MessaggioAi {
  final bool dellUtente;
  final String testo;

  const MessaggioAi.utente(this.testo) : dellUtente = true;
  const MessaggioAi.ai(this.testo) : dellUtente = false;
}

/// Un modello che la chiave può usare.
class ModelloAi {
  /// Nome tecnico, es. `gemini-4-hydrogen`.
  final String nome;

  /// Nome commerciale, es. "Gemini 4 Hydrogen".
  final String nomeVisibile;

  const ModelloAi(this.nome, this.nomeVisibile);
}

enum TipoErroreAi {
  /// Chiave mancante, sbagliata o revocata.
  chiave,

  /// Limite di richieste raggiunto (al minuto o al giorno).
  limite,

  /// Il modello non esiste più o la chiave non può usarlo.
  modello,

  /// Il modello è sovraccarico per tutti (succede ai modelli gratuiti nelle
  /// ore di punta): passa da solo.
  occupato,

  /// Niente connessione.
  rete,

  altro,
}

class ErroreAi implements Exception {
  final TipoErroreAi tipo;
  final String dettaglio;

  const ErroreAi(this.tipo, [this.dettaglio = '']);

  /// Spiegazione per la persona.
  String get messaggio => switch (tipo) {
        TipoErroreAi.chiave => 'La chiave non è valida: controllala nelle impostazioni dell\'assistente.',
        TipoErroreAi.limite =>
          'Hai raggiunto il limite di richieste del piano gratuito. Riprova tra un minuto o domani; '
              'le richieste salvate funzionano comunque.',
        TipoErroreAi.modello => 'Il modello scelto non è disponibile: scegline un altro nelle impostazioni.',
        TipoErroreAi.occupato =>
          'Gemini è sovraccarico in questo momento, per tutti gli utenti: riprova tra qualche minuto. '
              'Le richieste salvate funzionano comunque.',
        TipoErroreAi.rete => 'Nessuna connessione: per le domande nuove serve internet. Le richieste salvate funzionano anche offline.',
        TipoErroreAi.altro => 'Il servizio dell\'AI ha risposto con un errore${dettaglio.isEmpty ? '' : ': $dettaglio'}.',
      };

  @override
  String toString() => 'ErroreAi($tipo, $dettaglio)';
}

abstract interface class ClienteAi {
  /// Risposta del [modello] alla conversazione, con le [istruzioni] di
  /// sistema. Lancia [ErroreAi].
  Future<String> genera({
    required String modello,
    required String istruzioni,
    required List<MessaggioAi> messaggi,
  });

  /// I modelli di testo che la chiave può usare. Lancia [ErroreAi].
  Future<List<ModelloAi>> modelli();

  /// Libera la connessione. Da chiamare quando il cliente non serve più.
  void chiudi();
}

/// Gemini di Google, con la chiave della persona (da Google AI Studio).
/// Ogni [genera] è una richiesta che conta nei limiti del piano; [modelli]
/// no.
class ClienteGemini implements ClienteAi {
  ClienteGemini({required String chiave, http.Client? client})
      : _chiave = chiave,
        _client = client ?? http.Client();

  static const _host = 'generativelanguage.googleapis.com';

  final String _chiave;
  final http.Client _client;

  Map<String, String> get _intestazioni => {'x-goog-api-key': _chiave, 'Content-Type': 'application/json'};

  @override
  Future<String> genera({
    required String modello,
    required String istruzioni,
    required List<MessaggioAi> messaggi,
  }) async {
    final corpo = await _richiesta(
      () => _client.post(
        Uri.https(_host, '/v1beta/models/$modello:generateContent'),
        headers: _intestazioni,
        body: jsonEncode({
          'systemInstruction': {
            'parts': [
              {'text': istruzioni},
            ],
          },
          'contents': [
            for (final m in messaggi)
              {
                'role': m.dellUtente ? 'user' : 'model',
                'parts': [
                  {'text': m.testo},
                ],
              },
          ],
          'generationConfig': {'responseMimeType': 'application/json', 'temperature': 0.1},
        }),
      ),
    );
    final candidati = corpo['candidates'];
    if (candidati is! List || candidati.isEmpty) {
      throw const ErroreAi(TipoErroreAi.altro, 'nessuna risposta');
    }
    final parti = (candidati.first as Map)['content']?['parts'];
    if (parti is! List) throw const ErroreAi(TipoErroreAi.altro, 'risposta vuota');
    // Le parti di "ragionamento" (thought) non sono la risposta
    final testo = [
      for (final p in parti)
        if (p is Map && p['thought'] != true && p['text'] is String) p['text'] as String,
    ].join();
    if (testo.trim().isEmpty) throw const ErroreAi(TipoErroreAi.altro, 'risposta vuota');
    return testo;
  }

  @override
  Future<List<ModelloAi>> modelli() async {
    final corpo = await _richiesta(
      () => _client.get(Uri.https(_host, '/v1beta/models', {'pageSize': '1000'}), headers: _intestazioni),
    );
    final elenco = corpo['models'];
    if (elenco is! List) return const [];
    return [
      for (final m in elenco)
        if (m is Map &&
            m['name'] is String &&
            (m['supportedGenerationMethods'] as List?)?.contains('generateContent') == true)
          ModelloAi(
            (m['name'] as String).replaceFirst('models/', ''),
            m['displayName'] is String ? m['displayName'] as String : (m['name'] as String),
          ),
    ];
  }

  @override
  void chiudi() => _client.close();

  Future<Map<String, Object?>> _richiesta(Future<http.Response> Function() invia) async {
    final http.Response risposta;
    try {
      risposta = await invia();
    } on SocketException {
      throw const ErroreAi(TipoErroreAi.rete);
    } on http.ClientException catch (e) {
      throw ErroreAi(TipoErroreAi.rete, e.message);
    }
    Object? corpo;
    try {
      corpo = jsonDecode(utf8.decode(risposta.bodyBytes));
    } on FormatException {
      corpo = null;
    }
    if (risposta.statusCode == 200 && corpo is Map<String, Object?>) return corpo;
    throw erroreDaRisposta(risposta.statusCode, corpo);
  }
}

/// L'errore corrispondente a una risposta di errore di Gemini.
ErroreAi erroreDaRisposta(int codice, Object? corpo) {
  final errore = corpo is Map ? corpo['error'] : null;
  final messaggio = errore is Map && errore['message'] is String ? errore['message'] as String : '';
  final stato = errore is Map && errore['status'] is String ? errore['status'] as String : '';
  final chiaveSbagliata = messaggio.toLowerCase().contains('api key') || '$errore'.contains('API_KEY_INVALID');
  if (codice == 429 || stato == 'RESOURCE_EXHAUSTED') return ErroreAi(TipoErroreAi.limite, messaggio);
  if (codice == 401 || codice == 403 || (codice == 400 && chiaveSbagliata)) {
    return ErroreAi(TipoErroreAi.chiave, messaggio);
  }
  if (codice == 404) return ErroreAi(TipoErroreAi.modello, messaggio);
  if (codice == 503 || stato == 'UNAVAILABLE') return ErroreAi(TipoErroreAi.occupato, messaggio);
  return ErroreAi(TipoErroreAi.altro, messaggio.isEmpty ? 'HTTP $codice' : messaggio);
}
