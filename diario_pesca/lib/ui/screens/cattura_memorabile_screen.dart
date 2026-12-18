import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/catalogo/caratteristica.dart';
import '../../models/catalogo/esca.dart';
import '../../models/foto.dart';
import '../../models/pescate/cattura_memorabile.dart';
import '../../models/pescate/pescata.dart';
import '../state/modulo_pescata_state.dart';
import '../state/pescate_state.dart';
import '../widgets/dialoghi.dart';
import '../widgets/etichette.dart';
import '../widgets/foto_widgets.dart';
import '../widgets/vista_asincrona.dart';
import 'scheda_pescata_screen.dart';

/// Una specie della pescata con le caratteristiche contate nelle sue
/// catture: tra queste si sceglie quella della cattura memorabile.
typedef SpecieDellaPescata = ({String nome, List<Caratteristica> caratteristiche});

/// Pagina di una cattura memorabile, aperta dal modulo della pescata. Non
/// salva niente: restituisce la cattura alla bozza della pescata, che la
/// salva insieme a sé.
///
/// La specie si sceglie tra quelle delle catture della pescata ancora
/// disponibili ([specie]: non quelle le cui catture sono già tutte
/// memorabili), l'esca tra quelle selezionate nella pescata ([esche]), le
/// caratteristiche tra quelle contate per quella specie e non ancora usate
/// da altre memorabili. Con [cattura] modifica una cattura già aggiunta.
class ModuloCatturaMemorabileScreen extends StatefulWidget {
  const ModuloCatturaMemorabileScreen({
    super.key,
    this.cattura,
    required this.specie,
    required this.esche,
  });

  final CatturaMemorabile? cattura;
  final List<SpecieDellaPescata> specie;
  final List<Esca> esche;

  @override
  State<ModuloCatturaMemorabileScreen> createState() => _ModuloCatturaMemorabileScreenState();
}

class _ModuloCatturaMemorabileScreenState extends State<ModuloCatturaMemorabileScreen> {
  late String? _specie = widget.cattura?.specieNome ??
      (widget.specie.length == 1 ? widget.specie.single.nome : null);
  late Esca? _esca = widget.cattura?.esca;
  late List<Caratteristica> _caratteristiche = widget.cattura?.caratteristiche ?? const [];
  late List<Foto> _foto = widget.cattura?.foto ?? const [];
  late final _descrizione = TextEditingController(text: widget.cattura?.descrizione ?? '');
  bool _senzaSpecie = false;

  @override
  void dispose() {
    _descrizione.dispose();
    super.dispose();
  }

  String get _firma => [
        _specie ?? '',
        _esca?.nome ?? '',
        for (final c in _caratteristiche) c.nome,
        for (final f in _foto) f.percorso,
        _descrizione.text.trim(),
      ].join('|');

  /// Firma all'apertura, per chiedere conferma uscendo con modifiche.
  late final String _firmaIniziale;

  @override
  void initState() {
    super.initState();
    _firmaIniziale = _firma;
  }

  List<Caratteristica> get _caratteristicheDisponibili {
    for (final s in widget.specie) {
      if (s.nome == _specie) return s.caratteristiche;
    }
    return const [];
  }

  bool _haCaratteristica(Caratteristica c) => _caratteristiche.any((x) => _stessoNome(x.nome, c.nome));

  /// Cambia specie. Le caratteristiche scelte sono della specie di prima e
  /// si tolgono: se ce ne sono, prima si chiede conferma.
  Future<void> _scegliSpecie(String nome) async {
    if (nome == _specie) return;
    if (_caratteristiche.isNotEmpty) {
      final conferma = await chiediConferma(
        context,
        titolo: 'Cambiare la specie?',
        messaggio: 'Le caratteristiche scelte (${_caratteristiche.map((c) => c.nome).join(', ')}) '
            'sono di $_specie e verranno tolte.',
        conferma: 'Cambia',
      );
      if (!conferma || !mounted) return;
    }
    setState(() {
      _caratteristiche = const [];
      _specie = nome;
      _senzaSpecie = false;
    });
  }

