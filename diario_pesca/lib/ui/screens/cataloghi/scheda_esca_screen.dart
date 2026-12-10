import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/catalogo/esca.dart';
import '../../../models/pescate/pescata.dart';
import '../../state/catalogo_state.dart';
import '../../state/scheda_spot_state.dart';
import '../../widgets/etichette.dart';
import '../../widgets/foto_widgets.dart';
import '../../widgets/vista_asincrona.dart';
import '../scheda_pescata_screen.dart';
import '../scheda_spot_screen.dart' show testoPescate;
import 'modulo_esca_screen.dart';

/// Scheda di un'esca in sola lettura, come quella dello spot: nome, foto,
/// descrizione e le pescate in cui l'hai usata. La matita apre il modulo.
/// Si apre toccando un'esca nel catalogo o nella scheda di una pescata.
class SchedaEscaScreen extends ConsumerWidget {
  const SchedaEscaScreen({super.key, required this.id});

  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final esche = ref.watch(escheProvider);
    final elenco = esche.value;
    Esca? esca;
    for (final e in elenco ?? const <Esca>[]) {
      if (e.id == id) esca = e;
    }
    final trovata = esca;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Esca'),
        actions: [
          if (trovata != null)
            IconButton(
              tooltip: 'Modifica',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<Esca>(
                  builder: (_) => ModuloEscaScreen(esca: trovata, esistenti: elenco ?? const []),
                ),
              ),
            ),
        ],
      ),
      body: VistaAsincrona<List<Esca>>(
        valore: esche,
        riprova: () => ref.invalidate(escheProvider),
        dati: (_) => trovata == null
            ? const Center(child: Text('L\'esca non esiste più.'))
            : _Contenuto(esca: trovata),
      ),
    );
  }
}

class _Contenuto extends StatelessWidget {
  const _Contenuto({required this.esca});

  final Esca esca;

  @override
  Widget build(BuildContext context) {
    final testo = Theme.of(context).textTheme;
    final descrizione = esca.descrizione?.trim() ?? '';
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Text(esca.nome, style: testo.headlineSmall),
        if (!esca.attiva) ...[
          const SizedBox(height: 4),
          Text('Nascosta: non compare nei moduli', style: testo.bodySmall),
        ],
        if (esca.foto.isNotEmpty) ...[
          const SizedBox(height: 12),
          AnteprimeFoto(foto: esca.foto),
        ],
        const _Titolo('Le tue pescate con questa esca'),
        _Riepilogo(escaId: esca.id!),
        if (descrizione.isNotEmpty) ...[
          const _Titolo('Descrizione'),
          Text(descrizione),
        ],
        _ElencoPescate(escaId: esca.id!),
      ],
    );
  }
}

/// Quante pescate e l'ultima giornata. Le catture non ci sono: in una
/// pescata si usano più esche e una cattura non dice con quale.
class _Riepilogo extends ConsumerWidget {
  const _Riepilogo({required this.escaId});

  final int escaId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return sezioneAsincrona<List<Pescata>>(ref.watch(pescateConEscaProvider(escaId)), (pescate) {
      if (pescate.isEmpty) return const Text('Non l\'hai ancora usata in nessuna pescata.');
      final riepilogo = RiepilogoPescate.da(pescate, const {});
      return Column(
        children: [
          _Riga('Pescate', testoPescate(riepilogo)),
          _Riga('Ultima giornata', _conIniziale(formattaData(riepilogo.ultima!))),
        ],
      );
    });
  }
}

class _ElencoPescate extends ConsumerWidget {
  const _ElencoPescate({required this.escaId});

  final int escaId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pescate = ref.watch(pescateConEscaProvider(escaId)).value ?? const <Pescata>[];
    if (pescate.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _Titolo('Elenco delle pescate'),
        for (final p in pescate)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(_conIniziale(formattaData(p.data))),
            subtitle: Text('${p.spotNome ?? 'Spot eliminato'} · ${etichettaFascia(p.fasciaOraria)}'),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => SchedaPescataScreen(id: p.id!)),
            ),
          ),
      ],
    );
  }
}

String _conIniziale(String testo) => '${testo[0].toUpperCase()}${testo.substring(1)}';

class _Titolo extends StatelessWidget {
  const _Titolo(this.testo);

  final String testo;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 8),
        child: Text(testo, style: Theme.of(context).textTheme.titleMedium),
      );
}

class _Riga extends StatelessWidget {
  const _Riga(this.etichetta, this.valore);

  final String etichetta;
  final String valore;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 120,
              child: Text(etichetta, style: Theme.of(context).textTheme.bodySmall),
            ),
            Expanded(child: Text(valore)),
          ],
        ),
      );
}
