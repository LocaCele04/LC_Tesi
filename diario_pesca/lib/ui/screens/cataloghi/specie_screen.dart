import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/catalogo/caratteristica.dart';
import '../../../models/catalogo/specie.dart';
import '../../state/catalogo_state.dart';
import '../../state/cataloghi_state.dart';
import '../../state/dipendenze.dart';
import '../../widgets/dialoghi.dart';
import '../../widgets/vista_asincrona.dart';
import 'comuni_cataloghi.dart';

/// "1 caratteristica", "3 obiettivi"…
String _conteggio(int n, String singolare, String plurale) => n == 1 ? '1 $singolare' : '$n $plurale';

/// Catalogo delle specie. Toccando una specie si aprono le sue
/// caratteristiche (es. "Over 30" per la trota).
class SpecieScreen extends ConsumerWidget {
  const SpecieScreen({super.key});

  Future<void> _nuova(BuildContext context, WidgetRef ref, List<Specie> specie) async {
    final scelta = await chiediNomeETesto(
      context,
      titolo: 'Nuova specie',
      etichettaTesto: 'Informazioni (facoltative)',
      conferma: 'Aggiungi',
    );
    if (scelta == null || !context.mounted) return;
    if (nomeGiaUsato(scelta.nome, specie.map((s) => s.nome))) {
      avvisaNomeGiaUsato(context, scelta.nome);
      return;
    }
    await eseguiModifica(
      context,
      ref,
      () => ref
          .read(catalogoRepositoryProvider)
          .inserisciSpecie(Specie(nome: scelta.nome, informazioni: scelta.testo)),
      fatto: 'Specie "${scelta.nome}" aggiunta.',
    );
  }

