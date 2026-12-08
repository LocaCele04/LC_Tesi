import 'package:flutter/material.dart';

import '../../models/enums.dart';
import '../../models/territorio/spot.dart';

// Colori della mappa: come si colora un tratto secondo la vista scelta e
// quale legenda mostrare. Solo funzioni pure, senza widget, così si
// provano con i test unitari.
//
// Tutti i colori sono scelti per restare distinguibili anche da chi
// distingue male il rosso dal verde (daltonismo, circa un uomo su 12):
// * le scale ordinate (voto, difficoltà) usano la scala *viridis*, che va
//   dal viola scuro al giallo e cambia sempre di luminosità, quindi si
//   legge anche come "più scuro / più chiaro";
// * il valore mancante (senza voto, difficoltà non indicata) è bianco,
//   lontano da tutti i colori delle scale;
// * i valori senza ordine (categorie, ambienti) usano la tavolozza di
//   Okabe e Ito, pensata apposta per le persone daltoniche;
// * non si usano mai rosso e verde per dire "male / bene".

/// Criterio con cui si colorano gli spot sulla mappa.
enum Colorazione {
  stato('Stato'),
  voto('Voto'),
  ambiente('Ambiente'),
  categoria('Categoria'),
  difficolta('Difficoltà'),
  accessibilita('Accessibilità');

  const Colorazione(this.etichetta);
  final String etichetta;
}

/// Una riga della legenda.
class VoceLegenda {
  const VoceLegenda(this.etichetta, this.colore);
  final String etichetta;
  final Color colore;

  @override
  bool operator ==(Object other) =>
      other is VoceLegenda && other.etichetta == etichetta && other.colore == colore;

  @override
  int get hashCode => Object.hash(etichetta, colore);

  @override
  String toString() => 'VoceLegenda($etichetta, $colore)';
}

/// Valore mancante (spot senza voto, senza difficoltà...): bianco, ben
/// diverso da tutti i colori delle scale, che non lo usano.
const coloreAssente = Color(0xFFFFFFFF);

/// Divieti: sempre dello stesso colore, qualunque sia la colorazione.
const coloreDivieto = Color(0xFF8B0000);

/// Tavolozza di Okabe e Ito (2008): colori distinguibili con tutti i tipi
/// comuni di daltonismo. Il bianco non c'è: indica un valore mancante.
const tavolozzaDistinta = <Color>[
  Color(0xFF0072B2), // blu
  Color(0xFFE69F00), // arancione
  Color(0xFF56B4E9), // azzurro
  Color(0xFFF0E442), // giallo
  Color(0xFF009E73), // verde-azzurro
  Color(0xFFD55E00), // vermiglio
  Color(0xFFCC79A7), // rosa-viola
  Color(0xFF000000), // nero
];

/// Scala viridis a 6 passi, dal viola scuro al giallo.
const _viridis = <Color>[
  Color(0xFF440154),
  Color(0xFF414487),
  Color(0xFF2A788E),
  Color(0xFF22A884),
  Color(0xFF7AD151),
  Color(0xFFFDE725),
];

/// Stato: blu se ci hai pescato (*battuto*), bianco se no. Le linee hanno
/// un bordo scuro, così anche quelle bianche si vedono sulla mappa.
const coloreBattuto = Color(0xFF1565C0);
const coloreNonBattuto = Color(0xFFFFFFFF);

/// Fasce del voto, dalla più bassa (viola scuro) alla più alta (giallo),
/// larghe un punto. I voti si danno di mezzo punto in mezzo punto, quindi
/// ogni fascia contiene due voti (es. 6 e 6,5). `soglia` è il voto minimo
/// della fascia.
final fasceVoto = <({double soglia, String etichetta, Color colore})>[
  (soglia: 0, etichetta: 'meno di 5', colore: _viridis[0]),
  (soglia: 5, etichetta: '5 – 5,5', colore: _viridis[1]),
  (soglia: 6, etichetta: '6 – 6,5', colore: _viridis[2]),
  (soglia: 7, etichetta: '7 – 7,5', colore: _viridis[3]),
  (soglia: 8, etichetta: '8 – 8,5', colore: _viridis[4]),
  (soglia: 9, etichetta: '9 e oltre', colore: _viridis[5]),
];

/// Colore della fascia di [voto]; grigio se lo spot non ha voto.
Color coloreVoto(double? voto) {
  if (voto == null) return coloreAssente;
  var colore = fasceVoto.first.colore;
  for (final f in fasceVoto) {
    if (voto >= f.soglia) colore = f.colore;
  }
  return colore;
}

/// Gli ambienti di base hanno colori fissi della tavolozza: azzurro il
/// torrente, blu il fiume, verde-azzurro il lago, rosa-viola il mare.
final _coloriAmbientiDiBase = {
  'torrente': tavolozzaDistinta[2],
  'fiume': tavolozzaDistinta[0],
  'lago': tavolozzaDistinta[4],
  'mare': tavolozzaDistinta[6],
};

/// Colori per gli ambienti aggiunti dall'utente: quelli della tavolozza non
/// usati dagli ambienti di base (arancione, giallo, vermiglio, nero).
final _coloriAltriAmbienti = [tavolozzaDistinta[1], tavolozzaDistinta[3], tavolozzaDistinta[5], tavolozzaDistinta[7]];

