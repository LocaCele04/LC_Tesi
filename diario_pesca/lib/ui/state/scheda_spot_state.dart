import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/pescate/pescata.dart';
import 'pescate_state.dart';

/// Pescate fatte in uno spot, dalla più recente, per la scheda dello spot.
/// Le prende dall'elenco delle pescate già caricato, quindi si aggiorna da
/// sola dopo ogni salvataggio o eliminazione, senza un'altra query.
final pescateDelloSpotProvider = FutureProvider.autoDispose.family<List<Pescata>, String>(
  (ref, nome) async {
    final tutte = await ref.watch(elencoPescateProvider.future);
    return [for (final p in tutte) if (p.spotNome == nome) p];
  },
);

/// Riepilogo delle pescate in uno spot: quante, in quante giornate
/// diverse, l'ultima e le catture in tutto.
class RiepilogoSpot {
  const RiepilogoSpot({
    required this.pescate,
    required this.giornate,
    required this.ultima,
    required this.catture,
  });

  /// [pescate] dello spot e [totali] delle catture per id della pescata
  /// (le pescate senza catture non ci sono).
  factory RiepilogoSpot.da(List<Pescata> pescate, Map<int, int> totali) {
    final giorni = {for (final p in pescate) DateTime(p.data.year, p.data.month, p.data.day)};
    DateTime? ultima;
    for (final g in giorni) {
      if (ultima == null || g.isAfter(ultima)) ultima = g;
    }
    return RiepilogoSpot(
      pescate: pescate.length,
      giornate: giorni.length,
      ultima: ultima,
      catture: pescate.fold(0, (somma, p) => somma + (totali[p.id] ?? 0)),
    );
  }

  final int pescate;

  /// Giornate diverse: due tratti lo stesso giorno (alba e sera) sono due
  /// pescate ma una giornata.
  final int giornate;

  /// Giorno dell'ultima pescata; `null` se non ci hai mai pescato.
  final DateTime? ultima;
  final int catture;
}
