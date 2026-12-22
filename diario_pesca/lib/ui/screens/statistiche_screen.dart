import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/enums.dart';
import '../../models/statistiche/filtro_statistiche.dart';
import '../../models/statistiche/risultati_statistiche.dart';
import '../../repositories/catalogo_repository.dart' show nomeCondizioneMeteo;
import '../mappa/colori_mappa.dart' show coloriCategorie;
import '../state/catalogo_state.dart';
import '../state/dipendenze.dart';
import '../state/obiettivi_state.dart';
import '../state/spot_state.dart';
import '../state/statistiche_state.dart';
import '../widgets/colori.dart';
import '../widgets/etichette.dart';
import '../widgets/filtri.dart';
import '../widgets/spiegazione_meteo.dart';
import '../widgets/vista_asincrona.dart';
import 'assistente_screen.dart';
import 'obiettivi_screen.dart';
import 'scheda_spot_screen.dart';

/// Sezione Statistiche: un menu di schede che portano alle pagine.
///
/// * **Panoramica**: riepilogo, catture per specie e andamento mese per
///   mese, solo dati reali;
/// * **Dove**: classifiche di categorie e spot;
/// * **Quando**: classifiche per fascia oraria, meteo e meteo osservato;
/// * **Condizioni**: classifiche per le condizioni indicate nelle pescate;
/// * **Assistente**: domande al diario in italiano ([AssistenteScreen]);
/// * **Obiettivi**: i traguardi dell'anno ([ObiettiviScreen]).
///
/// Le tre pagine di statistiche hanno in cima lo stesso filtro, condiviso:
/// scelto in una vale anche nelle altre. Qui, se c'è un filtro attivo, una
/// riga lo ricorda e lo azzera.
///
/// L'unità è la giornata di pesca. Con una o più specie scelte una cattura
/// vale per media e cappotti solo se la sua specie si cercava in quella
/// pescata; le altre si contano a parte (vedi `StatisticheService`).
class StatisticheScreen extends ConsumerWidget {
  const StatisticheScreen({super.key});

  void _apri(BuildContext context, Widget pagina) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => pagina));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filtro = ref.watch(filtroStatisticheProvider);
    final annoInCorso = ref.watch(orologioProvider)().year;
    // I numeri delle schede: si vedono appena pronti, senza attesa
    final riepilogo = ref.watch(datiStatisticheProvider).value?.riepilogo;
    final obiettivi = ref.watch(obiettiviAnnoProvider(annoInCorso)).value;
    final testo = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Statistiche')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          if (!filtro.vuoto)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  const Icon(Icons.filter_alt_outlined, size: 18),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Filtri attivi: ${_descriviFiltro(ref, filtro)}',
                      style: testo.bodyMedium,
                    ),
                  ),
                  TextButton(
                    onPressed: ref.read(filtroStatisticheProvider.notifier).azzera,
                    child: const Text('Azzera'),
                  ),
                ],
              ),
            ),
          _VoceMenu(
            stile: StileSezione.di(Icons.insights_outlined, StileSezione.verdeAcqua),
            titolo: 'Panoramica',
            descrizione: 'Riepilogo, specie e andamento nel tempo',
            dato: riepilogo == null
                ? null
                : '${riepilogo.giornate} ${riepilogo.giornate == 1 ? 'giornata' : 'giornate'} · '
                    '${riepilogo.catture} ${riepilogo.catture == 1 ? 'cattura' : 'catture'}',
            onTap: () => _apri(context, const PanoramicaScreen()),
          ),
          _VoceMenu(
            stile: StileSezione.di(Icons.place_outlined, StileSezione.verde),
            titolo: 'Dove',
            descrizione: 'Classifiche di categorie e spot',
            onTap: () => _apri(context, const DoveScreen()),
          ),
          _VoceMenu(
            stile: StileSezione.di(Icons.wb_cloudy_outlined, StileSezione.azzurro),
            titolo: 'Quando',
            descrizione: 'Fascia oraria, meteo, pioggia, pressione, vento e temperatura',
            onTap: () => _apri(context, const QuandoScreen()),
          ),
          _VoceMenu(
            stile: StileSezione.di(Icons.water_drop_outlined, StileSezione.acqua),
            titolo: 'Condizioni',
            descrizione: 'Le condizioni che indichi nelle pescate, come il livello dell\'acqua',
            onTap: () => _apri(context, const CondizioniScreen()),
          ),
          _VoceMenu(
            stile: StileSezione.di(Icons.auto_awesome_outlined, StileSezione.lavanda),
            titolo: 'Assistente',
            descrizione: 'Fai una domanda al tuo diario',
            onTap: () => _apri(context, const AssistenteScreen()),
          ),
          _VoceMenu(
            stile: StileSezione.di(Icons.flag_outlined, StileSezione.ocra),
            titolo: 'Obiettivi',
            descrizione: 'I traguardi dell\'anno',
            // Sempre l'anno in corso, qualunque sia il filtro
            dato: obiettivi == null
                ? null
                : obiettivi.isEmpty
                    ? 'Nessun obiettivo per il $annoInCorso'
                    : '$annoInCorso: ${obiettivi.where((p) => p.raggiunto).length} di ${obiettivi.length} '
                        '${obiettivi.length == 1 ? 'raggiunto' : 'raggiunti'}',
            onTap: () => _apri(context, const ObiettiviScreen()),
          ),
        ],
      ),
    );
  }
}

/// Il filtro in parole, per la riga del menu: "2025, Torrente, Trota".
String _descriviFiltro(WidgetRef ref, FiltroStatistiche filtro) => [
      if (filtro.anno != null) '${filtro.anno}',
      ?filtro.ambiente,
      ?filtro.categoria,
      ...filtro.specieOrdinate,
      ..._nomiCaratteristiche(ref, filtro),
    ].join(', ');

/// Una scheda del menu: icona nel suo quadratino colorato, titolo, cosa
/// c'è dentro e, se c'è, un dato nel colore della scheda.
class _VoceMenu extends StatelessWidget {
  const _VoceMenu({
    required this.stile,
    required this.titolo,
    required this.descrizione,
    this.dato,
    required this.onTap,
  });