/// Colori degli ambienti di [ambienti]: fissi quelli di base, gli altri in
/// ordine alfabetico con i colori rimasti, così i primi quattro ambienti
/// aggiunti hanno colori tutti diversi (prima venivano da un calcolo sul
/// nome e due ambienti potevano avere lo stesso colore).
Map<String, Color> coloriAmbienti(Iterable<String> ambienti) {
  final altri = {
    for (final a in ambienti)
      if (!_coloriAmbientiDiBase.containsKey(a.trim().toLowerCase())) a.trim().toLowerCase(),
  }.toList()
    ..sort();
  return {
    ..._coloriAmbientiDiBase,
    for (var i = 0; i < altri.length; i++) altri[i]: _coloriAltriAmbienti[i % _coloriAltriAmbienti.length],
  };
}

Color coloreAmbiente(String ambiente, Map<String, Color> colori) =>
    colori[ambiente.trim().toLowerCase()] ?? _coloriAmbientiDiBase[ambiente.trim().toLowerCase()] ?? coloreAssente;

/// Colori delle categorie: i colori della tavolozza assegnati in ordine
/// alfabetico ai nomi di [categorie] (senza distinzione di maiuscole e
/// spazi), così le prime 8 categorie hanno colori tutti diversi; dopo l'8ª
/// i colori si ripetono e la legenda le distingue. Aggiungere una categoria
/// può spostare i colori di quelle che vengono dopo in ordine alfabetico.
Map<String, Color> coloriCategorie(Iterable<String> categorie) {
  final distinte = {for (final c in categorie) c.trim().toLowerCase()}.toList()..sort();
  return {
    for (var i = 0; i < distinte.length; i++) distinte[i]: tavolozzaDistinta[i % tavolozzaDistinta.length],
  };
}

Color _coloreCategoria(String categoria, Map<String, Color> colori) =>
    colori[categoria.trim().toLowerCase()] ?? coloreAssente;

/// Difficoltà: dal giallo (bassa) al viola scuro (alta), come una scala:
/// più scuro vuol dire più difficile.
Color coloreDifficolta(Difficolta? d) => switch (d) {
      Difficolta.bassa => _viridis[5],
      Difficolta.media => _viridis[2],
      Difficolta.alta => _viridis[0],
      null => coloreAssente,
    };

Color coloreAccessibilita(Accessibilita a) =>
    a == Accessibilita.accessibile ? tavolozzaDistinta[0] : coloreAssente;

/// Colore del tratto di [spot] nella [colorazione] scelta. Per categorie
/// e ambienti servono i colori calcolati su tutti gli spot ([categorie] da
/// [coloriCategorie], [ambienti] da [coloriAmbienti]), così un filtro non
/// li cambia.
Color coloreSpot(
  Spot spot,
  Colorazione colorazione, {
  Map<String, Color> categorie = const {},
  Map<String, Color> ambienti = const {},
}) =>
    switch (colorazione) {
      Colorazione.stato => spot.battuto ? coloreBattuto : coloreNonBattuto,
      Colorazione.voto => coloreVoto(spot.voto),
      Colorazione.ambiente => coloreAmbiente(spot.ambiente, ambienti),
      Colorazione.categoria => _coloreCategoria(spot.categoriaNome, categorie),
      Colorazione.difficolta => coloreDifficolta(spot.difficolta),
      Colorazione.accessibilita => coloreAccessibilita(spot.accessibilita),
    };

/// Legenda della [colorazione] per gli [spot] visibili: per ambiente e
/// categoria solo i valori presenti, in ordine alfabetico; per le altre
/// colorazioni tutte le voci, più "senza voto" / "non indicata" se
/// qualche spot non ha il valore.
List<VoceLegenda> legenda(
  Colorazione colorazione,
  List<Spot> spot, {
  Map<String, Color> categorie = const {},
  Map<String, Color> ambienti = const {},
}) {
  switch (colorazione) {
    case Colorazione.stato:
      return const [
        VoceLegenda('ci ho pescato', coloreBattuto),
        VoceLegenda('mai pescato', coloreNonBattuto),
      ];
    case Colorazione.voto:
      return [
        for (final f in fasceVoto.reversed) VoceLegenda(f.etichetta, f.colore),
        if (spot.any((s) => s.voto == null)) const VoceLegenda('senza voto', coloreAssente),
      ];
    case Colorazione.ambiente:
      return _perNome(spot.map((s) => s.ambiente), (n) => coloreAmbiente(n, ambienti));
    case Colorazione.categoria:
      return _perNome(spot.map((s) => s.categoriaNome), (n) => _coloreCategoria(n, categorie));
    case Colorazione.difficolta:
      return [
        VoceLegenda('bassa', coloreDifficolta(Difficolta.bassa)),
        VoceLegenda('media', coloreDifficolta(Difficolta.media)),
        VoceLegenda('alta', coloreDifficolta(Difficolta.alta)),
        if (spot.any((s) => s.difficolta == null)) const VoceLegenda('non indicata', coloreAssente),
      ];
    case Colorazione.accessibilita:
      return [
        VoceLegenda('accessibile', coloreAccessibilita(Accessibilita.accessibile)),
        VoceLegenda('non accessibile', coloreAccessibilita(Accessibilita.inaccessibile)),
      ];
  }
}

List<VoceLegenda> _perNome(Iterable<String> nomi, Color Function(String) colore) {
  final distinti = <String, String>{};
  for (final n in nomi) {
    distinti.putIfAbsent(n.trim().toLowerCase(), () => n.trim());
  }
  final ordinati = distinti.values.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  return [for (final n in ordinati) VoceLegenda(n, colore(n))];
}
