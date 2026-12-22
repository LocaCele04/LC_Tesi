import 'package:flutter/material.dart';

import '../../models/enums.dart';

// Testi mostrati all'utente per i valori del dominio.

String etichettaFascia(FasciaOraria fascia) => switch (fascia) {
      FasciaOraria.alba => 'Alba',
      FasciaOraria.mattina => 'Mattina',
      FasciaOraria.pomeriggio => 'Pomeriggio',
      FasciaOraria.tramonto => 'Tramonto',
      FasciaOraria.sera => 'Sera',
      FasciaOraria.notte => 'Notte',
    };

String etichettaVoto(VotoPescata voto) => switch (voto) {
      VotoPescata.male => 'Male',
      VotoPescata.normale => 'Normale',
      VotoPescata.bene => 'Bene',
    };

String etichettaSforzo(SforzoPescata sforzo) => switch (sforzo) {
      SforzoPescata.poco => 'Poco',
      SforzoPescata.parte => 'In parte',
      SforzoPescata.tutto => 'Tutto',
    };

/// Icona dello sforzo: una clessidra, uguale per *poco* e *in parte* (le
/// pescate che contano meno come uscita nelle statistiche); il livello lo
/// dicono il tooltip e la scheda. Nessuna icona per *tutto* e senza
/// indicazione, il caso normale.
IconData? iconaSforzo(SforzoPescata? sforzo) => switch (sforzo) {
      SforzoPescata.poco || SforzoPescata.parte => Icons.hourglass_bottom,
      _ => null,
    };

/// Spiegazione breve dello sforzo, uguale nel modulo e nelle statistiche.
const spiegazioneSforzo = 'Quanta parte del tratto hai battuto, o quanto tempo ci hai passato: una pescata '
    'breve conta meno nelle statistiche. Facoltativo.';

/// Spiegazione breve del voto, uguale nel modulo e nelle statistiche.
const spiegazioneVoto = 'Non quanto hai preso, ma quanto ti sei avvicinato a quello che la giornata '
    'permetteva senza errori (pesci persi, punti saltati): nelle statistiche può correggere la stima, se accendi la '
    'correzione. Facoltativo.';

const _giorni = ['lunedì', 'martedì', 'mercoledì', 'giovedì', 'venerdì', 'sabato', 'domenica'];

/// Data nel formato "sabato 4/10/2026".
String formattaData(DateTime data) =>
    '${_giorni[data.weekday - 1]} ${data.day}/${data.month}/${data.year}';

/// Data senza il giorno della settimana, "4/10/2026": per gli spazi stretti.
String formattaDataBreve(DateTime data) => '${data.day}/${data.month}/${data.year}';

const _mesi = [
  'gennaio', 'febbraio', 'marzo', 'aprile', 'maggio', 'giugno',
  'luglio', 'agosto', 'settembre', 'ottobre', 'novembre', 'dicembre',
];

/// Mese e anno, es. "Novembre 2026" (per i titoli degli elenchi).
String formattaMese(DateTime data) {
  final mese = _mesi[data.month - 1];
  return '${mese[0].toUpperCase()}${mese.substring(1)} ${data.year}';
}

/// Numero con la virgola decimale e al massimo [decimali] cifre dopo la
/// virgola, senza zeri inutili: 7 → "7", 7.25 → "7,3", 12.0 → "12".
String formattaNumero(double valore, {int decimali = 1}) {
  final testo = valore.toStringAsFixed(decimali);
  final senzaZeri = testo.contains('.') ? testo.replaceFirst(RegExp(r'\.?0+$'), '') : testo;
  return senzaZeri.replaceAll('.', ',');
}

/// Una media o una stima delle statistiche: sotto 1 con due decimali
/// ("0,24"), perché con una cifra sola valori diversi come 0,24 e 0,16
/// sembrerebbero uguali; da 1 in su con una ("2,5").
String formattaMedia(double valore) => formattaNumero(valore, decimali: valore < 1 ? 2 : 1);

/// Altitudine di uno spot: "circa 820 m (da 790 a 850)", senza l'intervallo
/// se minima e massima coincidono (spot di un punto o in piano).
String testoAltitudine(int altitudine, int minima, int massima) =>
    minima == massima ? 'circa $altitudine m' : 'circa $altitudine m (da $minima a $massima)';

const _puntiCardinali = ['N', 'NE', 'E', 'SE', 'S', 'SO', 'O', 'NO'];

/// Punto cardinale (in italiano) da cui arriva il vento, dai gradi
/// meteorologici: 0 = nord, 90 = est, 180 = sud, 270 = ovest.
String puntoCardinale(int gradi) => _puntiCardinali[((gradi % 360) / 45).round() % 8];

String etichettaDifficolta(Difficolta difficolta) => switch (difficolta) {
      Difficolta.bassa => 'Bassa',
      Difficolta.media => 'Media',
      Difficolta.alta => 'Alta',
    };
