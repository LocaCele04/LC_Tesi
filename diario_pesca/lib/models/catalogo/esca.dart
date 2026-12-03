import '../foto.dart';
import '../uguaglianza.dart';

class Esca {
  final int? id;
  final String nome;
  final String? descrizione;

  /// Un elemento nascosto non viene più proposto nei moduli, ma resta
  /// nelle pescate in cui è già stato usato (un elemento usato non si
  /// elimina).
  final bool attiva;
  final List<Foto> foto;

  const Esca({
    this.id,
    required this.nome,
    this.descrizione,
    this.attiva = true,
    this.foto = const [],
  });

  /// `true` se l'oggetto non è ancora stato salvato nel database: l'id lo
  /// assegna SQLite all'inserimento. I repository restituiscono sempre
  /// oggetti con l'id valorizzato.
  bool get isNuovo => id == null;

  Esca copyWith({
    int? id,
    String? nome,
    String? descrizione,
    bool? attiva,
    List<Foto>? foto,
  }) {
    return Esca(
      id: id ?? this.id,
      nome: nome ?? this.nome,
      descrizione: descrizione ?? this.descrizione,
      attiva: attiva ?? this.attiva,
      foto: foto ?? this.foto,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Esca &&
        other.id == id &&
        other.nome == nome &&
        other.descrizione == descrizione &&
        other.attiva == attiva &&
        listeUguali(other.foto, foto);
  }

  @override
  int get hashCode => Object.hash(
        id,
        nome,
        descrizione,
        attiva,
        Object.hashAll(foto),
      );

  @override
  String toString() =>
      'Esca(id: $id, nome: $nome, descrizione: $descrizione, attiva: $attiva, foto: ${foto.length})';
}