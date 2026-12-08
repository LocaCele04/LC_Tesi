import 'package:flutter/material.dart';

import '../../models/territorio/spot.dart';

/// Apre un pannello con la ricerca e l'elenco degli [spot] e restituisce
/// quello toccato (`null` se l'utente chiude il pannello).
///
/// Sostituisce il menu a tendina, che con centinaia di spot era lento ad
/// aprirsi e a filtrare: il menu costruisce tutte le voci in una volta,
/// mentre qui l'elenco costruisce solo le righe visibili (`ListView.builder`).
/// La ricerca guarda nome, categoria e ambiente.
Future<Spot?> scegliSpot(BuildContext context, List<Spot> spot, {String? attuale}) {
  return showModalBottomSheet<Spot>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _PannelloSpot(spot: spot, attuale: attuale),
  );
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

  List<Spot> get _trovati {
    final testo = _cerca.trim().toLowerCase();
    if (testo.isEmpty) return widget.spot;
    return [
      for (final s in widget.spot)
        if (s.nome.toLowerCase().contains(testo) ||
            s.categoriaNome.toLowerCase().contains(testo) ||
            s.ambiente.toLowerCase().contains(testo))
          s,
    ];
  }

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
