import '../enums.dart';
import '../uguaglianza.dart';

/// Riepilogo generale delle uscite nel filtro scelto.
///
/// L'unità è la **giornata di pesca**: più pescate nello stesso giorno (più
/// spot) sono un'uscita sola, e la giornata è senza catture solo se non ha
/// preso niente in nessuno spot.
///
/// Con il filtro per specie giornate, pescate e giornate senza catture
/// contano solo le pescate in cui la specie si cercava; le catture sono
/// tutte, e [cattureNonCercate] dice quante sono state prese mentre si
/// cercava altro. La media per giornata non le conta.
class RiepilogoGenerale {
  /// Giorni con almeno una pescata (con il filtro per specie: in cui la si
  /// cercava).
  final int giornate;

  /// Pescate (spot battuti), sempre almeno quante le giornate.
  final int pescate;

  /// Catture totali, comprese quelle prese mentre si cercava altro.
  final int catture;

  /// Giornate in cui non si è preso niente (della specie cercata).
  final int giornateSenzaCatture;

  /// Catture della specie del filtro prese in pescate in cui non la si
  /// cercava; sempre 0 senza filtro per specie.
  final int cattureNonCercate;

  const RiepilogoGenerale({
    required this.giornate,
    required this.pescate,
    required this.catture,
    required this.giornateSenzaCatture,
    this.cattureNonCercate = 0,
  });

  static const vuoto = RiepilogoGenerale(giornate: 0, pescate: 0, catture: 0, giornateSenzaCatture: 0);

  /// Catture medie per giornata (senza quelle prese mentre si cercava
  /// altro), o `null` senza giornate.
  double? get mediaPerGiornata => giornate == 0 ? null : (catture - cattureNonCercate) / giornate;

  /// Quota (da 0 a 1) di giornate senza catture, o `null` senza giornate.
  double? get quotaSenzaCatture => giornate == 0 ? null : giornateSenzaCatture / giornate;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RiepilogoGenerale &&
          giornate == other.giornate &&
          pescate == other.pescate &&
          catture == other.catture &&
          giornateSenzaCatture == other.giornateSenzaCatture &&
          cattureNonCercate == other.cattureNonCercate;

  @override
  int get hashCode => Object.hash(giornate, pescate, catture, giornateSenzaCatture, cattureNonCercate);

  @override
  String toString() =>
      'RiepilogoGenerale(giornate: $giornate, pescate: $pescate, catture: $catture, '
      'senzaCatture: $giornateSenzaCatture, nonCercate: $cattureNonCercate)';
}

/// Catture di una caratteristica (es. *Over 30*) nel filtro scelto.
class CattureCaratteristica {
  final String nome;
  final int catture;

  const CattureCaratteristica({required this.nome, required this.catture});

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is CattureCaratteristica && nome == other.nome && catture == other.catture;

  @override
  int get hashCode => Object.hash(nome, catture);

  @override
  String toString() => '$nome: $catture';
}

/// Catture di una specie nel filtro scelto, con le sue caratteristiche.
class StatisticaSpecie {
  final String specieNome;

  /// Catture totali della specie.
  final int catture;

  /// Giornate in cui la specie è stata presa almeno una volta.
  final int giornate;

  /// Caratteristiche con almeno una cattura, dalla più frequente.
  final List<CattureCaratteristica> caratteristiche;

