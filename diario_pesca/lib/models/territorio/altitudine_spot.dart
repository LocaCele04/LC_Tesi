/// Altitudine di uno spot sul livello del mare, in metri, calcolata dal
/// modello del terreno ([REQ-FUN-23]): la mediana lungo il tratto e la
/// minima e la massima (il dislivello). Per uno spot con un punto solo le
/// tre coincidono.
class AltitudineSpot {
  final int altitudine;
  final int minima;
  final int massima;

  const AltitudineSpot({required this.altitudine, required this.minima, required this.massima});

  bool get conDislivello => massima > minima;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AltitudineSpot && other.altitudine == altitudine && other.minima == minima && other.massima == massima;

  @override
  int get hashCode => Object.hash(altitudine, minima, massima);

  @override
  String toString() => 'AltitudineSpot($altitudine, $minima–$massima)';
}
