import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import '../../models/assistente/richiesta_salvata.dart';
import '../../models/assistente/risposta_assistente.dart';
import '../../services/assistente/assistente_service.dart';
import '../../services/assistente/cliente_ai.dart';
import '../../services/assistente/custode_chiave.dart';
import 'dipendenze.dart';
import 'memoria_ui.dart';

// Stato dell'assistente del diario ([REQ-FUN-22]): la chiave, i modelli,
// la domanda in corso con la sua risposta e le richieste salvate.

/// Modelli proposti all'inizio: il principale scrive le query migliori ma
/// ha poche richieste al giorno nel piano gratuito; quello di riserva ne ha
/// molte di più e si usa quando il principale ha finito le sue.
const modelloPrincipaleIniziale = 'gemini-4-hydrogen';
const modelloRiservaIniziale = 'gemini-3.5-flash-lite';

/// Dove si tiene la chiave. Nei test si sostituisce con [CustodeChiaveInRam].
final custodeChiaveProvider = Provider<CustodeChiave>((ref) => CustodeChiaveSicuro());

/// La chiave salvata; `null` se non c'è.
final chiaveAssistenteProvider = FutureProvider<String?>((ref) => ref.watch(custodeChiaveProvider).leggi());

/// Costruisce il cliente dell'AI con una chiave. Nei test si sostituisce
/// con uno finto, che non va in rete.
final clienteAiProvider = Provider<ClienteAi Function(String chiave)>(
  (ref) => (chiave) => ClienteGemini(chiave: chiave),
);

final assistenteServiceProvider = Provider<AssistenteService>(
  (ref) => AssistenteService(dbHelper: ref.watch(databaseHelperProvider)),
);

/// Modello principale e di riserva, ricordati tra un avvio e l'altro.
final modelliAssistenteProvider = NotifierProvider<ModelliAssistenteNotifier, ({String principale, String riserva})>(
  ModelliAssistenteNotifier.new,
);

class ModelliAssistenteNotifier extends Notifier<({String principale, String riserva})> {
  @override
  ({String principale, String riserva}) build() {
    final memoria = ref.read(memoriaUiProvider);
    final principale = memoria.leggi(ChiaviMemoria.modelloAssistente);
    final riserva = memoria.leggi(ChiaviMemoria.modelloRiservaAssistente);
    return (
      principale: principale is String && principale.isNotEmpty ? principale : modelloPrincipaleIniziale,
      riserva: riserva is String && riserva.isNotEmpty ? riserva : modelloRiservaIniziale,
    );
  }

  void imposta({String? principale, String? riserva}) {
    state = (principale: principale ?? state.principale, riserva: riserva ?? state.riserva);
    final memoria = ref.read(memoriaUiProvider);
    memoria.scrivi(ChiaviMemoria.modelloAssistente, state.principale);
    memoria.scrivi(ChiaviMemoria.modelloRiservaAssistente, state.riserva);
  }
}

/// Le richieste salvate, dalla più recente.
final richiesteSalvateProvider = FutureProvider.autoDispose<List<RichiestaSalvata>>(
  (ref) => ref.watch(assistenteServiceProvider).getRichieste(),
);

/// La risposta mostrata e se è già tra le salvate.
class StatoAssistente {
  final AsyncValue<RisultatoAssistente?> risposta;
  final bool salvata;

  const StatoAssistente({this.risposta = const AsyncData(null), this.salvata = false});
}

final assistenteProvider = NotifierProvider.autoDispose<AssistenteNotifier, StatoAssistente>(AssistenteNotifier.new);

class AssistenteNotifier extends Notifier<StatoAssistente> {
  @override
  StatoAssistente build() => const StatoAssistente();

  /// Chiede all'AI (con il modello principale e poi quello di riserva).
  Future<void> chiedi(String domanda) async {
    if (domanda.trim().isEmpty || state.risposta.isLoading) return;
    state = const StatoAssistente(risposta: AsyncLoading());
    final chiave = await ref.read(chiaveAssistenteProvider.future);
    if (chiave == null || chiave.isEmpty) {
      state = StatoAssistente(risposta: AsyncError(const ErroreAi(TipoErroreAi.chiave), StackTrace.current));
      return;
    }
    final ai = ref.read(clienteAiProvider)(chiave);
    final modelli = ref.read(modelliAssistenteProvider);
    final risposta = await AsyncValue.guard(
      () => ref.read(assistenteServiceProvider).chiedi(
            domanda,
            ai: ai,
            modelli: {modelli.principale, modelli.riserva}.toList(),
            oggi: ref.read(orologioProvider)(),
          ),
    );
    ai.chiudi();
    if (ref.mounted) state = StatoAssistente(risposta: risposta);
  }

  /// Rilancia una richiesta salvata, solo sul telefono.
  Future<void> rilancia(RichiestaSalvata richiesta) async {
    state = const StatoAssistente(risposta: AsyncLoading(), salvata: true);
    final risposta = await AsyncValue.guard(
      () => ref.read(assistenteServiceProvider).esegui(richiesta.domanda, richiesta.piano),
    );
    if (ref.mounted) state = StatoAssistente(risposta: risposta, salvata: true);
  }

  /// Salva la risposta mostrata tra le richieste salvate.
  Future<void> salva() async {
    final risultato = state.risposta.value;
    if (risultato == null || state.salvata) return;
    await ref
        .read(assistenteServiceProvider)
        .salvaRichiesta(risultato.domanda, risultato.piano, adesso: ref.read(orologioProvider)());
    ref.invalidate(richiesteSalvateProvider);
    if (ref.mounted) state = StatoAssistente(risposta: state.risposta, salvata: true);
  }

  Future<void> elimina(RichiestaSalvata richiesta) async {
    await ref.read(assistenteServiceProvider).eliminaRichiesta(richiesta.id!);
    ref.invalidate(richiesteSalvateProvider);
  }

  void pulisci() => state = const StatoAssistente();
}

/// Spiegazione di un errore per la persona.
String messaggioErroreAssistente(Object errore) => switch (errore) {
      ErroreAi e => e.messaggio,
      RispostaNonValida e when e.dallAssistente => e.messaggio,
      RispostaNonValida e => 'Non sono riuscito a scrivere una query valida (${e.messaggio}). Prova a riformulare la domanda.',
      DatabaseException _ => 'La query scritta dall\'AI non funziona sul tuo diario. Prova a riformulare la domanda.',
      _ => 'Qualcosa non ha funzionato: $errore',
    };
