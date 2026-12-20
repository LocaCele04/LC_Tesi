import 'cattura_memorabile.dart';

/// Una cattura da ricordare come la mostra la galleria: la cattura (con le
/// foto) e la data e lo spot della sua pescata, che la cattura da sola non
/// ha.
class VoceGalleria {
  final CatturaMemorabile cattura;
  final DateTime data;
  final String? spotNome;

  const VoceGalleria({required this.cattura, required this.data, this.spotNome});

  int get pescataId => cattura.pescataId!;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is VoceGalleria && cattura == other.cattura && data == other.data && spotNome == other.spotNome;

  @override
  int get hashCode => Object.hash(cattura, data, spotNome);
}
