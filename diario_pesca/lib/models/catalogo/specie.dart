class Specie {
  final String nome;
  final String? informazioni;

  /// Un elemento nascosto non viene più proposto nei moduli, ma resta
  /// nelle pescate in cui è già stato usato (un elemento usato non si
  /// elimina).
  final bool attiva;

  const Specie({
    required this.nome,
    this.informazioni,
    this.attiva = true,
  });

  Specie copyWith({
    String? nome,
    String? informazioni,
    bool? attiva,
  }) {
    return Specie(
      nome: nome ?? this.nome,
      informazioni: informazioni ?? this.informazioni,
      attiva: attiva ?? this.attiva,
    );
  }

  @override
  String toString() => 'Specie(nome: $nome, informazioni: $informazioni, attiva: $attiva)';

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Specie &&
        other.nome == nome &&
        other.informazioni == informazioni &&
        other.attiva == attiva;
  }

  @override
  int get hashCode => Object.hash(nome, informazioni, attiva);
}