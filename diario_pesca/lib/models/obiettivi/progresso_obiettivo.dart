import 'obiettivo.dart';

/// Un obiettivo con le catture già fatte nel suo anno: tutte quelle della
/// specie (o con la caratteristica) registrate nelle pescate di quell'anno,
/// anche quando la specie non si cercava.
class ProgressoObiettivo {
  final Obiettivo obiettivo;
  final int catture;

  const ProgressoObiettivo({required this.obiettivo, required this.catture});

  bool get raggiunto => catture >= obiettivo.quantita;

  /// Catture che mancano per raggiungerlo, 0 se raggiunto.
  int get mancanti => raggiunto ? 0 : obiettivo.quantita - catture;

  /// Parte raggiunta, tra 0 e 1: la lunghezza della barra.
  double get frazione => raggiunto ? 1 : catture / obiettivo.quantita;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ProgressoObiettivo && other.obiettivo == obiettivo && other.catture == catture;

  @override
  int get hashCode => Object.hash(obiettivo, catture);

  @override
  String toString() => 'ProgressoObiettivo(${obiettivo.specieNome}, ${obiettivo.anno}, $catture/${obiettivo.quantita})';
}
