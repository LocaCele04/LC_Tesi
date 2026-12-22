import 'package:flutter/material.dart';

import 'colori.dart';

/// Cosa mostrare dove non c'è ancora niente (primo avvio, elenco vuoto):
/// un'icona, un titolo, una spiegazione breve e il pulsante per il primo
/// passo. Al posto di un tutorial al primo avvio, che quasi tutti saltano,
/// l'aiuto compare proprio dove e quando serve.
class GuidaVuota extends StatelessWidget {
  const GuidaVuota({
    super.key,
    required this.stile,
    required this.titolo,
    required this.testo,
    this.azione,
    this.etichettaAzione,
    this.altraAzione,
    this.etichettaAltraAzione,
  });

  final StileSezione stile;
  final String titolo;
  final String testo;

  /// Il primo passo, come pulsante pieno.
  final VoidCallback? azione;
  final String? etichettaAzione;

  /// Una strada alternativa (es. ripristinare un backup), come testo.
  final VoidCallback? altraAzione;
  final String? etichettaAltraAzione;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 48, 32, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconaSezione(stile, lato: 64, raggio: 20),
          const SizedBox(height: 20),
          Text(titolo, style: tema.textTheme.titleLarge, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          Text(
            testo,
            style: tema.textTheme.bodyMedium?.copyWith(height: 1.45, color: tema.colorScheme.onSurfaceVariant),
            textAlign: TextAlign.center,
          ),
          if (azione != null && etichettaAzione != null) ...[
            const SizedBox(height: 24),
            FilledButton(onPressed: azione, child: Text(etichettaAzione!)),
          ],
          if (altraAzione != null && etichettaAltraAzione != null) ...[
            const SizedBox(height: 8),
            TextButton(onPressed: altraAzione, child: Text(etichettaAltraAzione!)),
          ],
        ],
      ),
    );
  }
}
