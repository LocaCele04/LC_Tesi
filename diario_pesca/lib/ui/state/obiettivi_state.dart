import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/obiettivi/obiettivo.dart';
import '../../models/obiettivi/progresso_obiettivo.dart';
import '../../repositories/obiettivi_repository.dart';
import '../../services/statistiche_service.dart';
import 'catalogo_state.dart';
import 'dipendenze.dart';
import 'pescate_state.dart';

// Obiettivi annuali ([REQ-FUN-11]): quelli di un anno con le catture già
// fatte, gli anni da scegliere, il salvataggio e il controllo degli
// obiettivi appena raggiunti dopo aver salvato una pescata.

/// Obiettivi dell'anno indicato con le catture fatte, in ordine di specie.
/// Dipende dall'elenco delle pescate, quindi si aggiorna dopo ogni
/// salvataggio o eliminazione di una pescata.
final obiettiviAnnoProvider = FutureProvider.autoDispose.family<List<ProgressoObiettivo>, int>((ref, anno) async {
  await ref.watch(elencoPescateProvider.future);
  return leggiProgressi(
    ref.watch(obiettiviRepositoryProvider),
    ref.watch(statisticheServiceProvider),
    anno: anno,
  );
});

/// Anni da scegliere negli obiettivi (vedi [anniObiettivi]).
final anniObiettiviProvider = FutureProvider.autoDispose<List<int>>((ref) async {
  await ref.watch(elencoPescateProvider.future);
  final annoInCorso = ref.watch(orologioProvider)().year;
  final conPescate = await ref.watch(statisticheServiceProvider).getAnniConPescate();
  final obiettivi = await ref.watch(obiettiviRepositoryProvider).getObiettivi();
  return anniObiettivi(
    annoInCorso: annoInCorso,
    conPescate: conPescate,
    conObiettivi: [for (final o in obiettivi) o.anno],
  );
});

/// Anno mostrato negli obiettivi: all'inizio quello in corso. Resta finché
/// l'app è aperta.
final annoObiettiviProvider = NotifierProvider<AnnoObiettiviNotifier, int>(AnnoObiettiviNotifier.new);

class AnnoObiettiviNotifier extends Notifier<int> {
  @override
  int build() => ref.read(orologioProvider)().year;

  void scegli(int anno) => state = anno;
}

/// Gli anni da scegliere, dal più recente: quello in corso e il prossimo
/// (per prepararne gli obiettivi), più quelli con pescate o con obiettivi.
List<int> anniObiettivi({
  required int annoInCorso,
  Iterable<int> conPescate = const [],
  Iterable<int> conObiettivi = const [],
}) =>
    {annoInCorso + 1, annoInCorso, ...conPescate, ...conObiettivi}.toList()..sort((a, b) => b - a);

/// Nome di un obiettivo: la specie, con la caratteristica se c'è
/// ("Trota · Marmorata").
String nomeObiettivo(Obiettivo obiettivo) => obiettivo.caratteristica == null
    ? obiettivo.specieNome
    : '${obiettivo.specieNome} · ${obiettivo.caratteristica!.nome}';

/// Ordine degli obiettivi: anno dal più recente, poi specie; per la stessa
/// specie prima quello sull'intera specie, poi le caratteristiche in ordine
/// alfabetico.
int confrontaObiettivi(Obiettivo a, Obiettivo b) {
  final perAnno = b.anno.compareTo(a.anno);
  if (perAnno != 0) return perAnno;
  final perSpecie = a.specieNome.toLowerCase().compareTo(b.specieNome.toLowerCase());
  if (perSpecie != 0) return perSpecie;
  final ca = a.caratteristica, cb = b.caratteristica;
  if (ca == null || cb == null) return ca == null ? (cb == null ? 0 : -1) : 1;
  return ca.nome.toLowerCase().compareTo(cb.nome.toLowerCase());
}

/// Obiettivi dell'[anno] (o di tutti gli anni se `null`) con le catture
/// fatte, nell'ordine di [confrontaObiettivi].
Future<List<ProgressoObiettivo>> leggiProgressi(
  ObiettiviRepository obiettivi,
  StatisticheService statistiche, {
  int? anno,
}) async {
  final elenco = await obiettivi.getObiettivi(anno: anno);
  final catture = await statistiche.getCatturePerObiettivo(anno: anno);
  return [
    for (final o in elenco) ProgressoObiettivo(obiettivo: o, catture: catture[o.id] ?? 0),
  ]..sort((a, b) => confrontaObiettivi(a.obiettivo, b.obiettivo));
}

