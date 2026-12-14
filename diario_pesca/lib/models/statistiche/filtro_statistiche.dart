/// Filtro comune a tutte le statistiche: periodo, luogo e specie.
///
/// Senza nessun campo valorizzato le statistiche coprono tutto lo storico.
/// I filtri si combinano tra loro (ad esempio le trote del 2026 nei
/// torrenti).
///
/// Le [specie] possono essere una o più (ad esempio trota e salmerino
/// insieme), con la stessa regola: si contano tutte le loro catture, ma
/// una cattura vale per media e cappotti solo se la sua specie si cercava
/// in quella pescata, e una giornata conta se vi si cercava almeno una
/// delle specie scelte. Con la trota scelta, un cappotto in un torrente
/// dove si cercavano trote conta come giornata senza catture, un'uscita al
/// mare no, e una trota presa per caso al lago conta tra le catture senza
/// cambiare media e cappotti.
class FiltroStatistiche {
  /// Anno solare delle pescate, o `null` per tutto lo storico.
  final int? anno;

  /// Ultimo giorno compreso, o `null` per non porre limiti. Serve a
  /// confrontare un anno in corso con lo stesso periodo dell'anno prima.
  final DateTime? finoA;

  /// Ambiente dello spot (es. *Torrente*), o `null` per tutti.
  final String? ambiente;

  /// Categoria dello spot, o `null` per tutte.
  final String? categoria;

  /// Specie scelte; vuoto per tutte.
  final Set<String> specie;

  const FiltroStatistiche({
    this.anno,
    this.finoA,
    this.ambiente,
    this.categoria,
    this.specie = const {},
  });

  /// Tutto lo storico, senza filtri: il filtro all'apertura delle statistiche.
  static const tuttoLoStorico = FiltroStatistiche();

  /// Le [specie] in ordine alfabetico, per mostrarle e per le query.
  List<String> get specieOrdinate => specie.toList()..sort();

  /// `true` se non filtra niente.
  bool get vuoto => anno == null && finoA == null && ambiente == null && categoria == null && specie.isEmpty;

  /// Una copia con i campi indicati cambiati. Per togliere anno, ambiente o
  /// categoria si usano [senzaAnno], [senzaAmbiente] e [senzaCategoria].
  FiltroStatistiche copyWith({
    int? anno,
    DateTime? finoA,
    String? ambiente,
    String? categoria,
    Set<String>? specie,
    bool senzaAnno = false,
    bool senzaFinoA = false,
    bool senzaAmbiente = false,
    bool senzaCategoria = false,
  }) =>
      FiltroStatistiche(
        anno: senzaAnno ? null : anno ?? this.anno,
        finoA: senzaFinoA ? null : finoA ?? this.finoA,
        ambiente: senzaAmbiente ? null : ambiente ?? this.ambiente,
        categoria: senzaCategoria ? null : categoria ?? this.categoria,
        specie: specie ?? this.specie,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FiltroStatistiche &&
          anno == other.anno &&
          finoA == other.finoA &&
          ambiente == other.ambiente &&
          categoria == other.categoria &&
          specie.length == other.specie.length &&
          specie.containsAll(other.specie);

  @override
  int get hashCode => Object.hash(anno, finoA, ambiente, categoria, Object.hashAllUnordered(specie));

  @override
  String toString() =>
      'FiltroStatistiche(anno: $anno, finoA: $finoA, ambiente: $ambiente, '
      'categoria: $categoria, specie: $specieOrdinate)';
}
