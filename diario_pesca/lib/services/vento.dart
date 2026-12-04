import 'dart:math';

import '../models/enums.dart';
import '../models/meteo/meteo_ora.dart';

// Calcoli sul meteo della pescata (vento, tempo, pressione) a partire dai
// dati orari già scaricati:
// nessun dato in più nel database, tutto si ricava al momento.

const _nomiVenti = [
  'Tramontana', // N
  'Grecale', // NE
  'Levante', // E
  'Scirocco', // SE
  'Mezzogiorno', // S
  'Libeccio', // SO
  'Ponente', // O
  'Maestrale', // NO
];

/// Nome del vento della rosa dei venti dai gradi meteorologici (da dove
/// viene il vento: 0 = nord, 90 = est…), con 8 settori di 45° centrati su
/// ogni direzione: per esempio da 338° a 22° è Tramontana.
String nomeVento(int gradi) => _nomiVenti[((gradi % 360) / 45).round() % 8];

/// Orari (ora locale) in cui sorge e tramonta il sole nel giorno [giorno]
/// nel punto ([latitudine], [longitudine]).
///
/// Formula approssimata della NOAA (equazione del tempo e declinazione
/// solare), con un errore di qualche minuto: basta per dividere la giornata
/// in fasce. `null` se il sole non sorge o non tramonta (vicino ai poli).
({DateTime alba, DateTime tramonto})? orariDelSole(
  DateTime giorno,
  double latitudine,
  double longitudine,
) {
  final inizioAnno = DateTime.utc(giorno.year);
  final mezzanotte = DateTime.utc(giorno.year, giorno.month, giorno.day);
  final n = mezzanotte.difference(inizioAnno).inDays + 1;
  final g = 2 * pi / 365 * (n - 1);

  // Equazione del tempo (minuti) e declinazione del sole (radianti).
  final equazione = 229.18 *
      (0.000075 + 0.001868 * cos(g) - 0.032077 * sin(g) - 0.014615 * cos(2 * g) - 0.040849 * sin(2 * g));
  final declinazione = 0.006918 -
      0.399912 * cos(g) +
      0.070257 * sin(g) -
      0.006758 * cos(2 * g) +
      0.000907 * sin(2 * g) -
      0.002697 * cos(3 * g) +
      0.00148 * sin(3 * g);

  // Angolo orario del sole all'orizzonte (90,833° tiene conto della
  // rifrazione e del raggio del disco solare).
  final lat = latitudine * pi / 180;
  final coseno = cos(90.833 * pi / 180) / (cos(lat) * cos(declinazione)) - tan(lat) * tan(declinazione);
  if (coseno < -1 || coseno > 1) return null;
  final angolo = acos(coseno) * 180 / pi;

  DateTime orario(double minutiUtc) =>
      mezzanotte.add(Duration(seconds: (minutiUtc * 60).round())).toLocal();
  return (
    alba: orario(720 - 4 * (longitudine + angolo) - equazione),
    tramonto: orario(720 - 4 * (longitudine - angolo) - equazione),
  );
}

/// Periodo (ora locale, inizio incluso e fine esclusa) della fascia oraria
/// [fascia] nel giorno [giorno], ricavato da alba e tramonto del sole:
///
/// * notte: da mezzanotte a un'ora prima dell'alba;
/// * alba: da un'ora prima a due ore dopo il sorgere del sole;
/// * mattina: da lì a mezzogiorno;
/// * pomeriggio: da mezzogiorno a due ore prima del tramonto;
/// * tramonto: da due ore prima a un'ora dopo il tramonto;
/// * sera: da lì a mezzanotte.
///
/// Se il sole non sorge o non tramonta usa alba alle 6 e tramonto alle 18.
({DateTime inizio, DateTime fine}) periodoDellaFascia(
  FasciaOraria fascia,
  DateTime giorno,
  double latitudine,
  double longitudine,
) {
  final zero = DateTime(giorno.year, giorno.month, giorno.day);
  final sole = orariDelSole(giorno, latitudine, longitudine);
  final alba = sole?.alba ?? zero.add(const Duration(hours: 6));
  final tramonto = sole?.tramonto ?? zero.add(const Duration(hours: 18));
  final mezzogiorno = zero.add(const Duration(hours: 12));
  final fineAlba = alba.add(const Duration(hours: 2));
  final inizioTramonto = tramonto.subtract(const Duration(hours: 2));
  final fineTramonto = tramonto.add(const Duration(hours: 1));

  return switch (fascia) {
    FasciaOraria.notte => (inizio: zero, fine: alba.subtract(const Duration(hours: 1))),
    FasciaOraria.alba => (inizio: alba.subtract(const Duration(hours: 1)), fine: fineAlba),
    FasciaOraria.mattina => (inizio: fineAlba, fine: mezzogiorno),
    FasciaOraria.pomeriggio => (inizio: mezzogiorno, fine: inizioTramonto),
    FasciaOraria.tramonto => (inizio: inizioTramonto, fine: fineTramonto),
    FasciaOraria.sera => (inizio: fineTramonto, fine: DateTime(giorno.year, giorno.month, giorno.day + 1)),
  };
}