  final StileSezione stile;
  final String titolo;
  final String descrizione;
  final String? dato;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      color: tema.colorScheme.surfaceContainerLowest,
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              IconaSezione(stile, lato: 44, raggio: 14),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(titolo, style: tema.textTheme.titleMedium),
                    const SizedBox(height: 2),
                    Text(descrizione, style: tema.textTheme.bodySmall),
                    if (dato != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        dato!,
                        style: tema.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600, color: stile.colore),
                      ),
                    ],
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}

/// Pagina di statistiche: il filtro condiviso in cima e sotto il
/// [contenuto], costruito con i dati del filtro. Senza pescate (o senza
/// pescate nel filtro) lo dice. [azioni] vanno nella barra in alto.
class _PaginaStatistiche extends ConsumerWidget {
  const _PaginaStatistiche({required this.titolo, required this.contenuto, this.azioni = const []});

  final String titolo;
  final List<Widget> Function(BuildContext context, WidgetRef ref, DatiStatistiche dati) contenuto;
  final List<Widget> azioni;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dati = ref.watch(datiStatisticheProvider);
    final filtro = ref.watch(filtroStatisticheProvider);
    return Scaffold(
      appBar: AppBar(title: Text(titolo), actions: azioni),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          const _Filtro(),
          const SizedBox(height: 12),
          sezioneAsincrona<DatiStatistiche>(dati, (d) {
            if (d.riepilogo.giornate == 0 && d.riepilogo.catture == 0) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 32),
                child: Text(
                  filtro.vuoto ? 'Nessuna pescata registrata.' : 'Nessuna pescata con questi filtri.',
                  textAlign: TextAlign.center,
                ),
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: contenuto(context, ref, d),
            );
          }),
        ],
      ),
    );
  }
}

/// La "i" nella barra in alto di Dove e Quando: la spiegazione delle
/// classifiche, con l'interruttore della correzione per il voto.
class _InfoClassifiche extends StatelessWidget {
  const _InfoClassifiche();

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'Come si leggono le classifiche',
        icon: const Icon(Icons.info_outline),
        onPressed: () => _spiegaClassifiche(context),
      );
}

/// Panoramica: riepilogo, catture per specie e andamento mese per mese.
/// Solo dati reali, senza stima.
class PanoramicaScreen extends StatelessWidget {
  const PanoramicaScreen({super.key});

  @override
  Widget build(BuildContext context) => _PaginaStatistiche(
        titolo: 'Panoramica',
        contenuto: (context, ref, d) {
          final filtro = ref.watch(filtroStatisticheProvider);
          return [
            _Riepilogo(dati: d, filtro: filtro, caratteristiche: _nomiCaratteristiche(ref, filtro)),
            _Titolo('Specie', _stileSpecie),
            _Specie(d.specie),
            _Titolo('Andamento nel tempo', _stileAndamento),
            _Andamento(d.andamento, oggi: ref.watch(orologioProvider)()),
          ];
        },
      );
}

/// Dove: classifiche di categorie e spot, con la stima.
class DoveScreen extends StatelessWidget {
  const DoveScreen({super.key});

  @override
  Widget build(BuildContext context) => _PaginaStatistiche(
        titolo: 'Dove',
        azioni: const [_InfoClassifiche()],
        contenuto: (context, ref, d) {
          // I colori delle categorie sono quelli della mappa, calcolati su
          // tutte le categorie: una categoria ha sempre lo stesso colore.
          final colori = coloriCategorie([for (final c in ref.watch(categorieProvider).value ?? const []) c.nome]);
          Color? coloreCategoria(String? nome) {
            final c = nome == null ? null : colori[nome.trim().toLowerCase()];
            return c == null ? null : attenuato(c);
          }

          final categoriaDello = {
            for (final s in ref.watch(elencoSpotProvider).value ?? const []) s.nome: s.categoriaNome,
          };
          return [
            _Titolo('Categorie', _stileCategorie, primo: true),
            _Classifica(
              d.perCategoria,
              coloreDi: coloreCategoria,
              // Toccando una categoria il filtro passa a quella.
              onTap: (c) => ref.read(filtroStatisticheProvider.notifier).scegliCategoria(c),
            ),
            _Titolo('Spot', _stileSpot),
            _Classifica(
              d.perSpot,
              massimo: 10,
              coloreDi: (nome) => coloreCategoria(categoriaDello[nome]),
              targhettaDi: (nome) => categoriaDello[nome],
              onTap: (nome) => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => SchedaSpotScreen(nome: nome)),
              ),
            ),
          ];
        },
      );
}

/// Quando: classifiche per fascia oraria e meteo, con la stima.
class QuandoScreen extends StatelessWidget {
  const QuandoScreen({super.key});

  @override
  Widget build(BuildContext context) => _PaginaStatistiche(
        titolo: 'Quando',
        azioni: const [_InfoClassifiche()],
        contenuto: (context, ref, d) => [
          _Titolo('Fascia oraria', _stileFascia, primo: true),
          _Classifica(
            // Le fasce nell'ordine della giornata, non per stima.
            d.perFascia,
            inOrdine: [for (final f in FasciaOraria.values) f.name],
            etichetta: (nome) => etichettaFascia(FasciaOraria.values.byName(nome)),
            coloreDi: (nome) => coloreFascia(FasciaOraria.values.byName(nome)),
          ),
          _Titolo('Meteo', _stileMeteo),
          const _SezioneMeteo(),
          _Titolo('Meteo osservato', _stileMeteoOsservato),
          const _ClassificaCondizione(meteo: true),
        ],
      );
}

/// Condizioni: le classifiche delle condizioni indicate nelle pescate,
/// tranne il Meteo osservato (che sta in Quando). Una alla volta, scelta da
/// un chip: le condizioni possono essere molte.
class CondizioniScreen extends StatelessWidget {
  const CondizioniScreen({super.key});

