import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/enums.dart';
import '../../models/pescate/pescata.dart';
import '../../models/territorio/spot.dart';
import '../mappa/mappa_del_tratto.dart';
import '../state/mappa_state.dart';
import '../state/pescate_state.dart';
import '../state/scheda_spot_state.dart';
import '../state/spot_state.dart';
import '../widgets/etichette.dart';
import '../widgets/vista_asincrona.dart';
import 'modulo_spot_screen.dart';
import 'registra_pescata_screen.dart';
import 'scheda_pescata_screen.dart';

/// Scheda di uno spot, in sola lettura: i suoi dati e le pescate fatte lì.
/// Da qui si registra una pescata nello spot o si apre la modifica.
class SchedaSpotScreen extends ConsumerStatefulWidget {
  const SchedaSpotScreen({super.key, required this.nome});

  final String nome;

  @override
  ConsumerState<SchedaSpotScreen> createState() => _SchedaSpotScreenState();
}

class _SchedaSpotScreenState extends ConsumerState<SchedaSpotScreen> {
  /// Nome attuale: cambia se lo spot viene rinominato dalla modifica.
  late String _nome = widget.nome;

  Future<void> _modifica() async {
    final navigatore = Navigator.of(context);
    final salvato = await navigatore.push<Spot>(
      MaterialPageRoute(builder: (_) => ModificaSpotScreen(nome: _nome)),
    );
    if (!mounted) return;
    if (salvato != null) {
      if (salvato.nome != _nome) setState(() => _nome = salvato.nome);
      return;
    }
    // Uscita senza salvare, oppure spot eliminato: in quel caso la scheda
    // non ha più niente da mostrare e si chiude.
    final ancora = await ref.read(dettaglioSpotProvider(_nome).future);
    if (ancora == null && mounted) navigatore.pop();
  }

  void _registraPescata(Spot spot) => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => RegistraPescataScreen(spotIniziale: (nome: spot.nome, ambiente: spot.ambiente)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final dettaglio = ref.watch(dettaglioSpotProvider(_nome));
    final spot = dettaglio.value;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Spot'),
        actions: [
          if (spot != null)
            IconButton(tooltip: 'Modifica', onPressed: _modifica, icon: const Icon(Icons.edit_outlined)),
        ],
      ),
      floatingActionButton: spot == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _registraPescata(spot),
              icon: const Icon(Icons.add),
              label: const Text('Registra pescata qui'),
            ),
      body: VistaAsincrona<Spot?>(
        valore: dettaglio,
        riprova: () => ref.invalidate(dettaglioSpotProvider(_nome)),
        dati: (spot) => spot == null
            ? const Center(child: Text('Lo spot non esiste più.'))
            : _Contenuto(spot: spot),
      ),
    );
  }
}

class _Contenuto extends StatelessWidget {
  const _Contenuto({required this.spot});

  final Spot spot;

  @override
  Widget build(BuildContext context) {
    final testo = Theme.of(context).textTheme;
    final ostacoli = spot.noteOstacoli?.trim() ?? '';
    final note = spot.note?.trim() ?? '';
    final parcheggio = spot.linkParcheggio?.trim() ?? '';

    return ListView(
      // Spazio in fondo per il pulsante "Registra pescata qui".
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: [
        Text(spot.nome, style: testo.headlineSmall),
        const SizedBox(height: 4),
        Text('${spot.categoriaNome} · ${spot.ambiente}', style: testo.titleMedium),
        // Per primo il riepilogo: è ciò che si cerca più spesso aprendo uno
        // spot. L'elenco delle pescate, più lungo, sta in fondo.
        const _Titolo('Le tue pescate qui'),
        _RiepilogoPescate(nome: spot.nome),
        if (spot.coordinate.isNotEmpty) ...[
          const SizedBox(height: 16),
          MappaDelTratto(spot: spot, onTocco: () => mostraSullaMappa(context, spot.nome)),
        ],
        const _Titolo('Informazioni'),
        _Riga('Voto', spot.voto == null ? 'Senza voto' : formattaNumero(spot.voto!)),
        _Riga('Difficoltà', spot.difficolta == null ? 'Non indicata' : etichettaDifficolta(spot.difficolta!)),
        _Riga(
          'Accessibilità',
          spot.accessibilita == Accessibilita.inaccessibile ? 'Al momento non accessibile' : 'Accessibile',
        ),
        if (spot.lunghezzaMetri != null) _Riga('Lunghezza', '${spot.lunghezzaMetri!.round()} m'),
        if (spot.coordinate.isNotEmpty) _RigaAltitudine(nome: spot.nome),
        if (spot.coordinate.isEmpty) const _Riga('Posizione', 'Nessun punto: meteo non disponibile'),
        if (ostacoli.isNotEmpty) ...[
          const _Titolo('Punti complicati'),
          Text(ostacoli),
        ],
        if (note.isNotEmpty) ...[
          const _Titolo('Note'),
          Text(note),
        ],
        if (parcheggio.isNotEmpty) ...[
          const _Titolo('Parcheggio'),
          Row(
            children: [
              Expanded(child: SelectableText(parcheggio)),
              IconButton(
                tooltip: 'Copia il link',
                icon: const Icon(Icons.copy_outlined),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: parcheggio));
                  ScaffoldMessenger.of(context)
                    ..clearSnackBars()
                    ..showSnackBar(const SnackBar(content: Text('Link copiato')));
                },
              ),
            ],
          ),
        ],
        _ElencoPescate(nome: spot.nome),
      ],
    );
  }
}

