import 'package:flutter/material.dart';

import '../../models/territorio/spot.dart';

/// Apre un pannello con la ricerca e l'elenco degli [spot] e restituisce
/// quello toccato (`null` se l'utente chiude il pannello).
///
/// Sostituisce il menu a tendina, che con centinaia di spot era lento ad
/// aprirsi e a filtrare: il menu costruisce tutte le voci in una volta,
/// mentre qui l'elenco costruisce solo le righe visibili (`ListView.builder`).
/// La ricerca guarda nome, categoria e ambiente, in quest'ordine di
/// importanza (vedi [cercaSpot]).
Future<Spot?> scegliSpot(BuildContext context, List<Spot> spot, {String? attuale}) {
  return showModalBottomSheet<Spot>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _PannelloSpot(spot: spot, attuale: attuale),
  );
}

/// Spot che corrispondono a [testo] (maiuscole e spazi ai lati non
/// contano), dal più pertinente: prima quelli il cui **nome** inizia con il
/// testo, poi quelli che lo contengono nel nome, poi quelli della
/// **categoria** e infine quelli dell'**ambiente** cercato. Così "gio"
/// propone per primo lo spot "Giongo" e solo dopo gli spot della categoria
/// "Val Taleggio". Dentro ogni gruppo resta l'ordine di [spot].
List<Spot> cercaSpot(List<Spot> spot, String testo) {
  final cercato = testo.trim().toLowerCase();
  if (cercato.isEmpty) return spot;
  int? priorita(Spot s) {
    final nome = s.nome.toLowerCase();
    if (nome.startsWith(cercato)) return 0;
    if (nome.contains(cercato)) return 1;
    if (s.categoriaNome.toLowerCase().contains(cercato)) return 2;
    if (s.ambiente.toLowerCase().contains(cercato)) return 3;
    return null;
  }

  final gruppi = List.generate(4, (_) => <Spot>[]);
  for (final s in spot) {
    final p = priorita(s);
    if (p != null) gruppi[p].add(s);
  }
  return [for (final g in gruppi) ...g];
}

class _PannelloSpot extends StatefulWidget {
  const _PannelloSpot({required this.spot, required this.attuale});

  final List<Spot> spot;
  final String? attuale;

  @override
  State<_PannelloSpot> createState() => _PannelloSpotState();
}

class _PannelloSpotState extends State<_PannelloSpot> {
  String _cerca = '';

  List<Spot> get _trovati => cercaSpot(widget.spot, _cerca);

  @override
  Widget build(BuildContext context) {
    final trovati = _trovati;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scorrimento) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              autofocus: true,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Cerca per nome, categoria o ambiente',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (testo) => setState(() => _cerca = testo),
            ),
          ),
          Expanded(
            child: trovati.isEmpty
                ? const Center(child: Text('Nessuno spot trovato.'))
                : ListView.builder(
                    controller: scorrimento,
                    itemCount: trovati.length,
                    itemBuilder: (context, i) {
                      final s = trovati[i];
                      return ListTile(
                        title: Text(s.nome),
                        subtitle: Text('${s.categoriaNome} · ${s.ambiente}'),
                        trailing: s.nome == widget.attuale ? const Icon(Icons.check) : null,
                        onTap: () => Navigator.of(context).pop(s),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