  @override
  Widget build(BuildContext context) => _PaginaStatistiche(
        titolo: 'Condizioni',
        azioni: const [_InfoClassifiche()],
        contenuto: (context, ref, d) => const [_ClassificaCondizione(meteo: false)],
      );
}

/// La classifica di una condizione: con [meteo] il Meteo osservato,
/// altrimenti quella scelta dal chip tra le altre. Sopra, quante uscite
/// hanno la condizione indicata.
class _ClassificaCondizione extends ConsumerWidget {
  const _ClassificaCondizione({required this.meteo});

  final bool meteo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final classifiche = ref.watch(condizioniStatisticheProvider);
    final scelta = ref.watch(condizioneSceltaProvider);
    final testo = Theme.of(context).textTheme;
    return sezioneAsincrona<List<ClassificaCondizione>>(classifiche, (tutte) {
      final candidate = [
        for (final c in tutte)
          if ((c.nome == nomeCondizioneMeteo) == meteo) c,
      ];
      if (candidate.isEmpty) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            meteo
                ? 'Non hai ancora indicato il meteo osservato in nessuna pescata.'
                : 'Non hai ancora indicato condizioni oltre al Meteo. Puoi crearne nei Cataloghi (per esempio il '
                    'livello o la trasparenza dell\'acqua) e indicarle quando registri una pescata.',
          ),
        );
      }
      final mostrata = candidate.firstWhere((c) => c.condizioneId == scelta, orElse: () => candidate.first);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!meteo) ...[
            Align(
              alignment: Alignment.centerLeft,
              child: ChipFiltro(
                etichetta: mostrata.nome,
                attivo: true,
                onTap: () async {
                  final nuova = await scegliUno<ClassificaCondizione>(
                    context,
                    titolo: 'Condizione',
                    tutti: null,
                    valori: candidate,
                    etichetta: (c) => c.nome,
                    attuale: mostrata,
                  );
                  final valore = nuova?.valore;
                  if (valore != null) ref.read(condizioneSceltaProvider.notifier).scegli(valore.condizioneId);
                },
              ),
            ),
            const SizedBox(height: 12),
          ],
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              'Indicata in ${mostrata.usciteConValore} '
              '${mostrata.usciteConValore == 1 ? 'uscita' : 'uscite'} su ${mostrata.usciteTotali} '
              'con questi filtri: le altre non contano.',
              style: testo.bodySmall,
            ),
          ),
          _Classifica(
            mostrata.medie,
            inOrdine: mostrata.valori,
            // I valori nell'ordine della scala, dal chiaro allo scuro; il
            // Meteo osservato dal sole (ocra) alla pioggia (blu grigio).
            coloreDi: _coloriInOrdine(
              mostrata.valori,
              meteo ? meteoBello : neutroChiaro,
              meteo ? meteoBrutto : neutroScuro,
            ),
          ),
        ],
      );
    });
  }
}

/// Titolo di una sezione delle statistiche, con la sua icona colorata.
class _Titolo extends StatelessWidget {
  const _Titolo(this.testo, this.stile, {this.primo = false});

  final String testo;
  final StileSezione stile;
  final bool primo;

  @override
  Widget build(BuildContext context) => TitoloSezione(testo, stile, primo: primo);
}

final _stileSpecie = StileSezione.di(Icons.set_meal_outlined, StileSezione.verdeAcqua);
final _stileAndamento = StileSezione.di(Icons.show_chart, StileSezione.azzurro);
final _stileCategorie = StileSezione.di(Icons.folder_outlined, StileSezione.verde);
final _stileSpot = StileSezione.di(Icons.place_outlined, StileSezione.verde);
final _stileFascia = StileSezione.di(Icons.wb_twilight, StileSezione.corallo);
final _stileMeteo = StileSezione.di(Icons.wb_cloudy_outlined, StileSezione.azzurro);
final _stileMeteoOsservato = StileSezione.di(Icons.wb_sunny_outlined, StileSezione.ocra);

/// Colore per chiave: le [chiavi] nel loro ordine, da [chiaro] a [scuro].
Color? Function(String) _coloriInOrdine(List<String> chiavi, Color chiaro, Color scuro) {
  final scala = scalaColori(chiaro, scuro, chiavi.length);
  return (chiave) {
    final i = chiavi.indexOf(chiave);
    return i < 0 ? null : scala[i];
  };
}

// ---------------------------------------------------------------------------
// Filtro
// ---------------------------------------------------------------------------

