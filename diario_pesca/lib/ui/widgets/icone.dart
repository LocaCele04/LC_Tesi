import 'package:flutter/material.dart';

/// Icone che l'utente può dare ai valori delle condizioni (es. "Sereno" →
/// sole). Nel database si salva il **nome** dell'icona (la chiave), non il
/// codice del carattere: così un aggiornamento di Flutter che cambia i
/// codici non rovina i dati, e un nome sconosciuto viene ignorato.
///
/// L'ordine è quello della griglia in cui si sceglie l'icona.
const Map<String, IconData> iconeValori = {
  // Cielo
  'sole': Icons.wb_sunny_outlined,
  'velato': Icons.wb_cloudy_outlined,
  'variabile': Icons.filter_drama_outlined,
  'nuvoloso': Icons.cloud_outlined,
  'coperto': Icons.cloud,
  'nebbia': Icons.foggy,
  'pioggerella': Icons.grain,
  'pioggia': Icons.umbrella,
  'temporale': Icons.thunderstorm_outlined,
  'neve': Icons.ac_unit,
  'vento': Icons.air,
  'notte': Icons.nightlight_outlined,
  'caldo': Icons.thermostat,
  // Acqua
  'goccia': Icons.water_drop_outlined,
  'acqua': Icons.water_drop,
  'onde': Icons.waves,
  'limpida': Icons.visibility_outlined,
  'velata': Icons.opacity,
  'torbida': Icons.visibility_off_outlined,
  // Andamento e livello
  'su': Icons.arrow_upward,
  'giu': Icons.arrow_downward,
  'stabile': Icons.trending_flat,
  'in_aumento': Icons.trending_up,
  'in_calo': Icons.trending_down,
  // Fondo e rive
  'sassi': Icons.landscape_outlined,
  'erba': Icons.grass,
  'foglie': Icons.eco_outlined,
};

/// Icona del valore con nome [nome]; `null` se il valore non ha icona o il
/// nome non è (più) tra quelli conosciuti.
IconData? iconaValore(String? nome) => nome == null ? null : iconeValori[nome];

// Icone del meteo scaricato da Open-Meteo (oggi usate solo per le statistiche).

/// Tempo descritto dal codice WMO di Open-Meteo (`weather_code`).
typedef Tempo = ({String descrizione, IconData icona});

/// Descrizione e icona del codice WMO [codice] (tabella "WMO Weather
/// interpretation codes" della documentazione di Open-Meteo); `null` se il
/// codice manca o non è tra quelli previsti.
Tempo? tempoDaCodice(int? codice) => switch (codice) {
      0 => (descrizione: 'Sereno', icona: Icons.wb_sunny_outlined),
      1 => (descrizione: 'Prevalentemente sereno', icona: Icons.wb_sunny_outlined),
      2 => (descrizione: 'Parzialmente nuvoloso', icona: Icons.filter_drama_outlined),
      3 => (descrizione: 'Coperto', icona: Icons.cloud),
      45 || 48 => (descrizione: 'Nebbia', icona: Icons.foggy),
      51 || 53 || 55 => (descrizione: 'Pioggerella', icona: Icons.grain),
      56 || 57 => (descrizione: 'Pioggerella gelata', icona: Icons.grain),
      61 => (descrizione: 'Pioggia debole', icona: Icons.umbrella),
      63 => (descrizione: 'Pioggia', icona: Icons.umbrella),
      65 => (descrizione: 'Pioggia forte', icona: Icons.umbrella),
      66 || 67 => (descrizione: 'Pioggia gelata', icona: Icons.umbrella),
      71 || 73 || 75 || 77 => (descrizione: 'Neve', icona: Icons.ac_unit),
      80 || 81 || 82 => (descrizione: 'Rovesci', icona: Icons.umbrella),
      85 || 86 => (descrizione: 'Rovesci di neve', icona: Icons.ac_unit),
      95 => (descrizione: 'Temporale', icona: Icons.thunderstorm_outlined),
      96 || 99 => (descrizione: 'Temporale con grandine', icona: Icons.thunderstorm_outlined),
      _ => null,
    };
