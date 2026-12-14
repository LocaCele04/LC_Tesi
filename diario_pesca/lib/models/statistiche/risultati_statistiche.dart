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