/// Una riga di chip, uno per filtro: toccandone uno si sceglie il valore da
/// un pannello in basso.
class _Filtro extends ConsumerWidget {
  const _Filtro();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filtro = ref.watch(filtroStatisticheProvider);
    final modifica = ref.read(filtroStatisticheProvider.notifier);
    final specie = filtro.specieOrdinate;
    // Tiene caricati gli anni (provider autoDispose) per il pannello.
    ref.watch(anniConPescateProvider);
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        ChipFiltro(
          etichetta: filtro.anno == null ? 'Tutto lo storico' : '${filtro.anno}',
          attivo: filtro.anno != null,
          onTap: () => _scegliAnno(context, ref),
        ),
        ChipFiltro(
          etichetta: filtro.ambiente ?? 'Ambiente',
          attivo: filtro.ambiente != null,
          onTap: () => _scegliAmbiente(context, ref),
        ),
        ChipFiltro(
          etichetta: filtro.categoria ?? 'Categoria',
          attivo: filtro.categoria != null,
          onTap: () => _scegliCategoria(context, ref),
        ),
        ChipFiltro(
          etichetta: specie.isEmpty ? 'Specie' : specie.join(', '),
          attivo: specie.isNotEmpty,
          onTap: () => _scegliSpecie(context, ref),
        ),
        // Le caratteristiche sono di una specie: il chip c'è solo con una
        // specie sola.
        if (specie.length == 1)
          ChipFiltro(
            etichetta: _nomiCaratteristiche(ref, filtro).isEmpty
                ? 'Caratteristica'
                : _nomiCaratteristiche(ref, filtro).join(', '),
            attivo: filtro.caratteristiche.isNotEmpty,
            onTap: () => _scegliCaratteristiche(context, ref, specie.single),
          ),
        if (!filtro.vuoto)
          ActionChip(
            avatar: const Icon(Icons.filter_alt_off_outlined, size: 18),
            label: const Text('Azzera'),
            onPressed: modifica.azzera,
          ),
      ],
    );
  }

  Future<void> _scegliAnno(BuildContext context, WidgetRef ref) async {
    final anni = await ref.read(anniConPescateProvider.future);
    if (!context.mounted) return;
    final scelta = await scegliUno<int>(
      context,
      titolo: 'Periodo',
      tutti: 'Tutto lo storico',
      valori: anni,
      etichetta: (a) => '$a',
      attuale: ref.read(filtroStatisticheProvider).anno,
    );
    if (scelta != null) ref.read(filtroStatisticheProvider.notifier).scegliAnno(scelta.valore);
  }

  Future<void> _scegliAmbiente(BuildContext context, WidgetRef ref) async {
    final ambienti = await ref.read(ambientiProvider.future);
    if (!context.mounted) return;
    final scelta = await scegliUno<String>(
      context,
      titolo: 'Ambiente',
      tutti: 'Tutti gli ambienti',
      valori: [for (final a in ambienti) a.nome],
      etichetta: (a) => a,
      attuale: ref.read(filtroStatisticheProvider).ambiente,
    );
    if (scelta != null) ref.read(filtroStatisticheProvider.notifier).scegliAmbiente(scelta.valore);
  }

  Future<void> _scegliCategoria(BuildContext context, WidgetRef ref) async {
    final categorie = await ref.read(categorieProvider.future);
    if (!context.mounted) return;
    final scelta = await scegliUno<String>(
      context,
      titolo: 'Categoria',
      tutti: 'Tutte le categorie',
      valori: [for (final c in categorie) c.nome],
      etichetta: (c) => c,
      attuale: ref.read(filtroStatisticheProvider).categoria,
    );
    if (scelta != null) ref.read(filtroStatisticheProvider.notifier).scegliCategoria(scelta.valore);
  }

  Future<void> _scegliCaratteristiche(BuildContext context, WidgetRef ref, String specie) async {
    final caratteristiche = await ref.read(caratteristicheProvider(specie).future);
    if (!context.mounted) return;
    final attuali = ref.read(filtroStatisticheProvider).caratteristiche;
    // Le caratteristiche nascoste restano se sono già scelte.
    final proposte = [
      for (final c in caratteristiche)
        if (c.attiva || attuali.contains(c.id)) c,
    ];
    final scelte = await showModalBottomSheet<Set<int>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _PannelloMultiplo<int>(
        titolo: 'Caratteristiche di $specie',
        spiegazione: 'Scegline una o più; nessuna per tutte le catture. Con più caratteristiche le catture '
            'si sommano: una cattura che ne ha più di una tra quelle scelte viene contata più volte.',
        valori: [for (final c in proposte) c.id!],
        etichetta: (id) => proposte.firstWhere((c) => c.id == id).nome,
        iniziali: attuali,
      ),
    );
    if (scelte != null) ref.read(filtroStatisticheProvider.notifier).scegliCaratteristiche(scelte);
  }

  Future<void> _scegliSpecie(BuildContext context, WidgetRef ref) async {
    final catalogo = await ref.read(specieProvider.future);
    if (!context.mounted) return;
    final attuali = ref.read(filtroStatisticheProvider).specie;
    // Le specie nascoste restano se sono già scelte.
    final nomi = [
      for (final s in catalogo)
        if (s.attiva || attuali.contains(s.nome)) s.nome,
    ];
    final scelte = await showModalBottomSheet<Set<String>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _PannelloMultiplo<String>(
        titolo: 'Specie',
        spiegazione: 'Scegline una o più; nessuna per tutte. Media e giornate senza catture contano solo '
            'le uscite in cui cercavi quelle specie; le catture prese mentre cercavi altro si vedono a parte.',
        valori: nomi,
        etichetta: (n) => n,
        iniziali: attuali,
      ),
    );
    if (scelte != null) ref.read(filtroStatisticheProvider.notifier).scegliSpecie(scelte);
  }
}

/// Pannello in basso per scegliere più voci (specie o caratteristiche),
/// oppure nessuna per tutte. Restituisce le voci scelte con *Fatto*.
class _PannelloMultiplo<T> extends StatefulWidget {
  const _PannelloMultiplo({
    required this.titolo,
    required this.spiegazione,
    required this.valori,
    required this.etichetta,
    required this.iniziali,
  });

  final String titolo;
  final String spiegazione;
  final List<T> valori;
  final String Function(T) etichetta;
  final Set<T> iniziali;

  @override
  State<_PannelloMultiplo<T>> createState() => _PannelloMultiploState<T>();
}

class _PannelloMultiploState<T> extends State<_PannelloMultiplo<T>> {
  late final Set<T> _scelte = {...widget.iniziali};

