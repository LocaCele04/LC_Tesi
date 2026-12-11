import 'package:flutter/material.dart';

import '../../models/catalogo/caratteristica.dart';
import '../../models/catalogo/esca.dart';
import '../../models/foto.dart';
import '../../models/pescate/cattura_memorabile.dart';
import '../widgets/dialoghi.dart';
import '../widgets/foto_widgets.dart';

/// Una specie della pescata con le caratteristiche contate nelle sue
/// catture: tra queste si sceglie quella della cattura memorabile.
typedef SpecieDellaPescata = ({String nome, List<Caratteristica> caratteristiche});

/// Pagina di una cattura memorabile, aperta dal modulo della pescata. Non
/// salva niente: restituisce la cattura alla bozza della pescata, che la
/// salva insieme a sé.
///
/// La specie si sceglie tra quelle delle catture della pescata ([specie]),
/// l'esca tra quelle selezionate nella pescata ([esche]), le caratteristiche
/// tra quelle contate per quella specie. Con [cattura] modifica una cattura
/// già aggiunta.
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
              messaggio: 'Le modifiche alla cattura memorabile andranno perse.',
              conferma: 'Esci',
            )) {
          navigatore.pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.cattura == null ? 'Nuova cattura memorabile' : 'Cattura memorabile'),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            Text('Specie', style: testo.titleMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final s in widget.specie)
                  ChoiceChip(
                    label: Text(s.nome),
                    selected: s.nome == _specie,
                    onSelected: (_) => setState(() {
                      if (s.nome != _specie) _caratteristiche = const [];
                      _specie = s.nome;
                      _senzaSpecie = false;
                    }),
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
                ChoiceChip(
                  label: const Text('Nessuna'),
                  selected: _esca == null,
                  onSelected: (_) => setState(() => _esca = null),
                ),
                for (final e in widget.esche)
                  ChoiceChip(
                    label: Text(e.nome),
                    selected: _esca != null && _stessaEsca(_esca!, e),
                    onSelected: (_) => setState(() => _esca = e),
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
                  'Nessuna: compaiono le caratteristiche contate nelle catture di $_specie.',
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

/// Cattura memorabile in sola lettura, dalla scheda della pescata: foto,
/// specie, esca, caratteristiche e descrizione. Si modifica dal modulo
/// della pescata.
class SchedaCatturaMemorabileScreen extends StatelessWidget {
  const SchedaCatturaMemorabileScreen({super.key, required this.cattura, this.sottotitolo});

  final CatturaMemorabile cattura;

  /// Spot e data della pescata, se si conoscono.
  final String? sottotitolo;

  @override
  Widget build(BuildContext context) {
    final testo = Theme.of(context).textTheme;
    final descrizione = cattura.descrizione?.trim() ?? '';
    return Scaffold(
      appBar: AppBar(title: const Text('Cattura memorabile')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Text(cattura.specieNome, style: testo.headlineSmall),
          if (sottotitolo != null) ...[
            const SizedBox(height: 4),
            Text(sottotitolo!, style: testo.titleMedium),
          ],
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
        ],
      ),
    );
  }
}

bool _stessoNome(String a, String b) => a.trim().toLowerCase() == b.trim().toLowerCase();

bool _stessaEsca(Esca a, Esca b) =>
    a.id != null && b.id != null ? a.id == b.id : _stessoNome(a.nome, b.nome);
