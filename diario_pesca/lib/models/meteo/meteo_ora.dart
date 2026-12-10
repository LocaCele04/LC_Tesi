/// Dati meteo orari di una cella. [dataOra] è in UTC (per mostrarla usare
/// `toLocal()`): così il cambio dell'ora legale non crea ore mancanti o
/// ripetute. Valori assenti nel servizio sono `null`. Unità: mm, °C, hPa
/// (al livello del mare), km/h, gradi (0–360).
class MeteoOra {
  final int? cellaId;
  final DateTime dataOra;
  final double? pioggiaMm;
  final double? temperatura;
  final double? pressione;
  final double? vento;
  final double? raffica;
  final int? direzioneVento;

  /// Codice WMO del tempo (`weather_code` di Open-Meteo): 0 sereno,
  /// 1–3 nuvoloso, 45–48 nebbia, 51–67 pioggia, 71–77 neve, 80–82 rovesci,
  /// 95–99 temporale. Vedi `tempoDaCodice` per descrizione e icona.
  final int? codiceMeteo;

  const MeteoOra({
    this.cellaId,
    required this.dataOra,
    this.pioggiaMm,
    this.temperatura,
    this.pressione,
    this.vento,
    this.raffica,
    this.direzioneVento,
    this.codiceMeteo,
  });

  MeteoOra copyWith({
    int? cellaId,
    DateTime? dataOra,
    double? pioggiaMm,
    double? temperatura,
    double? pressione,
    double? vento,
    double? raffica,
    int? direzioneVento,
    int? codiceMeteo,
  }) {
    return MeteoOra(
      cellaId: cellaId ?? this.cellaId,
      dataOra: dataOra ?? this.dataOra,
      pioggiaMm: pioggiaMm ?? this.pioggiaMm,
      temperatura: temperatura ?? this.temperatura,
      pressione: pressione ?? this.pressione,
      vento: vento ?? this.vento,
      raffica: raffica ?? this.raffica,
      direzioneVento: direzioneVento ?? this.direzioneVento,
      codiceMeteo: codiceMeteo ?? this.codiceMeteo,
    );
  }

  @override
  String toString() =>
      'MeteoOra(cellaId: $cellaId, dataOra: $dataOra, pioggiaMm: $pioggiaMm)';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MeteoOra &&
          other.cellaId == cellaId &&
          other.dataOra == dataOra &&
          other.pioggiaMm == pioggiaMm &&
          other.temperatura == temperatura &&
          other.pressione == pressione &&
          other.vento == vento &&
          other.raffica == raffica &&
          other.direzioneVento == direzioneVento &&
          other.codiceMeteo == codiceMeteo;

  @override
  int get hashCode => Object.hash(
        cellaId,
        dataOra,
        pioggiaMm,
        temperatura,
        pressione,
        vento,
        raffica,
        direzioneVento,
        codiceMeteo,
      );
}