  Future<void> _azione(
    BuildContext context,
    WidgetRef ref,
    Specie specie,
    AzioneCatalogo azione,
    List<Specie> tutte,
  ) async {
    final repo = ref.read(catalogoRepositoryProvider);
    switch (azione) {
      case AzioneCatalogo.modifica:
        final scelta = await chiediNomeETesto(
          context,
          titolo: 'Modifica specie',
          etichettaTesto: 'Informazioni (facoltative)',
          nome: specie.nome,
          testo: specie.informazioni,
        );
        if (scelta == null || !context.mounted) return;
        if (nomeGiaUsato(scelta.nome, tutte.where((s) => s.nome != specie.nome).map((s) => s.nome))) {
          avvisaNomeGiaUsato(context, scelta.nome);
          return;
        }
        // Il nuovo nome passa da solo a pescate, caratteristiche e obiettivi
        // (ON UPDATE CASCADE).
        await eseguiModifica(
          context,
          ref,
          () => repo.aggiornaSpecie(
            nomeOriginale: specie.nome,
            specieAggiornata: Specie(nome: scelta.nome, informazioni: scelta.testo, attiva: specie.attiva),
          ),
        );
      case AzioneCatalogo.nascondi || AzioneCatalogo.mostra:
        final attiva = azione == AzioneCatalogo.mostra;
        await eseguiModifica(
          context,
          ref,
          () => repo.impostaSpecieAttiva(specie.nome, attiva),
          fatto: attiva ? '"${specie.nome}" di nuovo nei moduli.' : '"${specie.nome}" nascosta.',
        );
      case AzioneCatalogo.elimina:
        final caratteristiche = (ref.read(tutteCaratteristicheProvider).value ?? const <Caratteristica>[])
            .where((c) => c.specieNome == specie.nome)
            .length;
        // Letti al momento: nessuna schermata tiene aperto questo conteggio.
        final obiettivi = (await repo.obiettiviPerSpecie())[specie.nome] ?? 0;
        if (!context.mounted) return;
        final anche = [
          if (caratteristiche > 0) _conteggio(caratteristiche, 'caratteristica', 'caratteristiche'),
          if (obiettivi > 0) _conteggio(obiettivi, 'obiettivo', 'obiettivi'),
        ];
        final conferma = await chiediConferma(
          context,
          titolo: 'Eliminare "${specie.nome}"?',
          messaggio: 'La specie non compare in nessuna pescata.'
              '${anche.isEmpty ? '' : ' Vengono eliminati anche: ${anche.join(' e ')}.'}',
          conferma: 'Elimina',
        );
        if (!conferma || !context.mounted) return;
        await eseguiModifica(context, ref, () => repo.eliminaSpecie(specie.nome), fatto: '"${specie.nome}" eliminata.');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final specie = ref.watch(specieProvider);
    final usi = ref.watch(pescatePerSpecieProvider).value ?? const <String, int>{};
    final caratteristiche = ref.watch(tutteCaratteristicheProvider).value ?? const <Caratteristica>[];

    return Scaffold(
      appBar: AppBar(title: const Text('Specie e caratteristiche')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () => _nuova(context, ref, specie.value ?? const []),
        icon: const Icon(Icons.add),
        label: const Text('Nuova specie'),
      ),
      body: VistaAsincrona<List<Specie>>(
        valore: specie,
        riprova: () => ref.invalidate(specieProvider),
        dati: (elenco) {
          if (elenco.isEmpty) return const CatalogoVuoto('Nessuna specie nel catalogo.');
          Widget riga(Specie s) {
            final n = usi[s.nome] ?? 0;
            final car = caratteristiche.where((c) => c.specieNome == s.nome).length;
            return VoceCatalogo(
              key: ValueKey('specie-${s.nome}'),
              leading: const Icon(Icons.set_meal_outlined),
              titolo: s.nome,
              righe: [
                [_conteggio(car, 'caratteristica', 'caratteristiche'), testoUtilizzo(n)].join(' · '),
                s.informazioni ?? '',
              ],
              nascosta: !s.attiva,
              eliminabile: n == 0,
              onAzione: (a) => _azione(context, ref, s, a, elenco),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => CaratteristicheScreen(specieNome: s.nome)),
              ),
            );
          }

          final nascoste = elenco.where((s) => !s.attiva).toList();
          return ListView(
            padding: const EdgeInsets.only(bottom: 88),
            children: [
              for (final s in elenco.where((s) => s.attiva)) riga(s),
              if (nascoste.isNotEmpty) ...[
                const IntestazioneCatalogo('Nascoste'),
                for (final s in nascoste) riga(s),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// Caratteristiche di una specie: si registrano nelle catture (quante
/// trote "Over 30") e negli obiettivi.
class CaratteristicheScreen extends ConsumerWidget {
  const CaratteristicheScreen({super.key, required this.specieNome});

  final String specieNome;

  Future<void> _nuova(BuildContext context, WidgetRef ref, List<Caratteristica> esistenti) async {
    final scelta = await chiediNomeETesto(context, titolo: 'Nuova caratteristica', conferma: 'Aggiungi');
    if (scelta == null || !context.mounted) return;
    if (nomeGiaUsato(scelta.nome, esistenti.map((c) => c.nome))) {
      avvisaNomeGiaUsato(context, scelta.nome);
      return;
    }
    await eseguiModifica(
      context,
      ref,
      () => ref.read(catalogoRepositoryProvider).salvaCaratteristica(
            Caratteristica(specieNome: specieNome, nome: scelta.nome, descrizione: scelta.testo),
          ),
      fatto: 'Caratteristica "${scelta.nome}" aggiunta.',
    );
  }

  Future<void> _azione(
    BuildContext context,
    WidgetRef ref,
    Caratteristica car,
    AzioneCatalogo azione,
    List<Caratteristica> esistenti,
  ) async {
    final repo = ref.read(catalogoRepositoryProvider);
    switch (azione) {
      case AzioneCatalogo.modifica:
        final scelta = await chiediNomeETesto(
          context,
          titolo: 'Modifica caratteristica',
          nome: car.nome,
          testo: car.descrizione,
        );
        if (scelta == null || !context.mounted) return;
        if (nomeGiaUsato(scelta.nome, esistenti.where((c) => c.id != car.id).map((c) => c.nome))) {
          avvisaNomeGiaUsato(context, scelta.nome);
          return;
        }
        await eseguiModifica(
          context,
          ref,
          () => repo.salvaCaratteristica(Caratteristica(
            id: car.id,
            specieNome: car.specieNome,
            nome: scelta.nome,
            descrizione: scelta.testo,
            attiva: car.attiva,
          )),
        );
      case AzioneCatalogo.nascondi || AzioneCatalogo.mostra:
        final attiva = azione == AzioneCatalogo.mostra;
        await eseguiModifica(
          context,
          ref,
          () => repo.impostaCaratteristicaAttiva(car.id!, attiva),
          fatto: attiva ? '"${car.nome}" di nuovo nei moduli.' : '"${car.nome}" nascosta.',
        );
      case AzioneCatalogo.elimina:
        final obiettivi = (await repo.obiettiviPerCaratteristica())[car.id] ?? 0;
        if (!context.mounted) return;
        final conferma = await chiediConferma(
          context,
          titolo: 'Eliminare "${car.nome}"?',
          messaggio: 'La caratteristica non compare in nessuna pescata.'
              '${obiettivi == 0 ? '' : ' Viene eliminato anche ${_conteggio(obiettivi, 'obiettivo', 'obiettivi')} che la riguarda.'}',
          conferma: 'Elimina',
        );
        if (!conferma || !context.mounted) return;
        await eseguiModifica(context, ref, () => repo.eliminaCaratteristica(car.id!), fatto: '"${car.nome}" eliminata.');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tutte = ref.watch(tutteCaratteristicheProvider);
    final usi = ref.watch(pescatePerCaratteristicaProvider).value ?? const <int, int>{};

    return Scaffold(
      appBar: AppBar(title: Text(specieNome)),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () => _nuova(
          context,
          ref,
          [...?tutte.value?.where((c) => c.specieNome == specieNome)],
        ),
        icon: const Icon(Icons.add),
        label: const Text('Nuova caratteristica'),
      ),
      body: VistaAsincrona<List<Caratteristica>>(
        valore: tutte,
        riprova: () => ref.invalidate(tutteCaratteristicheProvider),
        dati: (tutte) {
          final elenco = tutte.where((c) => c.specieNome == specieNome).toList();
          if (elenco.isEmpty) {
            return const CatalogoVuoto(
              'Nessuna caratteristica per questa specie.\n'
              'Una caratteristica (es. "Over 30") permette di contare le catture che la hanno.',
            );
          }
          Widget riga(Caratteristica c) {
            final n = usi[c.id] ?? 0;
            return VoceCatalogo(
              key: ValueKey('caratteristica-${c.id}'),
              titolo: c.nome,
              righe: [c.descrizione ?? '', testoUtilizzo(n)],
              nascosta: !c.attiva,
              eliminabile: n == 0,
              onAzione: (a) => _azione(context, ref, c, a, elenco),
            );
          }

          final nascoste = elenco.where((c) => !c.attiva).toList();
          return ListView(
            padding: const EdgeInsets.only(bottom: 88),
            children: [
              for (final c in elenco.where((c) => c.attiva)) riga(c),
              if (nascoste.isNotEmpty) ...[
                const IntestazioneCatalogo('Nascoste'),
                for (final c in nascoste) riga(c),
              ],
            ],
          );
        },
      ),
    );
  }
}
