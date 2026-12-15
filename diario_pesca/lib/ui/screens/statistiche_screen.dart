import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/enums.dart';
import '../../models/statistiche/filtro_statistiche.dart';
import '../../models/statistiche/risultati_statistiche.dart';
import '../state/catalogo_state.dart';
import '../state/dipendenze.dart';
import '../state/spot_state.dart';
import '../state/statistiche_state.dart';
import '../widgets/etichette.dart';
import '../widgets/vista_asincrona.dart';
import 'scheda_spot_screen.dart';

/// Sezione Statistiche: un filtro in cima (periodo, ambiente, categoria,
/// specie) e, sotto, riepilogo, catture per specie e andamento mese per
/// mese, tutti secondo il filtro.
///
/// L'unità è la giornata di pesca. Con una o più specie scelte una cattura
/// vale per media e cappotti solo se la sua specie si cercava in quella
/// pescata; le altre si contano a parte (vedi `StatisticheService`).
class StatisticheScreen extends ConsumerWidget {
  const StatisticheScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dati = ref.watch(datiStatisticheProvider);
    final filtro = ref.watch(filtroStatisticheProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Statistiche')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          const _Filtro(),
          const SizedBox(height: 8),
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
              children: [
                _Riepilogo(dati: d, filtro: filtro),
                const _Titolo('Specie'),
                _Specie(d.specie),
                const _Titolo('Andamento nel tempo'),
                _Andamento(d.andamento, oggi: ref.watch(orologioProvider)()),
                const _Titolo('Categorie'),
                const _NotaStima(),
                _Classifica(
                  d.perCategoria,
                  // Toccando una categoria il filtro passa a quella.
                  onTap: (c) => ref.read(filtroStatisticheProvider.notifier).scegliCategoria(c),
                ),
                const _Titolo('Spot'),
                _Classifica(
                  d.perSpot,
                  massimo: 10,
                  onTap: (nome) => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => SchedaSpotScreen(nome: nome)),
                  ),
                ),
                const _Titolo('Fascia oraria'),
                _Classifica(
                  // Le fasce nell'ordine della giornata, non per stima.
                  d.perFascia,
                  inOrdine: [for (final f in FasciaOraria.values) f.name],
                  etichetta: (nome) => etichettaFascia(FasciaOraria.values.byName(nome)),
                ),
              ],
            );
          }),
        ],
      ),
    );
  }
}

class _Titolo extends StatelessWidget {
  const _Titolo(this.testo);

  final String testo;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 8),
        child: Text(testo, style: Theme.of(context).textTheme.titleMedium),
      );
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
        _ChipFiltro(
          etichetta: filtro.anno == null ? 'Tutto lo storico' : '${filtro.anno}',
          attivo: filtro.anno != null,
          onTap: () => _scegliAnno(context, ref),
        ),
        _ChipFiltro(
          etichetta: filtro.ambiente ?? 'Ambiente',
          attivo: filtro.ambiente != null,
          onTap: () => _scegliAmbiente(context, ref),
        ),
        _ChipFiltro(
          etichetta: filtro.categoria ?? 'Categoria',
          attivo: filtro.categoria != null,
          onTap: () => _scegliCategoria(context, ref),
        ),
        _ChipFiltro(
          etichetta: specie.isEmpty ? 'Specie' : specie.join(', '),
          attivo: specie.isNotEmpty,
          onTap: () => _scegliSpecie(context, ref),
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
    final scelta = await _scegliUno<int>(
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
    final scelta = await _scegliUno<String>(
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
    final scelta = await _scegliUno<String>(
      context,
      titolo: 'Categoria',
      tutti: 'Tutte le categorie',
      valori: [for (final c in categorie) c.nome],
      etichetta: (c) => c,
      attuale: ref.read(filtroStatisticheProvider).categoria,
    );
    if (scelta != null) ref.read(filtroStatisticheProvider.notifier).scegliCategoria(scelta.valore);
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
      builder: (_) => _PannelloSpecie(nomi: nomi, iniziali: attuali),
    );
    if (scelte != null) ref.read(filtroStatisticheProvider.notifier).scegliSpecie(scelte);
  }
}

class _ChipFiltro extends StatelessWidget {
  const _ChipFiltro({required this.etichetta, required this.attivo, required this.onTap});

  final String etichetta;
  final bool attivo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => FilterChip(
        label: Text(etichetta, overflow: TextOverflow.ellipsis),
        selected: attivo,
        showCheckmark: false,
        avatar: const Icon(Icons.arrow_drop_down, size: 18),
        onSelected: (_) => onTap(),
      );
}

/// Scelta di un valore da un pannello in basso: la prima voce ([tutti])
/// toglie il filtro. Restituisce `null` se il pannello si chiude senza
/// scegliere, altrimenti la scelta (con `valore` nullo per [tutti]).
Future<({T? valore})?> _scegliUno<T>(
  BuildContext context, {
  required String titolo,
  required String tutti,
  required List<T> valori,
  required String Function(T) etichetta,
  required T? attuale,
}) =>
    showModalBottomSheet<({T? valore})>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.7),
          child: ListView(
            shrinkWrap: true,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(titolo, style: Theme.of(context).textTheme.titleMedium),
              ),
              _VoceScelta(testo: tutti, scelta: attuale == null, onTap: () => Navigator.of(context).pop((valore: null))),
              for (final v in valori)
                _VoceScelta(
                  testo: etichetta(v),
                  scelta: v == attuale,
                  onTap: () => Navigator.of(context).pop((valore: v)),
                ),
            ],
          ),
        ),
      ),
    );

class _VoceScelta extends StatelessWidget {
  const _VoceScelta({required this.testo, required this.scelta, required this.onTap});