/// Vento medio di un periodo: velocità media (km/h) e direzione
/// prevalente (gradi, `null` se c'era sempre calma).
typedef VentoMedio = ({double velocita, int? direzione});

/// Vento medio nelle ore di [ore] che cadono tra [inizio] (incluso) e
/// [fine] (escluso); `null` se in quel periodo non c'è nessuna ora con il
/// vento.
///
/// La direzione prevalente è la media dei vettori del vento, ognuno lungo
/// quanto la sua velocità: un'ora di vento forte conta più di una di
/// brezza, e la media di 350° e 10° viene 0° (nord) e non 180°.
VentoMedio? ventoNelPeriodo(List<MeteoOra> ore, DateTime inizio, DateTime fine) {
  final scelte = [
    for (final o in ore)
      if (o.vento != null && !o.dataOra.isBefore(inizio) && o.dataOra.isBefore(fine)) o,
  ];
  if (scelte.isEmpty) return null;

  final media = scelte.map((o) => o.vento!).reduce((a, b) => a + b) / scelte.length;
  var x = 0.0;
  var y = 0.0;
  for (final o in scelte) {
    if (o.direzioneVento == null) continue;
    final angolo = o.direzioneVento! * pi / 180;
    x += o.vento! * sin(angolo);
    y += o.vento! * cos(angolo);
  }
  final direzione = (x == 0 && y == 0) ? null : ((atan2(x, y) * 180 / pi).round() + 360) % 360;
  return (velocita: media, direzione: direzione);
}

/// Codice del tempo (WMO) più frequente nelle ore di [ore] tra [inizio]
/// (incluso) e [fine] (escluso); a parità di ore vince il più intenso
/// (codice più alto). `null` se nessuna ora del periodo ha il codice.
///
/// Il codice giornaliero di Open-Meteo è invece il fenomeno più intenso
/// della giornata: un'ora di temporale basta a farlo diventare "temporale".
int? codiceNelPeriodo(List<MeteoOra> ore, DateTime inizio, DateTime fine) {
  final conteggi = <int, int>{};
  for (final o in ore) {
    if (o.codiceMeteo == null || o.dataOra.isBefore(inizio) || !o.dataOra.isBefore(fine)) continue;
    conteggi[o.codiceMeteo!] = (conteggi[o.codiceMeteo!] ?? 0) + 1;
  }
  int? scelto;
  for (final MapEntry(key: codice, value: n) in conteggi.entries) {
    final attuale = scelto == null ? 0 : conteggi[scelto]!;
    if (n > attuale || (n == attuale && codice > scelto!)) scelto = codice;
  }
  return scelto;
}

/// Pressione nelle ore di una pescata e come è cambiata.
typedef PressionePeriodo = ({double valore, double? variazione});

/// Pressione media (hPa) nelle ore tra [inizio] (incluso) e [fine]
/// (escluso) e la sua [variazione] rispetto alle stesse ore di 24 ore prima
/// (positiva se è salita); `variazione` è `null` se mancano le ore del
/// giorno prima. `null` se nel periodo non c'è la pressione.
///
/// Ai pescatori interessa soprattutto l'andamento: vedi [andamentoPressione].
PressionePeriodo? pressioneNelPeriodo(List<MeteoOra> ore, DateTime inizio, DateTime fine) {
  double? media(DateTime da, DateTime a) {
    final valori = [
      for (final o in ore)
        if (o.pressione != null && !o.dataOra.isBefore(da) && o.dataOra.isBefore(a)) o.pressione!,
    ];
    return valori.isEmpty ? null : valori.reduce((x, y) => x + y) / valori.length;
  }

  final adesso = media(inizio, fine);
  if (adesso == null) return null;
  const giorno = Duration(hours: 24);
  final prima = media(inizio.subtract(giorno), fine.subtract(giorno));
  return (valore: adesso, variazione: prima == null ? null : adesso - prima);
}

/// Sotto questa variazione in 24 ore (hPa) la pressione si considera stabile.
const sogliaPressioneStabile = 3.0;

/// "in calo", "stabile" o "in aumento" dalla variazione in 24 ore (hPa).
String andamentoPressione(double variazione) {
  if (variazione <= -sogliaPressioneStabile) return 'in calo';
  if (variazione >= sogliaPressioneStabile) return 'in aumento';
  return 'stabile';
}
