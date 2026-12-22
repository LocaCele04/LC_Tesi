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
import '../mappa/colori_mappa.dart' show coloriCategorie;
import '../widgets/colori.dart';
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
        const SizedBox(height: 8),
        _CategoriaEAmbiente(spot: spot),
        // Per primo il riepilogo: è ciò che si cerca più spesso aprendo uno
        // spot. L'elenco delle pescate, più lungo, sta in fondo.
        const _Titolo('Le tue pescate qui', Icons.bar_chart, StileSezione.verdeAcqua),
        _RiepilogoPescate(nome: spot.nome),
        if (spot.coordinate.isNotEmpty) ...[
          const SizedBox(height: 16),
          MappaDelTratto(spot: spot, onTocco: () => mostraSullaMappa(context, spot.nome)),
        ],
        const _Titolo('Informazioni', Icons.info_outline, StileSezione.azzurro),
        _Riquadro([
          _Riga('Voto', spot.voto == null ? 'Senza voto' : formattaNumero(spot.voto!)),
          _Riga('Difficoltà', spot.difficolta == null ? 'Non indicata' : etichettaDifficolta(spot.difficolta!)),
          _Riga(
            'Accessibilità',
            spot.accessibilita == Accessibilita.inaccessibile ? 'Al momento non accessibile' : 'Accessibile',
          ),
          if (spot.lunghezzaMetri != null) _Riga('Lunghezza', '${spot.lunghezzaMetri!.round()} m'),
          if (spot.coordinate.isNotEmpty) _RigaAltitudine(nome: spot.nome),
          if (spot.coordinate.isEmpty) const _Riga('Posizione', 'Nessun punto: meteo non disponibile'),
        ]),
        if (ostacoli.isNotEmpty) ...[
          const _Titolo('Punti complicati', Icons.warning_amber_outlined, StileSezione.ocra),
          Text(ostacoli, style: _testoLungo(context)),
        ],
        if (note.isNotEmpty) ...[
          const _Titolo('Note', Icons.sticky_note_2_outlined, StileSezione.lavanda),
          Text(note, style: _testoLungo(context)),
        ],
        if (parcheggio.isNotEmpty) ...[
          const _Titolo('Parcheggio', Icons.local_parking, StileSezione.azzurro),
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

/// Testo di più righe (punti complicati, note): un po' più di interlinea.
TextStyle? _testoLungo(BuildContext context) => Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.45);

/// Categoria e ambiente in due etichette: la categoria nel suo colore della
/// mappa (lo stesso di Dove nelle statistiche), l'ambiente in grigio.
class _CategoriaEAmbiente extends ConsumerWidget {
  const _CategoriaEAmbiente({required this.spot});

  final Spot spot;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tutti = ref.watch(elencoSpotProvider).value ?? const <Spot>[];
    final colore = coloreDiCategoria(spot.categoriaNome, coloriCategorie(tutti.map((s) => s.categoriaNome)));
    final grigio = Theme.of(context).colorScheme.outline;
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: [
        _Etichetta(spot.categoriaNome, colore ?? grigio),
        _Etichetta(spot.ambiente, grigio),
      ],
    );
  }
}

class _Etichetta extends StatelessWidget {
  const _Etichetta(this.testo, this.colore);

  final String testo;
  final Color colore;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: fondoDi(colore), borderRadius: BorderRadius.circular(8)),
        child: Text(testo, style: Theme.of(context).textTheme.labelLarge?.copyWith(color: testoDi(colore))),
      );
}

/// Righe in un riquadro bianco, separate da una linea sottile.
class _Riquadro extends StatelessWidget {
  const _Riquadro(this.righe);

  final List<Widget> righe;

  @override
  Widget build(BuildContext context) {
    final colori = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(color: colori.surfaceContainerLowest, borderRadius: BorderRadius.circular(14)),
      child: Column(
        children: [
          for (var i = 0; i < righe.length; i++) ...[
            if (i > 0) Divider(height: 1, color: colori.outlineVariant.withValues(alpha: 0.5)),
            righe[i],
          ],
        ],
      ),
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
      // Tre riquadri, uno per dato: su una riga sola il totale delle
      // catture sembrava riferito all'ultima giornata.
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: _Dato('Pescate', testoPescate(riepilogo))),
            const SizedBox(width: 8),
            Expanded(child: _Dato('Catture in tutto', '${riepilogo.catture}', evidenziato: true)),
            const SizedBox(width: 8),
            Expanded(child: _Dato('Ultima giornata', formattaDataBreve(riepilogo.ultima!))),
          ],
        ),
      );
    });
  }
}

/// Un dato del riepilogo nel suo riquadro bianco: il valore sopra, cosa è
/// sotto.
class _Dato extends StatelessWidget {
  const _Dato(this.etichetta, this.valore, {this.evidenziato = false});

  final String etichetta;
  final String valore;

  /// Le catture: nel verde del tema.
  final bool evidenziato;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: tema.colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            valore,
            style: tema.textTheme.titleMedium?.copyWith(
              color: evidenziato ? tema.colorScheme.primary : null,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(etichetta, style: tema.textTheme.bodySmall),
        ],
      ),
    );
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
        const _Titolo('Elenco delle pescate', Icons.format_list_bulleted, StileSezione.verdeAcqua),
        for (final p in pescate)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(_conIniziale(formattaData(p.data))),
            // Il pallino nel colore della fascia, come nell'elenco delle pescate
            subtitle: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  margin: const EdgeInsets.only(right: 6),
                  decoration: BoxDecoration(color: coloreFascia(p.fasciaOraria), shape: BoxShape.circle),
                ),
                Text(etichettaFascia(p.fasciaOraria)),
              ],
            ),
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

/// Titolo di una sezione della scheda, con la sua icona colorata come nelle
/// statistiche.
class _Titolo extends StatelessWidget {
  const _Titolo(this.testo, this.icona, this.tinta);

  final String testo;
  final IconData icona;
  final (Color, Color) tinta;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: TitoloSezione(testo, StileSezione.di(icona, tinta)),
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
      padding: const EdgeInsets.symmetric(vertical: 11),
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
        padding: const EdgeInsets.symmetric(vertical: 11),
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
