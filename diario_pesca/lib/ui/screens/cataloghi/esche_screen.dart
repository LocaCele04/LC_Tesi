import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/catalogo/esca.dart';
import '../../state/catalogo_state.dart';
import '../../state/cataloghi_state.dart';
import '../../state/dipendenze.dart';
import '../../widgets/dialoghi.dart';
import '../../widgets/vista_asincrona.dart';
import 'comuni_cataloghi.dart';
import 'modulo_esca_screen.dart';
import 'scheda_esca_screen.dart';

/// Catalogo delle esche: aggiungere, modificare nome, descrizione e foto
/// (nel [ModuloEscaScreen]), nascondere quelle che non si usano più,
/// eliminare quelle mai usate. Ogni riga mostra la miniatura della prima
/// foto; toccandola si apre la scheda dell'esca ([SchedaEscaScreen]).
class EscheScreen extends ConsumerWidget {
  const EscheScreen({super.key});

  void _apriModulo(BuildContext context, List<Esca> esche, {Esca? esca}) => Navigator.of(context).push(
        MaterialPageRoute<Esca>(builder: (_) => ModuloEscaScreen(esca: esca, esistenti: esche)),
      );

  Future<void> _azione(
    BuildContext context,
    WidgetRef ref,
    Esca esca,
    AzioneCatalogo azione,
    List<Esca> esche,
  ) async {
    final repo = ref.read(catalogoRepositoryProvider);
    switch (azione) {
      case AzioneCatalogo.modifica:
        _apriModulo(context, esche, esca: esca);
      case AzioneCatalogo.nascondi || AzioneCatalogo.mostra:
        final attiva = azione == AzioneCatalogo.mostra;
        await eseguiModifica(
          context,
          ref,
          () => repo.impostaEscaAttiva(esca.id!, attiva),
          fatto: attiva ? '"${esca.nome}" di nuovo nei moduli.' : '"${esca.nome}" nascosta.',
        );
      case AzioneCatalogo.elimina:
        final conferma = await chiediConferma(
          context,
          titolo: 'Eliminare "${esca.nome}"?',
          messaggio: 'L\'esca non è mai stata usata: viene eliminata con le sue foto.',
          conferma: 'Elimina',
        );
        if (!conferma || !context.mounted) return;
        await eseguiModifica(context, ref, () => repo.eliminaEsca(esca.id!), fatto: '"${esca.nome}" eliminata.');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final esche = ref.watch(escheProvider);
    final usi = ref.watch(pescatePerEscaProvider).value ?? const <int, int>{};

    return Scaffold(
      appBar: AppBar(title: const Text('Esche')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () => _apriModulo(context, esche.value ?? const []),
        icon: const Icon(Icons.add),
        label: const Text('Nuova esca'),
      ),
      body: VistaAsincrona<List<Esca>>(
        valore: esche,
        riprova: () => ref.invalidate(escheProvider),
        dati: (elenco) {
          if (elenco.isEmpty) return const CatalogoVuoto('Nessuna esca nel catalogo.');
          Widget riga(Esca e) {
            final n = usi[e.id] ?? 0;
            return VoceCatalogo(
              key: ValueKey('esca-${e.id}'),
              leading: MiniaturaEsca(esca: e),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => SchedaEscaScreen(id: e.id!)),
              ),
              titolo: e.nome,
              righe: [e.descrizione ?? '', testoUtilizzo(n)],
              nascosta: !e.attiva,
              eliminabile: n == 0,
              onAzione: (a) => _azione(context, ref, e, a, elenco),
            );
          }

          final nascoste = elenco.where((e) => !e.attiva).toList();
          return ListView(
            padding: const EdgeInsets.only(bottom: 88),
            children: [
              for (final e in elenco.where((e) => e.attiva)) riga(e),
              if (nascoste.isNotEmpty) ...[
                const IntestazioneCatalogo('Nascoste'),
                for (final e in nascoste) riga(e),
              ],
            ],
          );
        },
      ),
    );
  }
}
