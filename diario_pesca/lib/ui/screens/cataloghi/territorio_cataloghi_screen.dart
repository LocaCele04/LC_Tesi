import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/territorio/ambiente.dart';
import '../../../models/territorio/categoria.dart';
import '../../../models/territorio/spot.dart';
import '../../state/cataloghi_state.dart';
import '../../state/dipendenze.dart';
import '../../state/spot_state.dart';
import '../../widgets/dialoghi.dart';
import '../../widgets/vista_asincrona.dart';
import '../modulo_spot_screen.dart';
import 'comuni_cataloghi.dart';

String _spot(int n) => switch (n) {
      0 => 'Nessuno spot',
      1 => '1 spot',
      _ => '$n spot',
    };

/// Categorie degli spot (REQ-FUN-04), per esempio una valle o un lago.
/// Toccando una categoria si vedono i suoi spot. Una categoria con degli
/// spot si elimina solo spostandoli in un'altra.
class CategorieScreen extends ConsumerWidget {
  const CategorieScreen({super.key});

  Future<void> _nuova(BuildContext context, WidgetRef ref, List<Categoria> categorie) async {
    final scelta = await chiediNomeETesto(
      context,
      titolo: 'Nuova categoria',
      etichettaTesto: 'Note (facoltative)',
      conferma: 'Aggiungi',
    );
    if (scelta == null || !context.mounted) return;
    if (nomeGiaUsato(scelta.nome, categorie.map((c) => c.nome))) {
      avvisaNomeGiaUsato(context, scelta.nome);
      return;
    }
    await eseguiModifica(
      context,
      ref,
      () => ref.read(territorioRepositoryProvider).inserisciCategoria(Categoria(nome: scelta.nome, note: scelta.testo)),
      fatto: 'Categoria "${scelta.nome}" aggiunta.',
    );
  }

