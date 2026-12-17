import 'package:flutter/material.dart';

/// Voci della spiegazione: (titolo, testo). Brevi di proposito.
const _voci = <(String, String)>[
  (
    'Da dove vengono',
    'Stime di Open-Meteo per una zona di circa 2 km attorno al primo punto dello spot, non misure '
        'sul posto: in una valle stretta il tempo reale può essere diverso. Le condizioni che scegli '
        'tu nella pescata sono invece quello che hai visto.',
  ),
  (
    'Le ore della pescata',
    'Vento e pressione "durante la pescata" usano le ore della fascia oraria, che segue il sole del '
        'giorno: l\'alba va da un\'ora prima a due ore dopo il sorgere del sole, il tramonto da due ore '
        'prima a un\'ora dopo; mattina e pomeriggio sono divisi a mezzogiorno; sera e notte arrivano a '
        'mezzanotte.',
  ),
  (
    'Temperatura dell\'aria',
    'La minima e la massima del giorno, a 2 metri dal suolo.',
  ),
  (
    'Pioggia',
    'Millimetri caduti: 1 mm è 1 litro d\'acqua su un metro quadro. I giorni prima non comprendono '
        'il giorno della pescata.',
  ),
  (
    'Vento',
    'Velocità media a 10 metri dal suolo, senza i colpi improvvisi. La direzione indica da dove '
        'viene il vento, con il nome della rosa dei venti.',
  ),
  (
    'Pressione atmosferica',
    'Riportata al livello del mare; normale intorno a 1013 hPa. Conta soprattutto l\'andamento '
        'rispetto alle stesse ore del giorno prima: in calo o in aumento se è cambiata di almeno 3 hPa, '
        'altrimenti stabile. Un calo annuncia spesso un peggioramento.',
  ),
];

/// Mostra in un pannello dal basso la spiegazione dei dati meteo della
/// scheda della pescata.
Future<void> mostraSpiegazioneMeteo(BuildContext context) =>
    mostraSpiegazione(context, titolo: 'I dati meteo', voci: _voci);

/// Mostra in un pannello dal basso una spiegazione fatta di [voci]
/// (titolo, testo) sotto un [titolo], con in fondo un eventuale widget
/// [fondo]: lo stesso pannello per i dati meteo della pescata e per come si
/// leggono le classifiche delle statistiche.
Future<void> mostraSpiegazione(
  BuildContext context, {
  required String titolo,
  required List<(String, String)> voci,
  Widget? fondo,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) {
      final testo = Theme.of(context).textTheme;
      return DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        minChildSize: 0.3,
        maxChildSize: 0.95,
        builder: (context, scorrimento) => ListView(
          controller: scorrimento,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
          children: [
            Text(titolo, style: testo.titleLarge),
            for (final (titolo, spiegazione) in voci) ...[
              const SizedBox(height: 14),
              Text(titolo, style: testo.titleSmall),
              const SizedBox(height: 2),
              Text(spiegazione),
            ],
            if (fondo != null) fondo,
          ],
        ),
      );
    },
  );
}
