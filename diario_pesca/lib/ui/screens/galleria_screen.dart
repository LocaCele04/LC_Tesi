import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/pescate/voce_galleria.dart';
import '../state/galleria_state.dart';
import '../widgets/filtri.dart';
import '../widgets/foto_widgets.dart';
import '../widgets/vista_asincrona.dart';
import 'cattura_memorabile_screen.dart';

/// Galleria delle catture da ricordare, aperta dall'elenco delle pescate:
/// una casella per cattura (la prima foto, o l'icona se non ne ha), con
/// specie e data, dalla più recente. In cima i filtri per anno e specie.
/// Toccando una casella si apre la scheda della cattura, da cui si passa
/// alla pescata.
class GalleriaScreen extends ConsumerWidget {
  const GalleriaScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final galleria = ref.watch(galleriaProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Catture da ricordare')),
      body: VistaAsincrona<List<VoceGalleria>>(
        valore: galleria,
        riprova: () => ref.invalidate(galleriaProvider),
        dati: (voci) => voci.isEmpty
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'Nessuna cattura da ricordare. Le aggiungi dal modulo della pescata.',
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            : _Galleria(voci),
      ),
    );
  }
}

class _Galleria extends ConsumerWidget {
  const _Galleria(this.tutte);

  /// Tutte le catture: da qui vengono anche le scelte dei filtri.
  final List<VoceGalleria> tutte;

  Future<void> _scegliAnno(BuildContext context, WidgetRef ref) async {
    final scelta = await scegliUno<int>(
      context,
      titolo: 'Anno',
      tutti: 'Tutti gli anni',
      valori: anniGalleria(tutte),
      etichetta: (a) => '$a',
      attuale: ref.read(filtroGalleriaProvider).anno,
    );
    if (scelta != null) ref.read(filtroGalleriaProvider.notifier).scegliAnno(scelta.valore);
  }

  Future<void> _scegliSpecie(BuildContext context, WidgetRef ref) async {
    final scelta = await scegliUno<String>(
      context,
      titolo: 'Specie',
      tutti: 'Tutte le specie',
      valori: specieGalleria(tutte),
      etichetta: (s) => s,
      attuale: ref.read(filtroGalleriaProvider).specie,
    );
    if (scelta != null) ref.read(filtroGalleriaProvider.notifier).scegliSpecie(scelta.valore);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filtro = ref.watch(filtroGalleriaProvider);
    final voci = filtraGalleria(tutte, filtro);
    final filtrato = filtro.anno != null || filtro.specie != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              ChipFiltro(
                etichetta: filtro.anno == null ? 'Tutti gli anni' : '${filtro.anno}',
                attivo: filtro.anno != null,
                onTap: () => _scegliAnno(context, ref),
              ),
              ChipFiltro(
                etichetta: filtro.specie ?? 'Tutte le specie',
                attivo: filtro.specie != null,
                onTap: () => _scegliSpecie(context, ref),
              ),
              if (filtrato)
                ActionChip(
                  label: const Text('Azzera'),
                  onPressed: ref.read(filtroGalleriaProvider.notifier).azzera,
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Text(
            voci.length == 1 ? '1 cattura da ricordare' : '${voci.length} catture da ricordare',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        Expanded(
          child: voci.isEmpty
              ? const Center(child: Text('Nessuna cattura con questi filtri.'))
              : GridView.builder(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 4,
                    crossAxisSpacing: 4,
                  ),
                  itemCount: voci.length,
                  itemBuilder: (context, i) => _Casella(voci[i]),
                ),
        ),
      ],
    );
  }
}

/// Una cattura nella griglia: la miniatura della prima foto (o l'icona di
/// un pesce se non ha foto) con sopra, in basso, specie e data.
class _Casella extends StatelessWidget {
  const _Casella(this.voce);

  final VoceGalleria voce;

  @override
  Widget build(BuildContext context) {
    final colori = Theme.of(context).colorScheme;
    final foto = voce.cattura.foto;
    return Material(
      clipBehavior: Clip.antiAlias,
      borderRadius: BorderRadius.circular(8),
      color: colori.surfaceContainerHighest,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => SchedaCatturaMemorabileScreen(
              pescataId: voce.pescataId,
              catturaId: voce.cattura.id!,
              conApriPescata: true,
            ),
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (foto.isNotEmpty)
              ImmagineFoto(foto.first.percorsoThumbnail)
            else
              Icon(Icons.set_meal, size: 36, color: colori.onSurfaceVariant),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                color: Colors.black54,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      voce.cattura.specieNome,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                    Text(
                      // Senza il giorno della settimana: nella casella non ci sta
                      '${voce.data.day}/${voce.data.month}/${voce.data.year}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
