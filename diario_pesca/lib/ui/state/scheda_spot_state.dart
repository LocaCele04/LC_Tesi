import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/pescate/pescata.dart';
import '../../models/territorio/altitudine_spot.dart';
import 'dipendenze.dart';
import 'pescate_state.dart';
import 'spot_state.dart';

/// Altitudine dello spot ([REQ-FUN-23]): quella salvata o, la prima volta,
/// calcolata dal modello del terreno (serve internet). `null` se lo spot non
/// ha punti. Segue lo spot: dopo una modifica dei punti si ricalcola.
final altitudineSpotProvider = FutureProvider.autoDispose.family<AltitudineSpot?, String>(
  (ref, nome) async {
    await ref.watch(dettaglioSpotProvider(nome).future);
    return ref.watch(altitudineServiceProvider).altitudineDi(nome);
  },
);

/// Altitudine già calcolata dello spot, senza calcolarla: per il pannello
/// della mappa, che non deve chiedere niente in rete. `null` finché non si
/// apre la scheda dello spot la prima volta.
final altitudineSalvataProvider = FutureProvider.autoDispose.family<AltitudineSpot?, String>(
  (ref, nome) => ref.watch(territorioRepositoryProvider).getAltitudine(nome),
);

/// Pescate fatte in uno spot, dalla più recente, per la scheda dello spot.
/// Le prende dall'elenco delle pescate già caricato, quindi si aggiorna da
/// sola dopo ogni salvataggio o eliminazione, senza un'altra query.
final pescateDelloSpotProvider = FutureProvider.autoDispose.family<List<Pescata>, String>(
  (ref, nome) async {
    final tutte = await ref.watch(elencoPescateProvider.future);
    return [for (final p in tutte) if (p.spotNome == nome) p];
  },
);

/// Riepilogo di un gruppo di pescate (quelle di uno spot o quelle con
/// un'esca): quante, in quante giornate diverse, l'ultima e le catture in
/// tutto.
class RiepilogoPescate {
  const RiepilogoPescate({
    required this.pescate,
    required this.giornate,
    required this.ultima,
    required this.catture,
  });

  /// [pescate] del gruppo e [totali] delle catture per id della pescata
  /// (le pescate senza catture non ci sono).
  factory RiepilogoPescate.da(List<Pescata> pescate, Map<int, int> totali) {
    final giorni = {for (final p in pescate) DateTime(p.data.year, p.data.month, p.data.day)};
    DateTime? ultima;
    for (final g in giorni) {
      if (ultima == null || g.isAfter(ultima)) ultima = g;
    }
    return RiepilogoPescate(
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

/// Pescate in cui è stata usata un'esca (per id), dalla più recente, per la
/// scheda dell'esca. Come per lo spot, le pescate vengono dall'elenco già
/// caricato; dal database si leggono solo gli id dei legami con l'esca.
final pescateConEscaProvider = FutureProvider.autoDispose.family<List<Pescata>, int>(
  (ref, escaId) async {
    final tutte = await ref.watch(elencoPescateProvider.future);
    final ids = await ref.watch(pescateRepositoryProvider).getIdPescateConEsca(escaId);
    return [for (final p in tutte) if (ids.contains(p.id)) p];
  },
);
