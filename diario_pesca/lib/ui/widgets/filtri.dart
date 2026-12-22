import 'package:flutter/material.dart';

// Filtri a chip con la scelta in un pannello in basso: usati dalle
// statistiche, dalla galleria delle catture da ricordare e dagli obiettivi.

/// Chip di un filtro: [etichetta] dice il valore scelto, [attivo] lo
/// evidenzia, toccandolo si apre la scelta.
class ChipFiltro extends StatelessWidget {
  const ChipFiltro({super.key, required this.etichetta, required this.attivo, required this.onTap});

  final String etichetta;
  final bool attivo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => FilterChip(
        label: Text(etichetta, overflow: TextOverflow.ellipsis),
        selected: attivo,
        showCheckmark: false,
        avatar: const Icon(Icons.arrow_drop_down, size: 18),
        onSelected: (_) => onTap(),
      );
}

/// Scelta di un valore da un pannello in basso: la prima voce ([tutti])
/// toglie il filtro; senza [tutti] si sceglie per forza uno dei [valori].
/// Restituisce `null` se il pannello si chiude senza scegliere, altrimenti
/// la scelta (con `valore` nullo per [tutti]).
Future<({T? valore})?> scegliUno<T>(
  BuildContext context, {
  required String titolo,
  required String? tutti,
  required List<T> valori,
  required String Function(T) etichetta,
  required T? attuale,
}) =>
    showModalBottomSheet<({T? valore})>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.7),
          child: ListView(
            shrinkWrap: true,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(titolo, style: Theme.of(context).textTheme.titleMedium),
              ),
              if (tutti != null)
                _VoceScelta(testo: tutti, scelta: attuale == null, onTap: () => Navigator.of(context).pop((valore: null))),
              for (final v in valori)
                _VoceScelta(
                  testo: etichetta(v),
                  scelta: v == attuale,
                  onTap: () => Navigator.of(context).pop((valore: v)),
                ),
            ],
          ),
        ),
      ),
    );

class _VoceScelta extends StatelessWidget {
  const _VoceScelta({required this.testo, required this.scelta, required this.onTap});

  final String testo;
  final bool scelta;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
        title: Text(testo),
        trailing: scelta ? const Icon(Icons.check) : null,
        onTap: onTap,
      );
}