  void _conferma() {
    final specie = _specie;
    if (specie == null) {
      setState(() => _senzaSpecie = true);
      return;
    }
    final descrizione = _descrizione.text.trim();
    Navigator.of(context).pop(CatturaMemorabile(
      id: widget.cattura?.id,
      pescataId: widget.cattura?.pescataId,
      specieNome: specie,
      esca: _esca,
      caratteristiche: _caratteristiche,
      foto: _foto,
      descrizione: descrizione.isEmpty ? null : descrizione,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final testo = Theme.of(context).textTheme;
    final disponibili = _caratteristicheDisponibili;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (uscito, _) async {
        if (uscito) return;
        final navigatore = Navigator.of(context);
        if (_firma == _firmaIniziale ||
            await chiediConferma(
              context,
              titolo: 'Uscire senza salvare?',
              messaggio: 'Le modifiche alla cattura da ricordare andranno perse.',
              conferma: 'Esci',
            )) {
          navigatore.pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.cattura == null ? 'Nuova cattura da ricordare' : 'Cattura da ricordare'),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            Text('Specie', style: testo.titleMedium),
            const SizedBox(height: 4),
            Text(
              'Una cattura da ricordare è una delle catture contate: compaiono le specie e le '
              'caratteristiche non ancora usate da altre catture da ricordare.',
              style: testo.bodySmall,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final s in widget.specie)
                  ChoiceChip(
                    label: Text(s.nome),
                    selected: s.nome == _specie,
                    onSelected: (_) => _scegliSpecie(s.nome),
                  ),
              ],
            ),
            if (_senzaSpecie)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Scegli la specie',
                  style: testo.bodySmall?.copyWith(color: Theme.of(context).colorScheme.error),
                ),
              ),
            const SizedBox(height: 20),
            Text('Esca', style: testo.titleMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                // Come le caratteristiche: si tocca per sceglierla e di
                // nuovo per toglierla. Al massimo un'esca, facoltativa.
                for (final e in widget.esche)
                  FilterChip(
                    label: Text(e.nome),
                    selected: _esca != null && _stessaEsca(_esca!, e),
                    onSelected: (scelta) => setState(() => _esca = scelta ? e : null),
                  ),
              ],
            ),
            if (widget.esche.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('Le esche si scelgono tra quelle selezionate nella pescata.', style: testo.bodySmall),
              ),
            if (_specie != null) ...[
              const SizedBox(height: 20),
              Text('Caratteristiche', style: testo.titleMedium),
              const SizedBox(height: 8),
              if (disponibili.isEmpty)
                Text(
                  'Nessuna disponibile: compaiono le caratteristiche contate nelle catture di $_specie '
                  'e non ancora usate da altre catture da ricordare.',
                  style: testo.bodySmall,
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final c in disponibili)
                      FilterChip(
                        label: Text(c.nome),
                        selected: _haCaratteristica(c),
                        onSelected: (scelta) => setState(() {
                          _caratteristiche = scelta
                              ? [..._caratteristiche, c]
                              : [
                                  for (final x in _caratteristiche)
                                    if (!_stessoNome(x.nome, c.nome)) x,
                                ];
                        }),
                      ),
                  ],
                ),
            ],
            const SizedBox(height: 20),
            Text('Foto', style: testo.titleMedium),
            const SizedBox(height: 8),
            SezioneFoto(
              foto: _foto,
              onAggiunte: (nuove) => setState(() => _foto = [..._foto, ...nuove]),
              onTogli: (f) => setState(() => _foto = [
                    for (final g in _foto)
                      if (g.percorso != f.percorso) g,
                  ]),
              onRiordina: (ordinate) => setState(() => _foto = ordinate),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _descrizione,
              textCapitalization: TextCapitalization.sentences,
              minLines: 2,
              maxLines: 6,
              decoration: const InputDecoration(
                labelText: 'Descrizione (facoltativa)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 32),
            Text('La cattura si salva insieme alla pescata.', style: testo.bodySmall),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _conferma,
              icon: Icon(widget.cattura == null ? Icons.add : Icons.check),
              label: Text(widget.cattura == null ? 'Aggiungi alla pescata' : 'Fatto'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Riga di una cattura memorabile: miniatura della prima foto (o una
/// stella), specie, esca e caratteristiche. Usata nel modulo e nella
/// scheda della pescata.
class RigaCatturaMemorabile extends StatelessWidget {
  const RigaCatturaMemorabile({super.key, required this.cattura, this.onTap, this.azione});

  final CatturaMemorabile cattura;
  final VoidCallback? onTap;

  /// Pulsante a destra (nel modulo: togli).
  final Widget? azione;

  static const lato = 48.0;

  @override
  Widget build(BuildContext context) {
    final colori = Theme.of(context).colorScheme;
    final dettagli = [
      'Esca: ${cattura.esca?.nome ?? 'non indicata'}',
      if (cattura.caratteristiche.isNotEmpty) cattura.caratteristiche.map((c) => c.nome).join(', '),
    ];
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: SizedBox(
        width: lato,
        height: lato,
        child: cattura.foto.isEmpty
            ? Icon(Icons.star_outline, color: colori.onSurfaceVariant)
            : ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: ImmagineFoto(cattura.foto.first.percorsoThumbnail),
              ),
      ),
      title: Text(cattura.specieNome),
      subtitle: Text(dettagli.join(' · ')),
      trailing: azione,
      onTap: onTap,
    );
  }
}

/// Cattura memorabile in sola lettura, aperta dalla scheda della pescata o
/// dalla galleria: foto, specie, spot e data, esca, caratteristiche e
/// descrizione. In alto la matita la modifica (con le stesse regole del
/// modulo della pescata) e il cestino la toglie dalla pescata; le catture
/// contate restano. Aperta dalla galleria ([conApriPescata]) ha in fondo
/// *Apri la pescata*, per passare dal ricordo alla giornata intera.
class SchedaCatturaMemorabileScreen extends ConsumerWidget {
  const SchedaCatturaMemorabileScreen({
    super.key,
    required this.pescataId,
    required this.catturaId,
    this.conApriPescata = false,
  });

  final int pescataId;
  final int catturaId;

  /// Mostra *Apri la pescata*: non serve se la scheda si apre già dalla
  /// pescata.
  final bool conApriPescata;

  Future<void> _modifica(BuildContext context, WidgetRef ref, Pescata pescata, int indice) async {
    final messaggi = ScaffoldMessenger.of(context);
    final bozza = BozzaPescata.da(pescata, null);
    final modificata = await Navigator.of(context).push<CatturaMemorabile>(MaterialPageRoute(
      builder: (_) => ModuloCatturaMemorabileScreen(
        cattura: pescata.cattureMemorabili[indice],
        specie: bozza.specieDisponibili(escludi: indice),
        esche: pescata.esche,
      ),
    ));
    if (modificata == null) return;
    try {
      await ref.read(elencoPescateProvider.notifier).salvaMemorabile(modificata.copyWith(pescataId: pescataId));
      messaggi
        ..clearSnackBars()
        ..showSnackBar(const SnackBar(content: Text('Cattura da ricordare salvata')));
    } catch (e) {
      messaggi
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text('Salvataggio non riuscito: $e')));
    }
  }

  Future<void> _elimina(BuildContext context, WidgetRef ref, CatturaMemorabile cattura) async {
    final messaggi = ScaffoldMessenger.of(context);
    final navigatore = Navigator.of(context);
    final conferma = await chiediConferma(
      context,
      titolo: 'Eliminare la cattura da ricordare?',
      messaggio: 'La cattura da ricordare di ${cattura.specieNome} verrà tolta dalla pescata con le sue foto '
          'e la descrizione. Le catture contate della pescata restano. L\'operazione non si può annullare.',
      conferma: 'Elimina',
    );
    if (!conferma) return;
    try {
      await ref.read(elencoPescateProvider.notifier).eliminaMemorabile(cattura.id!);
      messaggi
        ..clearSnackBars()
        ..showSnackBar(const SnackBar(content: Text('Cattura da ricordare eliminata')));
      navigatore.pop();
    } catch (e) {
      messaggi
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text('Eliminazione non riuscita: $e')));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dettaglio = ref.watch(dettaglioPescataProvider(pescataId));
    final pescata = dettaglio.value;
    final indice = pescata?.cattureMemorabili.indexWhere((c) => c.id == catturaId) ?? -1;
    final cattura = indice < 0 ? null : pescata!.cattureMemorabili[indice];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Cattura da ricordare'),
        actions: [
          if (cattura != null) ...[
            IconButton(
              tooltip: 'Modifica',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => _modifica(context, ref, pescata!, indice),
            ),
            IconButton(
              tooltip: 'Elimina',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _elimina(context, ref, cattura),
            ),
          ],
        ],
      ),
      body: VistaAsincrona<Pescata?>(
        valore: dettaglio,
        riprova: () => ref.invalidate(dettaglioPescataProvider(pescataId)),
        dati: (_) => cattura == null
            ? const Center(child: Text('La cattura da ricordare non esiste più.'))
            : _ContenutoCattura(
                cattura: cattura,
                onApriPescata: conApriPescata
                    ? () => Navigator.of(context).push(
                          MaterialPageRoute<void>(builder: (_) => SchedaPescataScreen(id: pescataId)),
                        )
                    : null,
                sottotitolo: [
                  if (pescata!.spotNome != null) pescata.spotNome!,
                  formattaData(pescata.data),
                ].join(' · '),
              ),
      ),
    );
  }
}

