import 'package:flutter/material.dart';

import 'condizioni_screen.dart';
import 'esche_screen.dart';
import 'specie_screen.dart';
import 'territorio_cataloghi_screen.dart';

/// Indice dei cataloghi personali (REQ-FUN-04 e REQ-FUN-05): gli elenchi
/// da cui si sceglie nei moduli di spot e pescate.
///
/// Gli elementi già usati non si eliminano, per non togliere dati alle
/// pescate registrate: si rinominano o si nascondono.
class CataloghiScreen extends StatelessWidget {
  const CataloghiScreen({super.key});

  static final _voci = <(IconData, String, String, Widget Function())>[
    (Icons.phishing, 'Esche', 'Le esche usate nelle pescate', EscheScreen.new),
    (Icons.set_meal_outlined, 'Specie e caratteristiche', 'Le specie catturate e le loro caratteristiche', SpecieScreen.new),
    (Icons.tune, 'Condizioni', 'Livello, trasparenza, meteo… con valori e icone', CondizioniScreen.new),
    (Icons.folder_outlined, 'Categorie', 'I gruppi in cui sono divisi gli spot', CategorieScreen.new),
    (Icons.water_outlined, 'Ambienti', 'Torrente, lago… e le condizioni da proporre', AmbientiScreen.new),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Cataloghi')),
      body: ListView(
        children: [
          for (final (icona, titolo, descrizione, schermata) in _voci)
            ListTile(
              leading: Icon(icona),
              title: Text(titolo),
              subtitle: Text(descrizione),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => schermata()),
              ),
            ),
        ],
      ),
    );
  }
}
