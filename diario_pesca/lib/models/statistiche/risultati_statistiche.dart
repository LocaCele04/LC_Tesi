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

  const MediaPerGruppo({
    required this.chiave,
    required this.uscite,
    required this.catture,
    this.cattureNonCercate = 0,
  });

  /// Catture per uscita, senza correzioni.
  double get mediaReale => uscite == 0 ? 0 : catture / uscite;

  /// Media pesata (o "prudente"): come se al gruppo si aggiungessero [k]
  /// uscite con la [mediaGenerale]. Con molte uscite vale quasi la media
  /// reale; con una o due la tira verso la media generale, così un'uscita
  /// fortunata (o un cappotto) in uno spot visto una volta sola non va da
  /// sola in cima (o in fondo) alla classifica, ma conta.
  double mediaPesata(double mediaGenerale, {int k = MedieRaggruppate.k}) =>
      (catture + k * mediaGenerale) / (uscite + k);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MediaPerGruppo &&
          chiave == other.chiave &&
          uscite == other.uscite &&
          catture == other.catture &&
          cattureNonCercate == other.cattureNonCercate;

  @override
  int get hashCode => Object.hash(chiave, uscite, catture, cattureNonCercate);

  @override
  String toString() => 'MediaPerGruppo($chiave: $catture in $uscite uscite, $cattureNonCercate non cercate)';
}

/// Le medie di tutti i gruppi di un [Raggruppamento], dal migliore per
/// media pesata, con la media generale usata per pesarle.
class MedieRaggruppate {
  /// Uscite "tipiche" aggiunte a ogni gruppo nella media pesata. Con 2 una
  /// sola uscita vale un terzo della stima: si vede, ma non domina.
  static const k = 2;

  /// Catture per uscita su tutte le uscite dei gruppi.
  final double mediaGenerale;

  /// Dal più alto per media pesata (a pari merito, più uscite prima).
  final List<MediaPerGruppo> gruppi;

  MedieRaggruppate(List<MediaPerGruppo> gruppi)
      : mediaGenerale = _mediaGenerale(gruppi),
        gruppi = List.unmodifiable(_ordina(gruppi, _mediaGenerale(gruppi)));

  static double _mediaGenerale(List<MediaPerGruppo> gruppi) {
    final uscite = gruppi.fold<int>(0, (s, g) => s + g.uscite);
    return uscite == 0 ? 0 : gruppi.fold<int>(0, (s, g) => s + g.catture) / uscite;
  }

  static List<MediaPerGruppo> _ordina(List<MediaPerGruppo> gruppi, double media) => [...gruppi]
    ..sort((a, b) {
      final perMedia = b.mediaPesata(media).compareTo(a.mediaPesata(media));
      if (perMedia != 0) return perMedia;
      final perUscite = b.uscite.compareTo(a.uscite);
      return perUscite != 0 ? perUscite : a.chiave.compareTo(b.chiave);
    });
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