class _ContenutoCattura extends StatelessWidget {
  const _ContenutoCattura({required this.cattura, required this.sottotitolo, this.onApriPescata});

  final CatturaMemorabile cattura;
  final String sottotitolo;
  final VoidCallback? onApriPescata;

  @override
  Widget build(BuildContext context) {
    final testo = Theme.of(context).textTheme;
    final descrizione = cattura.descrizione?.trim() ?? '';
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Text(cattura.specieNome, style: testo.headlineSmall),
        const SizedBox(height: 4),
        Text(sottotitolo, style: testo.titleMedium),
        if (cattura.foto.isNotEmpty) ...[
          const SizedBox(height: 12),
          AnteprimeFoto(foto: cattura.foto),
        ],
        const SizedBox(height: 16),
        Text('Esca: ${cattura.esca?.nome ?? 'non indicata'}'),
        if (cattura.caratteristiche.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [for (final c in cattura.caratteristiche) Chip(label: Text(c.nome))],
          ),
        ],
        if (descrizione.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(descrizione),
        ],
        if (onApriPescata != null) ...[
          const SizedBox(height: 24),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.tonalIcon(
              onPressed: onApriPescata,
              icon: const Icon(Icons.event_note_outlined),
              label: const Text('Apri la pescata'),
            ),
          ),
        ],
      ],
    );
  }
}

bool _stessoNome(String a, String b) => a.trim().toLowerCase() == b.trim().toLowerCase();

bool _stessaEsca(Esca a, Esca b) =>
    a.id != null && b.id != null ? a.id == b.id : _stessoNome(a.nome, b.nome);