  Future<void> _azione(
    BuildContext context,
    WidgetRef ref,
    Categoria categoria,
    AzioneCatalogo azione,
    List<Categoria> categorie,
    int spot,
  ) async {
    final repo = ref.read(territorioRepositoryProvider);
    switch (azione) {
      case AzioneCatalogo.modifica:
        final scelta = await chiediNomeETesto(
          context,
          titolo: 'Modifica categoria',
          etichettaTesto: 'Note (facoltative)',
          nome: categoria.nome,
          testo: categoria.note,
        );
        if (scelta == null || !context.mounted) return;
        if (nomeGiaUsato(scelta.nome, categorie.where((c) => c.nome != categoria.nome).map((c) => c.nome))) {
          avvisaNomeGiaUsato(context, scelta.nome);
          return;
        }
        await eseguiModifica(
          context,
          ref,
          () => repo.aggiornaCategoria(
            nomeOriginale: categoria.nome,
            categoriaAggiornata: Categoria(nome: scelta.nome, note: scelta.testo),
          ),
        );
      case AzioneCatalogo.elimina:
        String? destinazione;
        if (spot > 0) {
          final altre = categorie.where((c) => c.nome != categoria.nome).toList();
          if (altre.isEmpty) {
            ScaffoldMessenger.of(context)
              ..clearSnackBars()
              ..showSnackBar(const SnackBar(
                content: Text('Per eliminarla serve un\'altra categoria in cui spostare gli spot.'),
              ));
            return;
          }
          destinazione = await showDialog<String>(
            context: context,
            builder: (_) => _SceltaCategoria(categoria: categoria.nome, spot: spot, altre: altre),
          );
          if (destinazione == null) return;
        } else {
          final conferma = await chiediConferma(
            context,
            titolo: 'Eliminare "${categoria.nome}"?',
            messaggio: 'Nessuno spot appartiene a questa categoria.',
            conferma: 'Elimina',
          );
          if (!conferma) return;
        }
        if (!context.mounted) return;
        await eseguiModifica(
          context,
          ref,
          () => repo.eliminaCategoria(categoria.nome, spostaSpotIn: destinazione),
          fatto: destinazione == null
              ? '"${categoria.nome}" eliminata.'
              : '"${categoria.nome}" eliminata, spot spostati in "$destinazione".',
        );
      case AzioneCatalogo.nascondi || AzioneCatalogo.mostra:
        // Le categorie non si nascondono.
        break;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categorie = ref.watch(categorieProvider);
    final spot = ref.watch(spotPerCategoriaProvider).value ?? const <String, int>{};

    return Scaffold(
      appBar: AppBar(title: const Text('Categorie')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () => _nuova(context, ref, categorie.value ?? const []),
        icon: const Icon(Icons.add),
        label: const Text('Nuova categoria'),
      ),
      body: VistaAsincrona<List<Categoria>>(
        valore: categorie,
        riprova: () => ref.invalidate(categorieProvider),
        dati: (elenco) {
          if (elenco.isEmpty) return const CatalogoVuoto('Nessuna categoria.');
          return ListView(
            padding: const EdgeInsets.only(bottom: 88),
            children: [
              for (final c in elenco)
                VoceCatalogo(
                  key: ValueKey('categoria-${c.nome}'),
                  leading: const Icon(Icons.folder_outlined),
                  titolo: c.nome,
                  righe: [_spot(spot[c.nome] ?? 0), c.note ?? ''],
                  puoNascondere: false,
                  eliminabile: true,
                  onAzione: (a) => _azione(context, ref, c, a, elenco, spot[c.nome] ?? 0),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => SpotFiltratiScreen(
                      titolo: c.nome,
                      filtro: (s) => s.categoriaNome == c.nome,
                    ),
                  )),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Chiede in quale categoria spostare gli spot di quella da eliminare.
class _SceltaCategoria extends StatefulWidget {
  const _SceltaCategoria({required this.categoria, required this.spot, required this.altre});

  final String categoria;
  final int spot;
  final List<Categoria> altre;

  @override
  State<_SceltaCategoria> createState() => _SceltaCategoriaState();
}

class _SceltaCategoriaState extends State<_SceltaCategoria> {
  String? _scelta;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Eliminare "${widget.categoria}"?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${widget.spot == 1 ? 'Uno spot appartiene' : '${widget.spot} spot appartengono'} '
              'a questa categoria. In quale categoria spostarli?',
            ),
            const SizedBox(height: 8),
            RadioGroup<String>(
              groupValue: _scelta,
              onChanged: (v) => setState(() => _scelta = v),
              child: Column(
                children: [
                  for (final c in widget.altre)
                    RadioListTile<String>(
                      contentPadding: EdgeInsets.zero,
                      value: c.nome,
                      title: Text(c.nome),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Annulla')),
        FilledButton(
          onPressed: _scelta == null ? null : () => Navigator.of(context).pop(_scelta),
          child: const Text('Sposta ed elimina'),
        ),
      ],
    );
  }
}

/// Ambienti degli spot (Torrente, Lago…): decidono quali condizioni il
/// modulo della pescata propone. Toccando un ambiente si vedono i suoi
/// spot. Un ambiente usato da qualche spot si può solo rinominare.
class AmbientiScreen extends ConsumerWidget {
  const AmbientiScreen({super.key});

  Future<void> _nuovo(BuildContext context, WidgetRef ref, List<Ambiente> ambienti) async {
    final scelta = await showDialog<({String nome, String? copiaDa})>(
      context: context,
      builder: (_) => _NuovoAmbiente(ambienti: ambienti),
    );
    if (scelta == null || !context.mounted) return;
    if (nomeGiaUsato(scelta.nome, ambienti.map((a) => a.nome))) {
      avvisaNomeGiaUsato(context, scelta.nome);
      return;
    }
    await eseguiModifica(
      context,
      ref,
      () async {
        await ref.read(territorioRepositoryProvider).inserisciAmbiente(Ambiente(nome: scelta.nome));
        if (scelta.copiaDa != null) {
          await ref
              .read(catalogoRepositoryProvider)
              .copiaCondizioniAmbiente(daAmbiente: scelta.copiaDa!, aAmbiente: scelta.nome);
        }
      },
      fatto: 'Ambiente "${scelta.nome}" aggiunto.',
    );
  }

  Future<void> _azione(
    BuildContext context,
    WidgetRef ref,
    Ambiente ambiente,
    AzioneCatalogo azione,
    List<Ambiente> ambienti,
  ) async {
    final repo = ref.read(territorioRepositoryProvider);
    switch (azione) {
      case AzioneCatalogo.modifica:
        final scelta = await chiediNomeETesto(
          context,
          titolo: 'Rinomina ambiente',
          etichettaTesto: null,
          nome: ambiente.nome,
        );
        if (scelta == null || !context.mounted) return;
        if (nomeGiaUsato(scelta.nome, ambienti.where((a) => a != ambiente).map((a) => a.nome))) {
          avvisaNomeGiaUsato(context, scelta.nome);
          return;
        }
        await eseguiModifica(
          context,
          ref,
          () => repo.aggiornaAmbiente(nomeOriginale: ambiente.nome, ambienteAggiornato: Ambiente(nome: scelta.nome)),
        );
      case AzioneCatalogo.elimina:
        final conferma = await chiediConferma(
          context,
          titolo: 'Eliminare "${ambiente.nome}"?',
          messaggio: 'Nessuno spot usa questo ambiente.',
          conferma: 'Elimina',
        );
        if (!conferma || !context.mounted) return;
        await eseguiModifica(context, ref, () => repo.eliminaAmbiente(ambiente.nome), fatto: '"${ambiente.nome}" eliminato.');
      case AzioneCatalogo.nascondi || AzioneCatalogo.mostra:
        break;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ambienti = ref.watch(ambientiProvider);
    final spot = ref.watch(spotPerAmbienteProvider).value ?? const <String, int>{};
    final perCondizione = ref.watch(ambientiPerCondizioneProvider).value ?? const <int, List<String>>{};

    int condizioni(String ambiente) => perCondizione.values
        .where((nomi) => nomi.any((n) => n.toLowerCase() == ambiente.toLowerCase()))
        .length;

    return Scaffold(
      appBar: AppBar(title: const Text('Ambienti')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () => _nuovo(context, ref, ambienti.value ?? const []),
        icon: const Icon(Icons.add),
        label: const Text('Nuovo ambiente'),
      ),
      body: VistaAsincrona<List<Ambiente>>(
        valore: ambienti,
        riprova: () => ref.invalidate(ambientiProvider),
        dati: (elenco) {
          if (elenco.isEmpty) return const CatalogoVuoto('Nessun ambiente.');
          return ListView(
            padding: const EdgeInsets.only(bottom: 88),
            children: [
              for (final a in elenco)
                VoceCatalogo(
                  key: ValueKey('ambiente-${a.nome}'),
                  leading: const Icon(Icons.water_outlined),
                  titolo: a.nome,
                  righe: [
                    '${_spot(spot[a.nome] ?? 0)} · '
                        '${condizioni(a.nome) == 1 ? '1 condizione' : '${condizioni(a.nome)} condizioni'}',
                  ],
                  etichettaModifica: 'Rinomina',
                  puoNascondere: false,
                  eliminabile: (spot[a.nome] ?? 0) == 0,
                  onAzione: (azione) => _azione(context, ref, a, azione, elenco),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => SpotFiltratiScreen(
                      titolo: a.nome,
                      // Gli ambienti non distinguono maiuscole e minuscole.
                      filtro: (s) => s.ambiente.toLowerCase() == a.nome.toLowerCase(),
                    ),
                  )),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Nome del nuovo ambiente e, facoltativo, l'ambiente da cui copiare le
/// condizioni da proporre nel modulo della pescata.
class _NuovoAmbiente extends StatefulWidget {
  const _NuovoAmbiente({required this.ambienti});

  final List<Ambiente> ambienti;

  @override
  State<_NuovoAmbiente> createState() => _NuovoAmbienteState();
}

class _NuovoAmbienteState extends State<_NuovoAmbiente> {
  final _nome = TextEditingController();
  String? _copiaDa;
  bool _nomeVuoto = false;

  @override
  void dispose() {
    _nome.dispose();
    super.dispose();
  }

  void _conferma() {
    final nome = _nome.text.trim();
    if (nome.isEmpty) {
      setState(() => _nomeVuoto = true);
      return;
    }
    Navigator.of(context).pop((nome: nome, copiaDa: _copiaDa));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Nuovo ambiente'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _nome,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: 'Nome',
              errorText: _nomeVuoto ? 'Scrivi un nome' : null,
            ),
          ),
          const SizedBox(height: 16),
          DropdownMenu<String?>(
            expandedInsets: EdgeInsets.zero,
            label: const Text('Condizioni come'),
            helperText: 'Le condizioni da proporre nelle pescate',
            initialSelection: null,
            dropdownMenuEntries: [
              const DropdownMenuEntry(value: null, label: 'Nessuna'),
              for (final a in widget.ambienti) DropdownMenuEntry(value: a.nome, label: a.nome),
            ],
            onSelected: (v) => setState(() => _copiaDa = v),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Annulla')),
        FilledButton(onPressed: _conferma, child: const Text('Aggiungi')),
      ],
    );
  }
}

/// Spot di una categoria o di un ambiente ([filtro]); toccando uno spot si
/// apre il suo modulo. Osserva l'elenco degli spot, quindi dopo una
/// modifica (anche di categoria o ambiente) si aggiorna da solo.
class SpotFiltratiScreen extends ConsumerWidget {
  const SpotFiltratiScreen({super.key, required this.titolo, required this.filtro});

  final String titolo;
  final bool Function(Spot) filtro;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final elenco = ref.watch(elencoSpotProvider);
    return Scaffold(
      appBar: AppBar(title: Text(titolo)),
      body: VistaAsincrona<List<Spot>>(
        valore: elenco,
        riprova: () => ref.invalidate(elencoSpotProvider),
        dati: (tutti) {
          final spot = tutti.where(filtro).toList();
          if (spot.isEmpty) return const CatalogoVuoto('Nessuno spot.');
          return ListView.separated(
            itemCount: spot.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final s = spot[i];
              return ListTile(
                title: Text(s.nome),
                subtitle: Text('${s.ambiente} · ${s.categoriaNome}'),
                trailing: s.battuto
                    ? const Tooltip(message: 'Battuto', child: Icon(Icons.check_circle_outline))
                    : null,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => ModificaSpotScreen(nome: s.nome)),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