/// Chiede alla mappa grande di centrarsi sullo spot e torna alla schermata
/// principale, che apre la sezione Mappa (vedi [spotDaMostrareProvider]).
void mostraSullaMappa(BuildContext context, String nome) {
  ProviderScope.containerOf(context, listen: false).read(spotDaMostrareProvider.notifier).mostra(nome);
  Navigator.of(context).popUntil((route) => route.isFirst);
}

/// Le tre righe del riepilogo, una per dato: su una riga sola il totale
/// delle catture sembrava riferito all'ultima giornata.
class _RiepilogoPescate extends ConsumerWidget {
  const _RiepilogoPescate({required this.nome});

  final String nome;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pescate = ref.watch(pescateDelloSpotProvider(nome));
    final totali = ref.watch(totaliCattureProvider).value ?? const <int, int>{};
    return sezioneAsincrona<List<Pescata>>(pescate, (pescate) {
      if (pescate.isEmpty) return const Text('Non ci hai ancora pescato.');
      final riepilogo = RiepilogoPescate.da(pescate, totali);
      return Column(
        children: [
          _Riga('Pescate', testoPescate(riepilogo)),
          _Riga('Ultima giornata', _conIniziale(formattaData(riepilogo.ultima!))),
          _Riga('Catture in tutto', '${riepilogo.catture}'),
        ],
      );
    });
  }
}

/// Elenco delle pescate nello spot, in fondo alla scheda; ognuna si apre.
/// Non compare se nello spot non hai mai pescato.
class _ElencoPescate extends ConsumerWidget {
  const _ElencoPescate({required this.nome});

  final String nome;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pescate = ref.watch(pescateDelloSpotProvider(nome)).value ?? const <Pescata>[];
    final totali = ref.watch(totaliCattureProvider).value ?? const <int, int>{};
    if (pescate.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _Titolo('Elenco delle pescate'),
        for (final p in pescate)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(_conIniziale(formattaData(p.data))),
            subtitle: Text(etichettaFascia(p.fasciaOraria)),
            trailing: Text(_catture(totali[p.id] ?? 0)),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => SchedaPescataScreen(id: p.id!)),
            ),
          ),
      ],
    );
  }
}

/// Numero di pescate, con le giornate solo se sono meno (più tratti lo
/// stesso giorno): es. "5" oppure "5 in 4 giornate".
String testoPescate(RiepilogoPescate r) {
  if (r.giornate == r.pescate) return '${r.pescate}';
  return '${r.pescate} in ${r.giornate == 1 ? '1 giornata' : '${r.giornate} giornate'}';
}

String _catture(int n) => n == 1 ? '1 cattura' : '$n catture';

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

/// Altitudine dello spot, calcolata dal modello del terreno la prima volta
/// che si apre la scheda; non si scrive a mano, come la lunghezza.
class _RigaAltitudine extends ConsumerWidget {
  const _RigaAltitudine({required this.nome});

  final String nome;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final altitudine = ref.watch(altitudineSpotProvider(nome));
    final piccolo = Theme.of(context).textTheme.bodySmall;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 120, child: Text('Altitudine', style: piccolo)),
          Expanded(
            child: switch (altitudine) {
              AsyncData(:final value) => value == null
                  ? const Text('Non disponibile')
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(testoAltitudine(value.altitudine, value.minima, value.massima)),
                        Text('Dal modello del terreno EU-DEM (Copernicus)', style: piccolo),
                      ],
                    ),
              AsyncError() => Row(
                  children: [
                    const Expanded(child: Text('Non calcolata: serve internet')),
                    TextButton(
                      onPressed: () => ref.invalidate(altitudineSpotProvider(nome)),
                      child: const Text('Riprova'),
                    ),
                  ],
                ),
              _ => const Text('Calcolo…'),
            },
          ),
        ],
      ),
    );
  }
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
