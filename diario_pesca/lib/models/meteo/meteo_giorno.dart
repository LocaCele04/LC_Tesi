/// Dati meteo giornalieri di una cella. Valori assenti nel servizio sono
/// `null`. Unità: mm, °C, hPa (al livello del mare), km/h, gradi (0–360).
class MeteoGiorno {
  final int? cellaId;
  final DateTime data;
  final double? pioggiaMm;
  final double? tempMin;
  final double? tempMax;
  final double? pressioneMedia;
  final double? ventoMax;
  final double? rafficaMax;
  final int? direzioneVento;

  /// Codice WMO del tempo (`weather_code` di Open-Meteo): 0 sereno,
  /// 1–3 nuvoloso, 45–48 nebbia, 51–67 pioggia, 71–77 neve, 80–82 rovesci,
  /// 95–99 temporale. Vedi `tempoDaCodice` per descrizione e icona.
  final int? codiceMeteo;

  const MeteoGiorno({
    this.cellaId,
    required this.data,
    this.pioggiaMm,
    this.tempMin,
    this.tempMax,
    this.pressioneMedia,
    this.ventoMax,
    this.rafficaMax,
    this.direzioneVento,
    this.codiceMeteo,
  });

  MeteoGiorno copyWith({
    int? cellaId,
    DateTime? data,
    double? pioggiaMm,
    double? tempMin,
    double? tempMax,
    double? pressioneMedia,
    double? ventoMax,
    double? rafficaMax,
    int? direzioneVento,
    int? codiceMeteo,
  }) {
    return MeteoGiorno(
      cellaId: cellaId ?? this.cellaId,
      data: data ?? this.data,
      pioggiaMm: pioggiaMm ?? this.pioggiaMm,
      tempMin: tempMin ?? this.tempMin,
      tempMax: tempMax ?? this.tempMax,
      pressioneMedia: pressioneMedia ?? this.pressioneMedia,
      ventoMax: ventoMax ?? this.ventoMax,
      rafficaMax: rafficaMax ?? this.rafficaMax,
      direzioneVento: direzioneVento ?? this.direzioneVento,
      codiceMeteo: codiceMeteo ?? this.codiceMeteo,
    );
  }

  @override
  String toString() =>
      'MeteoGiorno(cellaId: $cellaId, data: $data, pioggiaMm: $pioggiaMm)';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MeteoGiorno &&
          other.cellaId == cellaId &&
          other.data == data &&
          other.pioggiaMm == pioggiaMm &&
          other.tempMin == tempMin &&
          other.tempMax == tempMax &&
          other.pressioneMedia == pressioneMedia &&
          other.ventoMax == ventoMax &&
          other.rafficaMax == rafficaMax &&
          other.direzioneVento == direzioneVento &&
          other.codiceMeteo == codiceMeteo;

  @override
  int get hashCode => Object.hash(
        cellaId,
        data,
        pioggiaMm,
        tempMin,
        tempMax,
        pressioneMedia,
        ventoMax,
        rafficaMax,
        direzioneVento,
        codiceMeteo,
      );
}
