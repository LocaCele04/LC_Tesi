import 'risposta_assistente.dart';

/// Una domanda all'assistente salvata con la sua query ([REQ-FUN-22]):
/// rilanciarla non passa dall'AI, gira solo sul telefono, anche offline, e
/// tiene conto delle pescate registrate dopo.
class RichiestaSalvata {
  final int? id;
  final String domanda;
  final PianoRisposta piano;
  final DateTime creata;

  const RichiestaSalvata({this.id, required this.domanda, required this.piano, required this.creata});
}