/// Problemi che impediscono di salvare [obiettivo], dati gli [altri]
/// obiettivi già salvati del suo anno: una quantità di almeno 1 e un solo
/// obiettivo per specie (o per caratteristica) nello stesso anno.
List<String> problemiObiettivo(Obiettivo obiettivo, List<Obiettivo> altri) {
  final caratteristica = obiettivo.caratteristica;
  final doppione = altri.any((o) {
    if (o.id != null && o.id == obiettivo.id) return false;
    if (o.anno != obiettivo.anno || o.specieNome != obiettivo.specieNome) return false;
    final suo = o.caratteristica;
    if (caratteristica == null || suo == null) return caratteristica == null && suo == null;
    // Una caratteristica scritta ora (senza id) con il nome di una che
    // esiste già è quella: il repository la riusa.
    return caratteristica.id != null
        ? caratteristica.id == suo.id
        : caratteristica.nome.trim().toLowerCase() == suo.nome.trim().toLowerCase();
  });
  return [
    if (obiettivo.quantita < 1) 'Indica quante catture vuoi fare: almeno 1.',
    if (doppione) 'C\'è già un obiettivo per ${nomeObiettivo(obiettivo)} nel ${obiettivo.anno}: modifica quello.',
  ];
}

/// Salva l'obiettivo e fa rileggere ciò che lo mostra. Una caratteristica
/// nuova entra nel catalogo della specie.
Future<Obiettivo> salvaObiettivo(WidgetRef ref, Obiettivo obiettivo) async {
  final salvato = await ref.read(obiettiviRepositoryProvider).salvaObiettivo(obiettivo);
  ref
    ..invalidate(obiettiviAnnoProvider)
    ..invalidate(anniObiettiviProvider)
    ..invalidate(caratteristicheProvider(obiettivo.specieNome));
  return salvato;
}

Future<void> eliminaObiettivo(WidgetRef ref, int id) async {
  await ref.read(obiettiviRepositoryProvider).eliminaObiettivo(id);
  ref
    ..invalidate(obiettiviAnnoProvider)
    ..invalidate(anniObiettiviProvider);
}

/// Id degli obiettivi già raggiunti, di tutti gli anni: si leggono prima di
/// salvare una pescata, per riconoscere dopo quelli raggiunti con lei.
/// `null` se la lettura non riesce: l'avviso è un di più e non deve mai
/// bloccare il salvataggio.
Future<Set<int>?> obiettiviRaggiunti(ObiettiviRepository obiettivi, StatisticheService statistiche) async {
  try {
    return {
      for (final p in await leggiProgressi(obiettivi, statistiche))
        if (p.raggiunto) p.obiettivo.id!,
    };
  } catch (_) {
    return null;
  }
}

/// Obiettivi raggiunti adesso che non lo erano in [prima] (vedi
/// [obiettiviRaggiunti]). Vuoto se [prima] è `null` o la lettura non
/// riesce. Una pescata modificata che toglie catture non dà avvisi.
Future<List<ProgressoObiettivo>> obiettiviAppenaRaggiunti(
  ObiettiviRepository obiettivi,
  StatisticheService statistiche,
  Set<int>? prima,
) async {
  if (prima == null) return const [];
  try {
    return [
      for (final p in await leggiProgressi(obiettivi, statistiche))
        if (p.raggiunto && !prima.contains(p.obiettivo.id)) p,
    ];
  } catch (_) {
    return const [];
  }
}

/// Testo dell'avviso dopo il salvataggio di una pescata che ha fatto
/// raggiungere degli obiettivi, es. "Obiettivo raggiunto: Trota fario,
/// 50 nel 2026".
String messaggioObiettiviRaggiunti(List<ProgressoObiettivo> raggiunti) {
  String uno(ProgressoObiettivo p) => '${nomeObiettivo(p.obiettivo)}, ${p.obiettivo.quantita} nel ${p.obiettivo.anno}';
  return raggiunti.length == 1
      ? 'Obiettivo raggiunto: ${uno(raggiunti.single)}'
      : 'Obiettivi raggiunti: ${raggiunti.map(uno).join('; ')}';
}