  final String testo;
  final bool scelta;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
        title: Text(testo),
        trailing: scelta ? const Icon(Icons.check) : null,
        onTap: onTap,
      );
}

/// Pannello delle specie: se ne possono scegliere più di una, oppure
/// nessuna per tutte.
class _PannelloSpecie extends StatefulWidget {
  const _PannelloSpecie({required this.nomi, required this.iniziali});

  final List<String> nomi;
  final Set<String> iniziali;

  @override
  State<_PannelloSpecie> createState() => _PannelloSpecieState();
}

class _PannelloSpecieState extends State<_PannelloSpecie> {
  late final Set<String> _scelte = {...widget.iniziali};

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
                child: Text('Specie', style: Theme.of(context).textTheme.titleMedium),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(
                  'Scegline una o più; nessuna per tutte. Media e giornate senza catture contano solo '
                  'le uscite in cui cercavi quelle specie; le catture prese mentre cercavi altro si vedono a parte.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final n in widget.nomi)
                      CheckboxListTile(
                        title: Text(n),
                        value: _scelte.contains(n),
                        onChanged: (v) => setState(() => v == true ? _scelte.add(n) : _scelte.remove(n)),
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
  const _Riepilogo({required this.dati, required this.filtro});

  final DatiStatistiche dati;
  final FiltroStatistiche filtro;

  @override
  Widget build(BuildContext context) {
    final r = dati.riepilogo;
    final testo = Theme.of(context).textTheme;
    final specie = filtro.specieOrdinate;
    final media = r.mediaPerGiornata;
    final quota = r.quotaSenzaCatture;
    final prima = dati.annoPrima;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (specie.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(specie.join(', '), style: testo.titleSmall),
              ),
            Row(
              children: [
                Expanded(child: _Numero(valore: '${r.giornate}', etichetta: r.giornate == 1 ? 'giornata' : 'giornate')),
                Expanded(child: _Numero(valore: '${r.catture}', etichetta: r.catture == 1 ? 'cattura' : 'catture')),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _Numero(valore: media == null ? '–' : formattaNumero(media), etichetta: 'catture per giornata'),
                ),
                Expanded(
                  child: _Numero(
                    valore: '${r.giornateSenzaCatture}',
                    etichetta: quota == null
                        ? 'giornate senza catture'
                        : 'senza catture (${formattaNumero(quota * 100, decimali: 0)}%)',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              '${r.pescate} ${r.pescate == 1 ? 'pescata' : 'pescate'}: più spot nello stesso giorno sono una giornata sola.',
              style: testo.bodySmall,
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
                  '${prima.mediaPerGiornata == null ? '' : ', media per giornata ${formattaNumero(prima.mediaPerGiornata!)}'}.',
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

class _Numero extends StatelessWidget {
  const _Numero({required this.valore, required this.etichetta});

  final String valore;
  final String etichetta;

  @override
  Widget build(BuildContext context) {
    final testo = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(valore, style: testo.headlineSmall),
        Text(etichetta, style: testo.bodySmall),
      ],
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
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(s.specieNome, style: testo.bodyLarge)),
                      Text('${s.catture}', style: testo.titleMedium),
                    ],
                  ),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: massimo == 0 ? 0 : s.catture / massimo,
                      minHeight: 10,
                      color: colori.primary,
                      backgroundColor: colori.surfaceContainerHighest,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    [
                      'presa in ${s.giornate} ${s.giornate == 1 ? 'giornata' : 'giornate'}',
                      for (final c in s.caratteristiche) '${c.nome}: ${c.catture}',
                    ].join(' · '),
                    style: testo.bodySmall,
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
    // Colori ben distinti tra loro (non sfumature dello stesso tema),
    // così due anni vicini non si confondono. L'anno più recente è il primo.
    final tavolozza = [Colors.blue.shade700, Colors.orange.shade800, Colors.green.shade700, Colors.purple.shade400];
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
        SizedBox(
          height: 220,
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
                    getTitlesWidget: (valore, meta) => Text(formattaNumero(valore), style: testo.bodySmall),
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
        const SizedBox(height: 8),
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

class _NotaStima extends StatelessWidget {
  const _NotaStima();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          'Qui ogni spot battuto è un\'uscita. La stima è la media di catture per uscita corretta per '
          'il numero di uscite: con un\'uscita sola si avvicina alla tua media generale, così un colpo '
          'di fortuna o un cappotto non bastano a mandare uno spot in cima o in fondo. Sotto c\'è il '
          'dato reale.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      );
}

/// Un gruppo per riga (categoria, spot o fascia oraria): nome, stima (media
/// pesata) con una barra, e sotto il dato reale. Per gli spot si mostrano i
/// primi [massimo], con "Mostra tutti".
class _Classifica extends StatefulWidget {
  const _Classifica(this.medie, {this.massimo, this.onTap, this.inOrdine, this.etichetta});

  final MedieRaggruppate medie;
  final int? massimo;
  final void Function(String chiave)? onTap;

  /// Ordine fisso delle chiavi (per le fasce orarie); altrimenti per stima.
  final List<String>? inOrdine;
  final String Function(String chiave)? etichetta;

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
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(widget.etichetta?.call(g.chiave) ?? g.chiave, style: testo.bodyLarge)),
                      Text('stima ${formattaNumero(g.mediaPesata(media))}', style: testo.titleSmall),
                    ],
                  ),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: stimaMassima == 0 ? 0 : g.mediaPesata(media) / stimaMassima,
                      minHeight: 8,
                      color: colori.primary,
                      backgroundColor: colori.surfaceContainerHighest,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    [
                      '${g.catture} ${g.catture == 1 ? 'cattura' : 'catture'} in ${g.uscite} '
                          '${g.uscite == 1 ? 'uscita' : 'uscite'} (media ${formattaNumero(g.mediaReale)})',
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
