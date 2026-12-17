import '../enums.dart';

/// Filtro comune a tutte le statistiche: periodo, luogo, specie e voto.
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

  /// Id delle caratteristiche scelte della specie (es. *Over 30*,
  /// *Over 35* e *Over 40* della trota); vuoto per tutte le catture. Hanno
  /// senso solo con una specie sola: allora tutte le statistiche contano
  /// solo le catture con quelle caratteristiche, mentre le uscite restano
  /// quelle in cui si cercava la specie (una giornata a trote con sole
  /// trote piccole è senza catture *Over 30*).
  ///
  /// Con più caratteristiche le catture si **sommano**: è esatto se ogni
  /// cattura ne ha al massimo una tra quelle scelte (come soglie segnate
  /// solo nella più alta); una cattura con più caratteristiche scelte
  /// (*Over 30* e *Livrea marmorata*) viene contata più volte. Il database
  /// sa quante catture hanno ogni caratteristica, non quali.
  final Set<int> caratteristiche;

  /// Solo le pescate con questo voto su come si è pescato, o `null` per
  /// tutte (anche quelle senza voto).
  final VotoPescata? voto;

  const FiltroStatistiche({
    this.anno,
    this.finoA,
    this.ambiente,
    this.categoria,
    this.specie = const {},
    this.caratteristiche = const {},
    this.voto,
  });

  /// Tutto lo storico, senza filtri: il filtro all'apertura delle statistiche.
  static const tuttoLoStorico = FiltroStatistiche();

  /// Le [specie] in ordine alfabetico, per mostrarle e per le query.
  List<String> get specieOrdinate => specie.toList()..sort();

  /// `true` se non filtra niente.
  bool get vuoto =>
      anno == null &&
      finoA == null &&
      ambiente == null &&
      categoria == null &&
      specie.isEmpty &&
      caratteristiche.isEmpty &&
      voto == null;

  /// Una copia con i campi indicati cambiati. Per togliere anno, ambiente,
  /// categoria o voto si usano [senzaAnno], [senzaAmbiente],
  /// [senzaCategoria] e [senzaVoto].
  /// Cambiando le specie le caratteristiche si tolgono, se non sono
  /// indicate.
  FiltroStatistiche copyWith({
    int? anno,
    DateTime? finoA,
    String? ambiente,
    String? categoria,
    Set<String>? specie,
    Set<int>? caratteristiche,
    VotoPescata? voto,
    bool senzaAnno = false,
    bool senzaFinoA = false,
    bool senzaAmbiente = false,
    bool senzaCategoria = false,
    bool senzaVoto = false,
  }) =>
      FiltroStatistiche(
        anno: senzaAnno ? null : anno ?? this.anno,
        finoA: senzaFinoA ? null : finoA ?? this.finoA,
        ambiente: senzaAmbiente ? null : ambiente ?? this.ambiente,
        categoria: senzaCategoria ? null : categoria ?? this.categoria,
        specie: specie ?? this.specie,
        caratteristiche: caratteristiche ?? (specie != null ? const {} : this.caratteristiche),
        voto: senzaVoto ? null : voto ?? this.voto,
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
          specie.containsAll(other.specie) &&
          caratteristiche.length == other.caratteristiche.length &&
          caratteristiche.containsAll(other.caratteristiche) &&
          voto == other.voto;

  @override
  int get hashCode =>
      Object.hash(anno, finoA, ambiente, categoria, Object.hashAllUnordered(specie), Object.hashAllUnordered(caratteristiche),
          voto);

  @override
  String toString() =>
      'FiltroStatistiche(anno: $anno, finoA: $finoA, ambiente: $ambiente, '
      'categoria: $categoria, specie: $specieOrdinate, caratteristiche: ${caratteristiche.toList()..sort()}, '
      'voto: ${voto?.name})';
}
