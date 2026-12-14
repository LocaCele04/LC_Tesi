/// Filtro comune a tutte le statistiche: periodo, luogo e specie.
///
/// Senza nessun campo valorizzato le statistiche coprono tutto lo storico.
/// I filtri si combinano tra loro (ad esempio le trote del 2026 nei
/// torrenti).
///
/// Con il filtro per specie si contano tutte le catture di quella specie,
/// ma giornate, media e giornate senza catture riguardano solo le pescate
/// in cui la specie **si cercava**: con la specie *Trota* un cappotto in un
/// torrente dove si cercavano trote conta come giornata senza catture,
/// un'uscita al mare no, e una trota presa per caso al lago conta tra le
/// catture senza cambiare media e cappotti.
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

  /// Specie delle catture, o `null` per tutte.
  final String? specie;

  const FiltroStatistiche({
    this.anno,
    this.finoA,
    this.ambiente,
    this.categoria,
    this.specie,
  });

  /// Tutto lo storico, senza filtri: il filtro all'apertura delle statistiche.
  static const tuttoLoStorico = FiltroStatistiche();

  /// `true` se il filtro limita le pescate a quelle di uno spot con un certo
  /// ambiente o categoria: le pescate il cui spot è stato eliminato restano
  /// fuori.
  bool get filtraLuogo => ambiente != null || categoria != null;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FiltroStatistiche &&
          anno == other.anno &&
          finoA == other.finoA &&
          ambiente == other.ambiente &&
          categoria == other.categoria &&
          specie == other.specie;

  @override
  int get hashCode => Object.hash(anno, finoA, ambiente, categoria, specie);

  @override
  String toString() =>
      'FiltroStatistiche(anno: $anno, finoA: $finoA, ambiente: $ambiente, '
      'categoria: $categoria, specie: $specie)';
}
