import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/obiettivi/progresso_obiettivo.dart';
import '../state/dipendenze.dart';
import '../state/obiettivi_state.dart';
import '../widgets/colori.dart';
import '../widgets/filtri.dart';
import '../widgets/vista_asincrona.dart';
import 'modulo_obiettivo_screen.dart';

/// Obiettivi annuali ([REQ-FUN-11]), aperti dalla scheda nel menu delle Statistiche: per
/// ogni obiettivo dell'anno scelto una barra con le catture fatte. Per un
/// anno concluso è il riepilogo di fine anno: raggiunti e mancati, con il
/// numero finale. Toccando un obiettivo si modifica; il pulsante in basso
/// ne aggiunge uno.
class ObiettiviScreen extends ConsumerWidget {
  const ObiettiviScreen({super.key});

  Future<void> _scegliAnno(BuildContext context, WidgetRef ref, int anno, List<int> anni) async {
    final scelta = await scegliUno<int>(
      context,
      titolo: 'Anno',
      tutti: null,
      valori: anni,
      etichetta: (a) => '$a',
      attuale: anno,
    );
    final valore = scelta?.valore;
    if (valore != null) ref.read(annoObiettiviProvider.notifier).scegli(valore);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final anno = ref.watch(annoObiettiviProvider);
    final annoInCorso = ref.watch(orologioProvider)().year;
    final progressi = ref.watch(obiettiviAnnoProvider(anno));
    // Letti con watch e non al tocco: il provider è autoDispose e, letto
    // solo con read, verrebbe scartato prima di finire il caricamento.
    final anni = ref.watch(anniObiettiviProvider).value ?? anniObiettivi(annoInCorso: annoInCorso);
    return Scaffold(
      appBar: AppBar(title: const Text('Obiettivi')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => ModuloObiettivoScreen(anno: anno)),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Obiettivo'),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: ChipFiltro(
                etichetta: '$anno',
                attivo: anno != annoInCorso,
                onTap: () => _scegliAnno(context, ref, anno, {...anni, anno}.toList()..sort((a, b) => b - a)),
              ),
            ),
          ),
          Expanded(
            child: VistaAsincrona<List<ProgressoObiettivo>>(
              valore: progressi,
              riprova: () => ref.invalidate(obiettiviAnnoProvider(anno)),
              dati: (elenco) => _Elenco(elenco, anno: anno, concluso: anno < annoInCorso),
            ),
          ),
        ],
      ),
    );
  }
}

class _Elenco extends StatelessWidget {
  const _Elenco(this.progressi, {required this.anno, required this.concluso});

  final List<ProgressoObiettivo> progressi;
  final int anno;

  /// L'anno è finito: gli obiettivi non raggiunti sono mancati.
  final bool concluso;

  @override
  Widget build(BuildContext context) {
    final testo = Theme.of(context).textTheme;
    if (progressi.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Nessun obiettivo per il $anno.\n'
            'Aggiungine uno con il pulsante qui sotto: per esempio 50 trote fario, o 5 trote marmorate.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    final raggiunti = progressi.where((p) => p.raggiunto).length;
    final (colore, fondo) = StileSezione.ocra;
    return ListView(
      // Spazio in fondo per il pulsante, che altrimenti copre l'ultimo
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
      children: [
        // Il riepilogo dell'anno in un riquadro ocra, con la bandierina
        Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(color: fondo, borderRadius: BorderRadius.circular(14)),
          child: Row(
            children: [
              Icon(Icons.flag_outlined, color: colore),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${concluso ? '$anno concluso: ' : ''}$raggiunti di ${progressi.length} '
                      '${progressi.length == 1 ? 'raggiunto' : 'raggiunti'}',
                      style: testo.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Contano tutte le catture registrate nell\'anno, anche delle specie che non cercavi.',
                      style: testo.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        for (final p in progressi) _Obiettivo(p, concluso: concluso),
      ],
    );
  }
}

/// Un obiettivo: nome, catture fatte su quelle da fare e la barra.
class _Obiettivo extends StatelessWidget {
  const _Obiettivo(this.progresso, {required this.concluso});

  final ProgressoObiettivo progresso;
  final bool concluso;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final colori = tema.colorScheme;
    final obiettivo = progresso.obiettivo;
    final mancanti = progresso.mancanti;
    final stato = progresso.raggiunto
        ? 'Raggiunto'
        : concluso
            ? 'Non raggiunto: ${mancanti == 1 ? 'ne è mancata 1' : 'ne sono mancate $mancanti'}'
            : mancanti == 1
                ? 'Ne manca 1'
                : 'Ne mancano $mancanti';
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ModuloObiettivoScreen(obiettivo: obiettivo, anno: obiettivo.anno),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text(nomeObiettivo(obiettivo), style: tema.textTheme.titleSmall)),
                Text('${progresso.catture} / ${obiettivo.quantita}', style: tema.textTheme.titleSmall),
              ],
            ),
            const SizedBox(height: 8),
            // Verde per i raggiunti, verde acqua pallido per quelli in corso:
            // risaltano solo i raggiunti.
            LinearProgressIndicator(
              value: progresso.frazione,
              minHeight: 8,
              borderRadius: BorderRadius.circular(4),
              color: progresso.raggiunto ? coloreRaggiunto : coloreInCorso,
              backgroundColor: colori.surfaceContainerHighest,
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                if (progresso.raggiunto) ...[
                  const Icon(Icons.check_circle, size: 16, color: coloreRaggiunto),
                  const SizedBox(width: 4),
                ],
                Text(
                  stato,
                  style: tema.textTheme.bodySmall?.copyWith(
                    color: progresso.raggiunto ? testoDi(coloreRaggiunto) : null,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
