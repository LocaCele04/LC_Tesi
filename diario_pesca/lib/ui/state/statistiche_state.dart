import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/statistiche/filtro_statistiche.dart';
import '../../models/statistiche/risultati_statistiche.dart';
import 'dipendenze.dart';
import 'memoria_ui.dart';
import 'pescate_state.dart';

/// Filtro della schermata Statistiche. All'apertura dell'app è tutto lo
/// storico; resta quello scelto finché l'app è aperta, anche passando ad
/// altre sezioni.
final filtroStatisticheProvider = NotifierProvider<FiltroStatisticheNotifier, FiltroStatistiche>(
  FiltroStatisticheNotifier.new,
);

class FiltroStatisticheNotifier extends Notifier<FiltroStatistiche> {
  @override
  FiltroStatistiche build() => FiltroStatistiche.tuttoLoStorico;

  /// [anno] o `null` per tutto lo storico.
  void scegliAnno(int? anno) => state = anno == null ? state.copyWith(senzaAnno: true) : state.copyWith(anno: anno);

  /// [ambiente] o `null` per tutti.
  void scegliAmbiente(String? ambiente) =>
      state = ambiente == null ? state.copyWith(senzaAmbiente: true) : state.copyWith(ambiente: ambiente);

  /// [categoria] o `null` per tutte.
  void scegliCategoria(String? categoria) =>
      state = categoria == null ? state.copyWith(senzaCategoria: true) : state.copyWith(categoria: categoria);

  /// Le specie scelte (vuoto per tutte). Le caratteristiche restano solo se
  /// la specie è ancora quella, da sola.
  void scegliSpecie(Set<String> specie) {
    final resta = specie.length == 1 && state.specie.length == 1 && specie.first == state.specie.first;
    state = state.copyWith(
      specie: Set.unmodifiable(specie),
      caratteristiche: resta ? state.caratteristiche : const {},
    );
  }

  /// Le caratteristiche scelte della specie (id); vuoto per tutte le
  /// catture della specie.
  void scegliCaratteristiche(Set<int> ids) => state = state.copyWith(caratteristiche: Set.unmodifiable(ids));

  /// Solo [specie]: toccando una specie nella sezione Specie la pagina
  /// diventa la sua.
  void soloSpecie(String specie) => scegliSpecie({specie});

  /// Torna a tutto lo storico, senza filtri.
  void azzera() => state = FiltroStatistiche.tuttoLoStorico;
}

/// Tutto quello che mostra la schermata Statistiche per il filtro scelto.
class DatiStatistiche {
  const DatiStatistiche({
    required this.riepilogo,
    required this.specie,
    required this.andamento,
    required this.perCategoria,
    required this.perSpot,
    required this.perFascia,
    this.fattori = FattoriVoto.nessuno,
    this.correzioneVoto = false,
    this.annoPrima,
    this.confrontoParziale = false,
  });

  final RiepilogoGenerale riepilogo;

  /// Lo stesso riepilogo per l'anno prima, se il filtro ha un anno.
  final RiepilogoGenerale? annoPrima;

  /// `true` se l'anno scelto è quello in corso: [annoPrima] arriva allo
  /// stesso giorno dell'anno, così il confronto è alla pari.
  final bool confrontoParziale;

  final List<StatisticaSpecie> specie;
  final List<AndamentoMese> andamento;

  /// Medie per categoria, spot e fascia oraria (per pescata, ordinate per
  /// media pesata).
  final MedieRaggruppate perCategoria;
  final MedieRaggruppate perSpot;
  final MedieRaggruppate perFascia;

  /// Fattori del voto usati dalla stima delle classifiche
  /// ([FattoriVoto.nessuno] con la correzione spenta).
  final FattoriVoto fattori;

  /// `true` se la correzione della stima per il voto è accesa
  /// ([correzioneVotoProvider]).
  final bool correzioneVoto;
}

/// Anni con almeno una pescata, per il filtro. Si aggiorna con l'elenco
/// delle pescate.
final anniConPescateProvider = FutureProvider.autoDispose<List<int>>((ref) async {
  await ref.watch(elencoPescateProvider.future);
  return ref.watch(statisticheServiceProvider).getAnniConPescate();
});

