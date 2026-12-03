import 'package:flutter/material.dart';

// Icone del meteo scaricato da Open-Meteo.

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