  @override
  Widget build(BuildContext context) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.75),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                child: Text(widget.titolo, style: Theme.of(context).textTheme.titleMedium),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(widget.spiegazione, style: Theme.of(context).textTheme.bodySmall),
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final v in widget.valori)
                      CheckboxListTile(
                        title: Text(widget.etichetta(v)),
                        value: _scelte.contains(v),
                        onChanged: (scelta) => setState(() => scelta == true ? _scelte.add(v) : _scelte.remove(v)),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Row(
                  children: [
                    const Spacer(),
                    FilledButton(
                      onPressed: () => Navigator.of(context).pop(_scelte),
                      child: const Text('Fatto'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}

// ---------------------------------------------------------------------------
// Riepilogo
// ---------------------------------------------------------------------------

class _Riepilogo extends StatelessWidget {
  const _Riepilogo({required this.dati, required this.filtro, this.caratteristiche = const []});

  final DatiStatistiche dati;
  final FiltroStatistiche filtro;

  /// Nomi delle caratteristiche nel filtro.
  final List<String> caratteristiche;

  @override
  Widget build(BuildContext context) {
    final r = dati.riepilogo;
    // Con una specie sola e senza caratteristica: quante catture hanno
    // ciascuna caratteristica (es. "Over 30: 4").
    final perCaratteristica = filtro.specie.length == 1 && filtro.caratteristiche.isEmpty
        ? dati.specie.where((s) => s.specieNome == filtro.specie.single).firstOrNull?.caratteristiche ?? const []
        : const <CattureCaratteristica>[];
    final testo = Theme.of(context).textTheme;
    final specie = filtro.specieOrdinate;
    final media = r.mediaPerGiornata;
    final quota = r.quotaSenzaCatture;
    final prima = dati.annoPrima;
    return Card(
      margin: EdgeInsets.zero,
      color: Theme.of(context).colorScheme.surfaceContainerLowest,
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (specie.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  [specie.join(', '), if (caratteristiche.isNotEmpty) caratteristiche.join(', ')].join(' · '),
                  style: testo.titleSmall,
                ),
              ),
            // Quattro riquadri tenui, ognuno con la sua icona e il suo colore
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _Numero(
                      stile: StileSezione.di(Icons.calendar_today_outlined, StileSezione.verdeAcqua),
                      valore: '${r.giornate}',
                      etichetta: r.giornate == 1 ? 'giornata' : 'giornate',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _Numero(
                      stile: StileSezione.di(Icons.set_meal_outlined, StileSezione.azzurro),
                      valore: '${r.catture}',
                      etichetta: r.catture == 1 ? 'cattura' : 'catture',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _Numero(
                      stile: StileSezione.di(Icons.bar_chart, StileSezione.lavanda),
                      valore: media == null ? '–' : formattaMedia(media),
                      etichetta: 'catture per giornata',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _Numero(
                      stile: StileSezione.di(Icons.do_not_disturb_alt, StileSezione.ocra),
                      valore: '${r.giornateSenzaCatture}',
                      etichetta: quota == null
                          ? 'giornate senza catture'
                          : 'senza catture (${formattaNumero(quota * 100, decimali: 0)}%)',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text(
              '${r.pescate} ${r.pescate == 1 ? 'pescata' : 'pescate'}: più spot nello stesso giorno sono una giornata sola.',
              style: testo.bodySmall,
            ),
            if (filtro.caratteristiche.length > 1)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Le catture delle caratteristiche scelte si sommano: una cattura che ne ha più di una '
                  'viene contata più volte.',
                  style: testo.bodySmall,
                ),
              ),
            if (perCaratteristica.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Di cui ${[for (final c in perCaratteristica) '${c.nome}: ${c.catture}'].join(' · ')}',
                  style: testo.bodySmall,
                ),
              ),
            if (r.cattureNonCercate > 0)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Di cui ${r.cattureNonCercate} ${r.cattureNonCercate == 1 ? 'presa' : 'prese'} mentre cercavi '
                  'altro: non contano nella media.',
                  style: testo.bodySmall,
                ),
              ),
            if (prima != null && filtro.anno != null) ...[
              const Divider(height: 24),
              Text(
                dati.confrontoParziale
                    ? 'Rispetto al ${filtro.anno! - 1} fino allo stesso giorno'
                    : 'Rispetto al ${filtro.anno! - 1}',
                style: testo.labelLarge,
              ),
              const SizedBox(height: 4),
              if (prima.giornate == 0 && prima.catture == 0)
                Text('Nel ${filtro.anno! - 1} nessuna pescata con questi filtri.', style: testo.bodySmall)
              else
                Text(
                  'Giornate ${_variazione(r.giornate - prima.giornate)} (erano ${prima.giornate}), '
                  'catture ${_variazione(r.catture - prima.catture)} (erano ${prima.catture})'
                  '${prima.mediaPerGiornata == null ? '' : ', media per giornata ${formattaMedia(prima.mediaPerGiornata!)}'}.',
                  style: testo.bodyMedium,
                ),
            ],
          ],
        ),
      ),
    );
  }

  static String _variazione(int d) => d > 0 ? '+$d' : d == 0 ? 'uguali' : '$d';
}

/// Un numero del riepilogo nel suo riquadro colorato, con l'icona.
class _Numero extends StatelessWidget {
  const _Numero({required this.stile, required this.valore, required this.etichetta});

  final StileSezione stile;
  final String valore;
  final String etichetta;