  const StatisticaSpecie({
    required this.specieNome,
    required this.catture,
    required this.giornate,
    this.caratteristiche = const [],
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is StatisticaSpecie &&
          specieNome == other.specieNome &&
          catture == other.catture &&
          giornate == other.giornate &&
          listeUguali(caratteristiche, other.caratteristiche);

  @override
  int get hashCode => Object.hash(specieNome, catture, giornate, Object.hashAll(caratteristiche));

  @override
  String toString() => 'StatisticaSpecie($specieNome: $catture in $giornate giornate, $caratteristiche)';
}

/// Giornate e catture di un mese di un anno, per l'andamento nel tempo e il
/// confronto tra gli anni. Con il filtro per specie vale la stessa regola di
/// [RiepilogoGenerale]: giornate in cui la si cercava, catture tutte.
class AndamentoMese {
  final int anno;

  /// Da 1 (gennaio) a 12 (dicembre).
  final int mese;

  final int giornate;
  final int catture;

  /// Catture prese mentre si cercava altro (solo con il filtro per specie).
  final int cattureNonCercate;

  const AndamentoMese({
    required this.anno,
    required this.mese,
    required this.giornate,
    required this.catture,
    this.cattureNonCercate = 0,
  });

  /// Catture medie per giornata nel mese, senza quelle prese mentre si
  /// cercava altro.
  double get mediaPerGiornata => giornate == 0 ? 0 : (catture - cattureNonCercate) / giornate;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AndamentoMese &&
          anno == other.anno &&
          mese == other.mese &&
          giornate == other.giornate &&
          catture == other.catture &&
          cattureNonCercate == other.cattureNonCercate;

  @override
  int get hashCode => Object.hash(anno, mese, giornate, catture, cattureNonCercate);

  @override
  String toString() =>
      'AndamentoMese($anno-$mese: $giornate giornate, $catture catture, $cattureNonCercate non cercate)';
}

/// Per cosa si raggruppano le uscite nelle medie di [MedieRaggruppate].
enum Raggruppamento { spot, categoria, fasciaOraria }

/// Uscite e catture di un gruppo (uno spot, una categoria, una fascia
/// oraria) nel filtro scelto.
///
/// Qui l'unità è la **pescata**: il confronto è per forza tratto per
/// tratto, e se in un giorno si pescano due spot ognuno ha la sua uscita.
/// Con le specie nel filtro contano le pescate in cui se ne cercava almeno
/// una e, per la media, solo le catture la cui specie si cercava; le altre
/// sono in [cattureNonCercate].
class MediaPerGruppo {
  /// Nome dello spot o della categoria, o nome della fascia oraria
  /// (`FasciaOraria.name`).
  final String chiave;

  /// Pescate nel gruppo (in cui si cercava una delle specie scelte).
  final int uscite;

  /// Catture che contano per la media.
  final int catture;

  /// Catture delle specie scelte prese mentre si cercava altro.
  final int cattureNonCercate;

  /// [catture] corrette per come si è pescato (vedi [FattoriVoto]), o
  /// `null` senza correzione. Entrano solo nella stima: il dato reale resta
  /// [catture].
  final double? cattureCorrette;

  /// [uscite] pesate per quanto si è pescato il tratto (vedi
  /// [SforzoPescata]), o `null` se tutte valgono un'uscita intera. Entrano
  /// solo nella stima: il dato reale resta [uscite].
  final double? uscitePesate;

  const MediaPerGruppo({
    required this.chiave,
    required this.uscite,
    required this.catture,
    this.cattureNonCercate = 0,
    this.cattureCorrette,
    this.uscitePesate,
  });

  /// Catture usate dalla stima: quelle corrette, se ci sono.
  double get catturePerStima => cattureCorrette ?? catture.toDouble();

  /// Uscite usate dalla stima: quelle pesate per lo sforzo, se ci sono.
  double get uscitePerStima => uscitePesate ?? uscite.toDouble();

  /// Catture per uscita, senza correzioni.
  double get mediaReale => uscite == 0 ? 0 : catture / uscite;

  /// Media pesata (o "prudente"): come se al gruppo si aggiungessero [k]
  /// uscite con la [mediaGenerale]. Con molte uscite vale quasi la media
  /// reale; con una o due la tira verso la media generale, così un'uscita
  /// fortunata (o un cappotto) in uno spot visto una volta sola non va da
  /// sola in cima (o in fondo) alla classifica, ma conta.
  ///
  /// Usa [catturePerStima] e [uscitePerStima]: con il voto su come si è
  /// pescato e lo sforzo è la stima "a parità di modo di pescare e di tratto
  /// battuto".
  double mediaPesata(double mediaGenerale, {int k = MedieRaggruppate.k}) =>
      (catturePerStima + k * mediaGenerale) / (uscitePerStima + k);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MediaPerGruppo &&
          chiave == other.chiave &&
          uscite == other.uscite &&
          catture == other.catture &&
          cattureNonCercate == other.cattureNonCercate &&
          cattureCorrette == other.cattureCorrette &&
          uscitePesate == other.uscitePesate;

  @override
  int get hashCode => Object.hash(chiave, uscite, catture, cattureNonCercate, cattureCorrette, uscitePesate);

  @override
  String toString() => 'MediaPerGruppo($chiave: $catture in $uscite uscite, $cattureNonCercate non cercate'
      '${cattureCorrette == null ? '' : ', $cattureCorrette corrette'}'
      '${uscitePesate == null ? '' : ', $uscitePesate uscite pesate'})';
}

/// Le medie di tutti i gruppi di un [Raggruppamento], dal migliore per
/// media pesata, con la media generale usata per pesarle.
/// Classifica dei valori di una condizione indicata nelle pescate (es.
/// Livello dell'acqua: Basso, Normale, Alto) nel filtro scelto. Contano
/// solo le pescate in cui la condizione è indicata: [usciteConValore] su
/// [usciteTotali] dice quanto è ampio il campione.
class ClassificaCondizione {
  final int condizioneId;
  final String nome;

  /// Nomi dei valori nell'ordine della scala, come nel catalogo.
  final List<String> valori;

  /// Una voce per valore con almeno un'uscita (chiave = nome del valore).
  final MedieRaggruppate medie;

  /// Uscite del filtro in cui la condizione è indicata.
  final int usciteConValore;

  /// Tutte le uscite del filtro.
  final int usciteTotali;

  const ClassificaCondizione({
    required this.condizioneId,
    required this.nome,
    required this.valori,
    required this.medie,
    required this.usciteConValore,
    required this.usciteTotali,
  });
}

class MedieRaggruppate {
  /// Uscite "tipiche" aggiunte a ogni gruppo nella media pesata. Con 2 una
  /// sola uscita vale un terzo della stima: si vede, ma non domina.
  static const k = 2;

  /// Catture per uscita su tutte le uscite dei gruppi (con le catture
  /// corrette e le uscite pesate, se ci sono, così stima e media generale
  /// sono sulla stessa scala).
  final double mediaGenerale;

  /// Dal più alto per media pesata (a pari merito, più uscite prima).
  final List<MediaPerGruppo> gruppi;

  MedieRaggruppate(List<MediaPerGruppo> gruppi)
      : mediaGenerale = _mediaGenerale(gruppi),
        gruppi = List.unmodifiable(_ordina(gruppi, _mediaGenerale(gruppi)));

  static double _mediaGenerale(List<MediaPerGruppo> gruppi) {
    final uscite = gruppi.fold<double>(0, (s, g) => s + g.uscitePerStima);
    return uscite == 0 ? 0 : gruppi.fold<double>(0, (s, g) => s + g.catturePerStima) / uscite;
  }

  static List<MediaPerGruppo> _ordina(List<MediaPerGruppo> gruppi, double media) => [...gruppi]
    ..sort((a, b) {
      final perMedia = b.mediaPesata(media).compareTo(a.mediaPesata(media));
      if (perMedia != 0) return perMedia;
      final perUscite = b.uscite.compareTo(a.uscite);
      return perUscite != 0 ? perUscite : a.chiave.compareTo(b.chiave);
    });
}

/// Una pescata come la vede il calcolo dei [FattoriVoto].
class GiornataPerFattori {
  /// Categoria dello spot, o `null` se la pescata non ha più uno spot.
  final String? categoria;

  /// Specie cercate, in ordine alfabetico.
  final List<String> specieCercate;

  /// Catture delle specie cercate.
  final int catture;

  final VotoPescata? voto;

  /// Quanto vale come uscita secondo lo sforzo ([SforzoPescata.peso]; 1
  /// senza sforzo indicato).
  final double peso;

  const GiornataPerFattori({
    required this.categoria,
    required this.specieCercate,
    required this.catture,
    this.voto,
    this.peso = 1,
  });
}

/// Fattori che correggono le catture di una pescata secondo come si è
/// pescato: le catture × il fattore del voto sono le catture "a parità di
/// modo di pescare". Le pescate senza voto hanno fattore 1, come *normale*.
///
/// Si calcolano su **tutto lo storico** (vedi [FattoriVoto.calcola]), mai sul
/// filtro: una pescata vale le stesse catture corrette in ogni vista.
/// Entrano solo nella stima delle classifiche; il dato reale resta.
class FattoriVoto {
  /// Giornate neutre (rapporto 1) aggiunte a ogni voto: con pochi voti i
  /// fattori restano vicini a 1. Più alto del `k` delle classifiche perché
  /// un fattore sbagliato sposta tutte le pescate con quel voto.
  static const k = 10;

  /// Fattore per voto (*normale* è sempre 1).
  final Map<VotoPescata, double> fattori;

  /// Pescate votate per voto.
  final Map<VotoPescata, int> giornate;

  const FattoriVoto({this.fattori = const {}, this.giornate = const {}});

  /// Nessuna pescata votata: nessuna correzione.
  static const nessuno = FattoriVoto();

  /// Fattore di [voto]; 1 senza voto.
  double fattore(VotoPescata? voto) => voto == null ? 1.0 : fattori[voto] ?? 1.0;

  /// Pescate votate in tutto.
  int get giornateVotate => giornate.values.fold(0, (s, n) => s + n);

  /// `true` se c'è almeno una pescata votata, cioè se la stima è corretta.
  bool get attivi => giornateVotate > 0;

  /// Calcola i fattori dalle [giornate] di tutto lo storico.
  ///
  /// 1. **Atteso** di ogni pescata: la media delle pescate con la stessa
  ///    categoria e le stesse specie cercate, pesata (con `k` =
  ///    [MedieRaggruppate.k]) verso la media delle stesse specie in ogni
  ///    categoria. Così una giornata "bene" si confronta con giornate
  ///    comparabili: un luccio al lago non con cento alborelle. Qui contano
  ///    tutte le pescate, anche senza voto, compresa la giornata stessa: una
  ///    giornata senza altre comparabili ha atteso uguale alle sue catture,
  ///    cioè rapporto 1, e non dice niente sulla forma. Non si ripiega sulla
  ///    media generale, che mescolerebbe scale diverse. L'atteso è per
  ///    uscita intera ([GiornataPerFattori.peso] 1): le medie si calcolano
  ///    sulle uscite pesate per lo sforzo e una pescata breve si aspetta
  ///    meno catture (con "poco" un quarto).
  /// 2. **Rapporto** di ogni pescata votata: catture / atteso. Ogni giornata
  ///    conta una volta, qualunque sia la scala.
  /// 3. **Rapporto di un voto**: media dei rapporti con [k] giornate neutre.
  /// 4. **Fattore** = rapporto di *normale* / rapporto del voto: si toglie
  ///    solo la differenza tra pescare bene, normale o male, non i
  ///    miglioramenti negli anni rispetto all'atteso.
  factory FattoriVoto.calcola(List<GiornataPerFattori> giornate) {
    final votate = {for (final v in VotoPescata.values) v: 0};
    for (final g in giornate) {
      if (g.voto != null) votate[g.voto!] = votate[g.voto!]! + 1;
    }
    if (votate.values.every((n) => n == 0)) return nessuno;

    const kAtteso = MedieRaggruppate.k;
    // Per gruppo: uscite pesate per lo sforzo e catture.
    final perSpecie = <String, List<double>>{};
    final perCoppia = <String, List<double>>{};
    String specieDi(GiornataPerFattori g) => g.specieCercate.join('|');
    String coppiaDi(GiornataPerFattori g) => '${g.categoria ?? ''}\u0001${specieDi(g)}';
    void somma(Map<String, List<double>> m, String chiave, GiornataPerFattori g) {
      final t = m.putIfAbsent(chiave, () => [0, 0]);
      t[0] += g.peso;
      t[1] += g.catture;
    }

    for (final g in giornate) {
      somma(perSpecie, specieDi(g), g);
      somma(perCoppia, coppiaDi(g), g);
    }
    double media(List<double> t) => t[1] / t[0];
    double pesata(List<double> t, double riferimento) => (t[1] + kAtteso * riferimento) / (t[0] + kAtteso);

    final rapporti = {for (final v in VotoPescata.values) v: <double>[]};
    for (final g in giornate) {
      if (g.voto == null) continue;
      final atteso = pesata(perCoppia[coppiaDi(g)]!, media(perSpecie[specieDi(g)]!)) * g.peso;
      if (atteso > 0) rapporti[g.voto!]!.add(g.catture / atteso);
    }
    double rapporto(VotoPescata v) => (rapporti[v]!.fold<double>(0, (s, r) => s + r) + k) / (rapporti[v]!.length + k);
    final normale = rapporto(VotoPescata.normale);
    return FattoriVoto(
      fattori: {for (final v in VotoPescata.values) v: v == VotoPescata.normale ? 1.0 : normale / rapporto(v)},
      giornate: votate,
    );
  }

  @override
  String toString() => 'FattoriVoto($fattori, $giornate)';
}

/// Catture secondo il meteo delle pescate: per ogni grandezza (pioggia dei
/// giorni prima, giorni dall'ultima pioggia, andamento e livello della
/// pressione, vento, temperatura dell'aria) le uscite divise in classi, con la stessa media pesata e la
/// stessa regola delle specie di [MedieRaggruppate]. Le chiavi dei gruppi
/// sono le classi qui sotto ([classiPioggia] ecc.).
///
/// Contano solo le pescate con il meteo scaricato; le altre sono in
/// [usciteSenzaMeteo].
class StatisticheMeteo {
  /// Giorni prima della pescata su cui si somma la pioggia.
  final int giorniPioggia;

  final MedieRaggruppate pioggia;

  /// Giorni dall'ultimo giorno con almeno [sogliaPioggiaSignificativa] mm.
  final MedieRaggruppate giorniDallaPioggia;

  final MedieRaggruppate andamentoPressione;
  final MedieRaggruppate pressione;
  final MedieRaggruppate vento;
  final MedieRaggruppate temperatura;

  /// Uscite del filtro con il meteo scaricato.
  final int usciteConMeteo;

  /// Uscite del filtro senza meteo scaricato (escluse da tutte le classi).
  final int usciteSenzaMeteo;

  StatisticheMeteo({
    required this.giorniPioggia,
    required this.pioggia,
    required this.giorniDallaPioggia,
    required this.andamentoPressione,
    required this.pressione,
    required this.vento,
    required this.temperatura,
    required this.usciteConMeteo,
    required this.usciteSenzaMeteo,
  });

  // --- Classi -------------------------------------------------------------

  /// Classi della pioggia, dalla più asciutta.
  static const classiPioggia = ['nessuna', 'poca', 'media', 'tanta', 'molta'];

  /// Soglie tra le classi della pioggia in **mm al giorno**: moltiplicate
  /// per i giorni, così 45 mm in 3 giorni sono "molta" e in 14 giorni "media".
  /// Proporzionarle ai giorni regge fino a due settimane: su finestre più
  /// lunghe piove quasi sempre qualcosa, e per il lungo periodo c'è
  /// [giorniDallaPioggia].
  static const soglieMmAlGiorno = [0.3, 2.0, 5.0, 10.0];

  /// Classe della pioggia di [mm] caduti in [giorni] giorni.
  static String classePioggia(double mm, int giorni) => classiPioggia[_indice(mm / giorni, soglieMmAlGiorno)];

  /// Pioggia minima in un giorno perché conti come "ultima pioggia" (mm):
  /// sotto, il terreno la assorbe e il corso d'acqua non cambia.
  static const sogliaPioggiaSignificativa = 5.0;

  /// Classi dei giorni dall'ultima pioggia: ieri, 2–3, 4–7, 8–14, oltre 14
  /// (anche quando nei 30 giorni scaricati non è mai piovuto abbastanza).
  static const classiGiorniDallaPioggia = ['g1', 'g2', 'g4', 'g8', 'g15'];
  static const soglieGiorniDallaPioggia = [2.0, 4.0, 8.0, 15.0];

  /// Classe di [giorni] dall'ultima pioggia (1 = ieri).
  static String classeGiorniDallaPioggia(int giorni) =>
      classiGiorniDallaPioggia[_indice(giorni.toDouble(), soglieGiorniDallaPioggia)];

  static const classiAndamento = ['calo', 'stabile', 'aumento'];

  /// Classe dell'andamento della pressione dalla [variazione] in 24 ore
  /// (hPa), con la stessa soglia della scheda della pescata.
  static String classeAndamento(double variazione, {double soglia = 3}) =>
      variazione <= -soglia ? 'calo' : (variazione >= soglia ? 'aumento' : 'stabile');

  static const classiPressione = ['bassa', 'normale', 'alta'];
  static const sogliePressione = [1010.0, 1020.0];
  static String classePressione(double hPa) => classiPressione[_indice(hPa, sogliePressione)];

  static const classiVento = ['calmo', 'moderato', 'forte'];
  static const soglieVento = [10.0, 25.0];
  static String classeVento(double kmh) => classiVento[_indice(kmh, soglieVento)];

  static const classiTemperatura = ['t0', 't1', 't2', 't3', 't4', 't5'];
  static const soglieTemperatura = [5.0, 10.0, 15.0, 20.0, 25.0];
  static String classeTemperatura(double gradi) => classiTemperatura[_indice(gradi, soglieTemperatura)];

  /// Posizione di [valore] tra [soglie] crescenti: 0 sotto la prima, poi
  /// una classe per soglia superata (la soglia appartiene alla classe sopra).
  static int _indice(double valore, List<double> soglie) {
    var i = 0;
    while (i < soglie.length && valore >= soglie[i]) {
      i++;
    }
    return i;
  }
}