/// Dati delle statistiche per il filtro scelto. Dipende dall'elenco delle
/// pescate, quindi si ricalcola da solo dopo ogni salvataggio o
/// eliminazione.
final datiStatisticheProvider = FutureProvider.autoDispose<DatiStatistiche>((ref) async {
  await ref.watch(elencoPescateProvider.future);
  final filtro = ref.watch(filtroStatisticheProvider);
  final servizio = ref.watch(statisticheServiceProvider);
  final oggi = ref.watch(orologioProvider)();

  final correzione = ref.watch(correzioneVotoProvider);
  final fattori = correzione ? await servizio.getFattoriVoto() : FattoriVoto.nessuno;
  RiepilogoGenerale? annoPrima;
  var parziale = false;
  final anno = filtro.anno;
  if (anno != null) {
    parziale = anno == oggi.year;
    annoPrima = await servizio.getRiepilogoGenerale(
      filtro.copyWith(
        anno: anno - 1,
        // L'anno in corso non è finito: si confronta con l'anno prima fino
        // allo stesso giorno.
        finoA: parziale ? DateTime(anno - 1, oggi.month, oggi.day) : null,
      ),
    );
  }
  return DatiStatistiche(
    riepilogo: await servizio.getRiepilogoGenerale(filtro),
    annoPrima: annoPrima,
    confrontoParziale: parziale,
    specie: await servizio.getStatisticheSpecie(filtro),
    andamento: await servizio.getAndamentoMensile(filtro),
    perCategoria: await servizio.getMediePer(Raggruppamento.categoria, filtro, fattori: fattori),
    perSpot: await servizio.getMediePer(Raggruppamento.spot, filtro, fattori: fattori),
    perFascia: await servizio.getMediePer(Raggruppamento.fasciaOraria, filtro, fattori: fattori),
    fattori: fattori,
    correzioneVoto: correzione,
  );
});

/// Se la stima delle classifiche si corregge per come si è pescato (il
/// voto). **Sperimentale e spenta in partenza**: il voto si raccoglie
/// sempre, ma la correzione va verificata dopo una stagione di voti
/// confrontando le classifiche con e senza. La scelta resta tra un avvio e
/// l'altro ([MemoriaUi]).
final correzioneVotoProvider = NotifierProvider<CorrezioneVotoNotifier, bool>(CorrezioneVotoNotifier.new);

class CorrezioneVotoNotifier extends Notifier<bool> {
  @override
  bool build() => ref.read(memoriaUiProvider).leggi(ChiaviMemoria.correzioneVoto) == true;

  void imposta(bool accesa) {
    state = accesa;
    ref.read(memoriaUiProvider).scrivi(ChiaviMemoria.correzioneVoto, accesa);
  }
}

/// Giorni prima della pescata su cui si somma la pioggia nelle statistiche
/// sul meteo (3, 7 o 14: su finestre più lunghe piove quasi sempre qualcosa,
/// e il lungo periodo lo dicono i giorni dall'ultima pioggia). Resta finché
/// l'app è aperta.
final giorniPioggiaProvider = NotifierProvider<GiorniPioggiaNotifier, int>(GiorniPioggiaNotifier.new);

class GiorniPioggiaNotifier extends Notifier<int> {
  /// Le scelte proposte.
  static const scelte = [3, 7, 14];

  @override
  int build() => 7;

  void scegli(int giorni) => state = giorni;
}

/// Statistiche sul meteo per il filtro e i giorni di pioggia scelti. A parte
/// da [datiStatisticheProvider] perché legge il meteo pescata per pescata:
/// cambiando i giorni di pioggia non si ricalcola il resto.
final meteoStatisticheProvider = FutureProvider.autoDispose<StatisticheMeteo>((ref) async {
  await ref.watch(elencoPescateProvider.future);
  final filtro = ref.watch(filtroStatisticheProvider);
  final giorni = ref.watch(giorniPioggiaProvider);
  final correzione = ref.watch(correzioneVotoProvider);
  return ref.watch(statisticheServiceProvider).getStatisticheMeteo(
        filtro,
        giorniPioggia: giorni,
        // Con la correzione spenta nessun fattore; accesa li calcola il servizio
        fattori: correzione ? null : FattoriVoto.nessuno,
      );
});

/// Classifiche delle condizioni indicate nelle pescate, per il filtro
/// scelto. Il Meteo osservato si mostra in Quando, le altre nella pagina
/// Condizioni.
final condizioniStatisticheProvider = FutureProvider.autoDispose<List<ClassificaCondizione>>((ref) async {
  await ref.watch(elencoPescateProvider.future);
  final filtro = ref.watch(filtroStatisticheProvider);
  final correzione = ref.watch(correzioneVotoProvider);
  return ref.watch(statisticheServiceProvider).getStatisticheCondizioni(
        filtro,
        fattori: correzione ? null : FattoriVoto.nessuno,
      );
});

/// La condizione mostrata nella pagina Condizioni (id), ricordata tra un
/// avvio e l'altro. `null` o non più usata: la prima disponibile.
final condizioneSceltaProvider = NotifierProvider<CondizioneSceltaNotifier, int?>(CondizioneSceltaNotifier.new);

class CondizioneSceltaNotifier extends Notifier<int?> {
  @override
  int? build() {
    final id = ref.read(memoriaUiProvider).leggi(ChiaviMemoria.condizioneStatistiche);
    return id is int ? id : null;
  }

  void scegli(int id) {
    state = id;
    ref.read(memoriaUiProvider).scrivi(ChiaviMemoria.condizioneStatistiche, id);
  }
}