  @override
  Widget build(BuildContext context) {
    final testo = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(color: stile.fondo, borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(stile.icona, size: 20, color: stile.colore),
          const SizedBox(height: 6),
          Text(valore, style: testo.headlineSmall),
          const SizedBox(height: 2),
          Text(etichetta, style: testo.bodySmall),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Specie
// ---------------------------------------------------------------------------

/// Una barra per specie, dalla più catturata, con le caratteristiche sotto.
/// Toccando una specie il filtro passa a quella sola.
class _Specie extends ConsumerWidget {
  const _Specie(this.specie);

  final List<StatisticaSpecie> specie;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (specie.isEmpty) return const Text('Nessuna cattura con questi filtri.');
    final massimo = specie.first.catture;
    final colori = Theme.of(context).colorScheme;
    final testo = Theme.of(context).textTheme;
    return Column(
      children: [
        for (final s in specie)
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => ref.read(filtroStatisticheProvider.notifier).soloSpecie(s.specieNome),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(s.specieNome, style: testo.bodyLarge)),
                      Text('${s.catture}', style: testo.titleMedium),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: massimo == 0 ? 0 : s.catture / massimo,
                      minHeight: 8,
                      color: colori.primary,
                      backgroundColor: colori.surfaceContainerHighest,
                    ),
                  ),
                  const SizedBox(height: 6),
                  // Le giornate e, accanto, una piccola etichetta per
                  // caratteristica con le sue catture
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        'presa in ${s.giornate} ${s.giornate == 1 ? 'giornata' : 'giornate'}',
                        style: testo.bodySmall,
                      ),
                      for (final c in s.caratteristiche) _Targhetta('${c.nome} · ${c.catture}', colori.primary),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Andamento
// ---------------------------------------------------------------------------

/// Catture (o media per giornata) mese per mese, una linea per anno, per
/// confrontare gli anni. Si mostrano al massimo gli ultimi quattro anni.
class _Andamento extends StatefulWidget {
  const _Andamento(this.mesi, {required this.oggi});

  final List<AndamentoMese> mesi;
  final DateTime oggi;

  @override
  State<_Andamento> createState() => _AndamentoState();
}

class _AndamentoState extends State<_Andamento> {
  bool _media = false;

  static const _iniziali = ['G', 'F', 'M', 'A', 'M', 'G', 'L', 'A', 'S', 'O', 'N', 'D'];

  @override
  Widget build(BuildContext context) {
    final colori = Theme.of(context).colorScheme;
    final testo = Theme.of(context).textTheme;
    final anni = (widget.mesi.map((m) => m.anno).toSet().toList()..sort()).reversed.take(4).toList().reversed.toList();
    if (anni.isEmpty) return const Text('Nessuna pescata con questi filtri.');
    // Colori ben distinti tra loro ma tenui come il resto dell'app, così due
    // anni vicini non si confondono. L'anno più recente è il primo, nel
    // verde acqua del tema.
    const tavolozza = [Color(0xFF00897B), Color(0xFFE39A7B), Color(0xFF8E7CC3), Color(0xFFD9B04A)];
    Color colore(int anno) => tavolozza[anni.length - 1 - anni.indexOf(anno)];

    final linee = <LineChartBarData>[];
    for (final anno in anni) {
      final perMese = {for (final m in widget.mesi) if (m.anno == anno) m.mese: m};
      // Nell'anno in corso i mesi che devono ancora venire non sono zero.
      final ultimoMese = anno == widget.oggi.year ? widget.oggi.month : 12;
      linee.add(
        LineChartBarData(
          spots: [
            for (var mese = 1; mese <= ultimoMese; mese++)
              () {
                final m = perMese[mese];
                if (_media) {
                  return m == null || m.giornate == 0 ? FlSpot.nullSpot : FlSpot(mese.toDouble(), m.mediaPerGiornata);
                }
                return FlSpot(mese.toDouble(), (m?.catture ?? 0).toDouble());
              }(),
          ],
          color: colore(anno),
          barWidth: 2.5,
          dotData: const FlDotData(show: true),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('Catture')),
            ButtonSegment(value: true, label: Text('Media per giornata')),
          ],
          selected: {_media},
          onSelectionChanged: (s) => setState(() => _media = s.first),
        ),
        const SizedBox(height: 16),
        Container(
          height: 240,
          padding: const EdgeInsets.fromLTRB(4, 16, 16, 4),
          decoration: BoxDecoration(
            color: colori.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(14),
          ),
          child: LineChart(
            LineChartData(
              minX: 1,
              maxX: 12,
              minY: 0,
              lineBarsData: linee,
              // Toccando il grafico: anno e valore, con al massimo un decimale.
              lineTouchData: LineTouchData(
                touchTooltipData: LineTouchTooltipData(
                  getTooltipColor: (_) => colori.surfaceContainerHighest,
                  getTooltipItems: (punti) => [
                    for (final p in punti)
                      LineTooltipItem(
                        '${anni[p.barIndex]}: ${formattaNumero(p.y)}',
                        TextStyle(color: p.bar.color, fontWeight: FontWeight.bold),
                      ),
                  ],
                ),
              ),
              borderData: FlBorderData(show: false),
              gridData: const FlGridData(show: true, drawVerticalLine: false),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 32,
                    getTitlesWidget: (valore, meta) {
                      // Il massimo del grafico non è sempre un multiplo del
                      // passo: la sua etichetta finirebbe sopra quella vicina
                      // (es. 157 su 150), quindi non si scrive.
                      final passo = meta.appliedInterval;
                      if (valore == meta.max && valore != meta.min && passo > 0 && (valore / passo) % 1 != 0) {
                        return const SizedBox.shrink();
                      }
                      return Text(formattaNumero(valore), style: testo.bodySmall);
                    },
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    interval: 1,
                    getTitlesWidget: (valore, meta) {
                      final mese = valore.round();
                      if (mese < 1 || mese > 12 || valore != mese) return const SizedBox.shrink();
                      return Text(_iniziali[mese - 1], style: testo.bodySmall);
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 16,
          children: [
            for (final anno in anni.reversed)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(width: 12, height: 12, decoration: BoxDecoration(color: colore(anno), shape: BoxShape.circle)),
                  const SizedBox(width: 6),
                  Text('$anno', style: testo.bodySmall),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Categorie, spot, fascia oraria
// ---------------------------------------------------------------------------

/// Spiegazione delle classifiche (categorie, spot, fasce orarie, meteo,
/// condizioni):
/// cosa conta come uscita, la stima con lo sforzo, l'ordine e il dato reale;
/// in fondo il voto, con l'interruttore della correzione sperimentale.
Future<void> _spiegaClassifiche(BuildContext context) => mostraSpiegazione(
      context,
      titolo: 'Come si leggono le classifiche',
      voci: [
        (
          'Uscite',
          'Vale per categorie, spot, fasce orarie, meteo e condizioni. Contano le pescate: ogni spot battuto è '
              'un\'uscita.',
        ),
        (
          'La stima',
          'Il numero a destra è la media di catture per uscita corretta per il numero di uscite: con '
              'un\'uscita sola si avvicina alla tua media generale, così un colpo di fortuna o un cappotto '
              'non bastano a mandare una voce in cima o in fondo.',
        ),
        (
          'Quanto hai pescato il tratto',
          'Un\'uscita in cui hai pescato poco il tratto conta un quarto, in parte la metà: poche pozze '
              'non abbassano la media come un tratto battuto tutto.',
        ),
        (
          'Ordine e dato reale',
          'Categorie e spot sono in ordine di stima, le altre nel loro ordine naturale. Sotto ogni voce '
              'c\'è il dato reale: catture, uscite e media vere.',
        ),
      ],
      fondo: const _CorrezioneVoto(),
    );

/// In fondo alla spiegazione delle classifiche: cosa fa il voto e
/// l'interruttore della correzione, sperimentale e spenta in partenza.
/// Segue lo stato della correzione e i fattori dei dati ricalcolati.
class _CorrezioneVoto extends ConsumerWidget {
  const _CorrezioneVoto();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final testo = Theme.of(context).textTheme;
    final accesa = ref.watch(correzioneVotoProvider);
    final fattori = ref.watch(datiStatisticheProvider).value?.fattori ?? FattoriVoto.nessuno;
    final spiegazione = !accesa
        ? 'Il voto si registra, ma per ora non cambia la stima. Accendendo la correzione le catture si '
            'riportano a una giornata pescata normalmente: è sperimentale, da verificare dopo una stagione '
            'di voti confrontando le classifiche con e senza.'
        : 'Le catture si riportano a una giornata pescata normalmente (sperimentale). '
            '${fattori.attivi ? _notaVoto(fattori) : 'Per ora nessuna uscita votata: nessuna correzione.'}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 14),
        Text('Come hai pescato', style: testo.titleSmall),
        const SizedBox(height: 2),
        Text(spiegazione),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Correggi la stima per come ho pescato'),
          value: accesa,
          onChanged: ref.read(correzioneVotoProvider.notifier).imposta,
        ),
      ],
    );
  }
}

/// Riga con i fattori del voto in uso e su quante uscite votate si basano:
/// è l'unico posto in cui si vedono.
String _notaVoto(FattoriVoto fattori) {
  String fattore(VotoPescata v) => '×${formattaNumero(fattori.fattore(v), decimali: 2)}';
  return 'Su ${fattori.giornateVotate} ${fattori.giornateVotate == 1 ? 'uscita votata' : 'uscite votate'} '
      'le catture contano ${fattore(VotoPescata.bene)} se hai pescato bene e ${fattore(VotoPescata.male)} '
      'se hai pescato male.';
}

/// Un gruppo per riga (categoria, spot o fascia oraria): nome, stima (media
/// pesata) con una barra, e sotto il dato reale. Per gli spot si mostrano i
/// primi [massimo], con "Mostra tutti".
class _Classifica extends StatefulWidget {
  const _Classifica(
    this.medie, {
    this.massimo,
    this.onTap,
    this.inOrdine,
    this.etichetta,
    this.coloreDi,
    this.targhettaDi,
  });

  final MedieRaggruppate medie;
  final int? massimo;
  final void Function(String chiave)? onTap;

  /// Ordine fisso delle chiavi (per le fasce orarie); altrimenti per stima.
  final List<String>? inOrdine;
  final String Function(String chiave)? etichetta;

  /// Colore della barra di una chiave (fascia, categoria, classe della
  /// scala); `null`, o una chiave senza colore, il verde acqua del tema.
  final Color? Function(String chiave)? coloreDi;

  /// Piccola etichetta accanto al nome (per gli spot: la categoria), nel
  /// colore della barra.
  final String? Function(String chiave)? targhettaDi;

  @override
  State<_Classifica> createState() => _ClassificaState();
}

class _ClassificaState extends State<_Classifica> {
  bool _tutti = false;

  @override
  Widget build(BuildContext context) {
    final medie = widget.medie;
    if (medie.gruppi.isEmpty) return const Text('Nessuna uscita con questi filtri.');
    final colori = Theme.of(context).colorScheme;
    final testo = Theme.of(context).textTheme;
    final media = medie.mediaGenerale;
    var gruppi = medie.gruppi;
    final ordine = widget.inOrdine;
    if (ordine != null) gruppi = [...gruppi]..sort((a, b) => ordine.indexOf(a.chiave).compareTo(ordine.indexOf(b.chiave)));
    final massimo = widget.massimo;
    final visibili = massimo != null && !_tutti && gruppi.length > massimo ? gruppi.take(massimo).toList() : gruppi;
    final stimaMassima = gruppi.map((g) => g.mediaPesata(media)).fold<double>(0, (a, b) => a > b ? a : b);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final g in visibili)
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: widget.onTap == null ? null : () => widget.onTap!(g.chiave),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Flexible(
                              child: Text(widget.etichetta?.call(g.chiave) ?? g.chiave, style: testo.bodyLarge),
                            ),
                            if (widget.targhettaDi?.call(g.chiave) case final targhetta?) ...[
                              const SizedBox(width: 8),
                              Flexible(
                                child: _Targhetta(targhetta, widget.coloreDi?.call(g.chiave) ?? colori.primary),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text('stima ${formattaMedia(g.mediaPesata(media))}', style: testo.titleSmall),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: stimaMassima == 0 ? 0 : g.mediaPesata(media) / stimaMassima,
                      minHeight: 8,
                      color: widget.coloreDi?.call(g.chiave) ?? colori.primary,
                      backgroundColor: colori.surfaceContainerHighest,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    [
                      '${g.catture} ${g.catture == 1 ? 'cattura' : 'catture'} in ${g.uscite} '
                          '${g.uscite == 1 ? 'uscita' : 'uscite'} (media ${formattaMedia(g.mediaReale)})',
                      if (g.cattureNonCercate > 0) '+${g.cattureNonCercate} mentre cercavi altro',
                    ].join(' · '),
                    style: testo.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        if (visibili.length < gruppi.length)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => setState(() => _tutti = true),
              child: Text('Mostra tutti (${gruppi.length})'),
            ),
          ),
      ],
    );
  }
}

/// Etichetta piccola nel colore di una barra (es. la categoria di uno spot).
class _Targhetta extends StatelessWidget {
  const _Targhetta(this.testo, this.colore);

  final String testo;
  final Color colore;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
        decoration: BoxDecoration(color: fondoDi(colore), borderRadius: BorderRadius.circular(6)),
        child: Text(
          testo,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(color: testoDi(colore)),
        ),
      );
}

/// Nomi delle caratteristiche scelte nel filtro, nell'ordine del catalogo
/// (quelle già caricate).
List<String> _nomiCaratteristiche(WidgetRef ref, FiltroStatistiche filtro) {
  if (filtro.caratteristiche.isEmpty || filtro.specie.length != 1) return const [];
  final caratteristiche = ref.watch(caratteristicheProvider(filtro.specie.single)).value ?? const [];
  return [
    for (final c in caratteristiche)
      if (filtro.caratteristiche.contains(c.id)) c.nome,
  ];
}

// ---------------------------------------------------------------------------
// Meteo
// ---------------------------------------------------------------------------

/// Catture secondo il meteo: pioggia dei giorni prima (3, 7 o 14, a
/// scelta), giorni dall'ultima pioggia, andamento e livello della pressione, vento e temperatura
/// dell'aria nella fascia oraria. Stesse classifiche e stessa stima degli
/// spot; le classi restano nel loro ordine naturale.
class _SezioneMeteo extends ConsumerWidget {
  const _SezioneMeteo();

  static String _mm(double v) => formattaNumero(v, decimali: v < 10 ? 1 : 0);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final giorni = ref.watch(giorniPioggiaProvider);
    final testo = Theme.of(context).textTheme;
    return sezioneAsincrona<StatisticheMeteo>(ref.watch(meteoStatisticheProvider), (m) {
      if (m.usciteConMeteo == 0) {
        return Text(
          m.usciteSenzaMeteo == 0
              ? 'Nessuna uscita con questi filtri.'
              : 'Nessuna delle ${m.usciteSenzaMeteo} uscite ha il meteo scaricato.',
        );
      }
      // Soglie della pioggia in mm per i giorni scelti.
      final s = [for (final x in StatisticheMeteo.soglieMmAlGiorno) x * giorni];
      final pioggia = {
        'nessuna': 'Nessuna (sotto ${_mm(s[0])} mm)',
        'poca': 'Poca (${_mm(s[0])}–${_mm(s[1])} mm)',
        'media': 'Media (${_mm(s[1])}–${_mm(s[2])} mm)',
        'tanta': 'Tanta (${_mm(s[2])}–${_mm(s[3])} mm)',
        'molta': 'Molta (da ${_mm(s[3])} mm)',
      };
      final soglia = _mm(StatisticheMeteo.sogliaPioggiaSignificativa);
      const giorniDallaPioggia = {
        'g1': 'Ieri',
        'g2': '2–3 giorni',
        'g4': '4–7 giorni',
        'g8': '8–14 giorni',
        'g15': 'Più di 14 giorni',
      };
      const andamento = {'calo': 'In calo', 'stabile': 'Stabile', 'aumento': 'In aumento'};
      const pressione = {
        'bassa': 'Bassa (sotto 1010 hPa)',
        'normale': 'Normale (1010–1020 hPa)',
        'alta': 'Alta (da 1020 hPa)',
      };
      const vento = {
        'calmo': 'Calmo (sotto 10 km/h)',
        'moderato': 'Moderato (10–25 km/h)',
        'forte': 'Forte (da 25 km/h)',
      };
      const temperatura = {
        't0': 'Sotto 5 °C',
        't1': '5–10 °C',
        't2': '10–15 °C',
        't3': '15–20 °C',
        't4': '20–25 °C',
        't5': 'Da 25 °C',
      };

      Widget sotto(String titolo) => Padding(
            padding: const EdgeInsets.only(top: 28, bottom: 8),
            child: Text(titolo, style: testo.titleSmall),
          );
      // Ogni classe ha il colore della sua scala, nell'ordine naturale:
      // [colori] uno per classe; senza, il verde acqua dal chiaro allo scuro.
      Widget classifica(MedieRaggruppate medie, Map<String, String> etichette, [List<Color>? colori]) {
        final chiavi = etichette.keys.toList();
        final scala = colori ?? scalaColori(neutroChiaro, neutroScuro, chiavi.length);
        return _Classifica(
          medie,
          inOrdine: chiavi,
          etichetta: (k) => etichette[k] ?? k,
          coloreDi: (k) => chiavi.contains(k) ? scala[chiavi.indexOf(k)] : null,
        );
      }

      final azzurri = scalaColori(pioggiaChiara, pioggiaScura, 5);

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Su ${m.usciteConMeteo} ${m.usciteConMeteo == 1 ? 'uscita' : 'uscite'} con il meteo scaricato'
            '${m.usciteSenzaMeteo == 0 ? '' : ' (${m.usciteSenzaMeteo} senza meteo non contano)'}. '
            'Pressione, vento e temperatura sono quelli delle ore della fascia oraria.',
            style: testo.bodySmall,
          ),
          sotto('Pioggia nei giorni prima'),
          SegmentedButton<int>(
            segments: [
              for (final g in GiorniPioggiaNotifier.scelte) ButtonSegment(value: g, label: Text('$g giorni')),
            ],
            selected: {giorni},
            showSelectedIcon: false,
            onSelectionChanged: (scelta) => ref.read(giorniPioggiaProvider.notifier).scegli(scelta.first),
          ),
          const SizedBox(height: 12),
          classifica(m.pioggia, pioggia, azzurri),
          sotto('Giorni dall\'ultima pioggia'),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              'Dall\'ultimo giorno con almeno $soglia mm, senza contare il giorno della pescata.',
              style: testo.bodySmall,
            ),
          ),
          // Ieri è il più bagnato: azzurro scuro; più di 14 giorni chiaro.
          classifica(m.giorniDallaPioggia, giorniDallaPioggia, azzurri.reversed.toList()),
          sotto('Andamento della pressione nelle 24 ore'),
          classifica(m.andamentoPressione, andamento),
          sotto('Pressione'),
          classifica(m.pressione, pressione),
          sotto('Vento'),
          classifica(m.vento, vento),
          sotto('Temperatura dell\'aria'),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              'Media delle ore della fascia oraria, a 2 m dal suolo nella zona dello spot: '
              'è l\'aria, non l\'acqua.',
              style: testo.bodySmall,
            ),
          ),
          classifica(m.temperatura, temperatura, scalaTemperatura),
        ],
      );
    });
  }
}
