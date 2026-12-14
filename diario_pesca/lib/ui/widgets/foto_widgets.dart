import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../models/foto.dart';
import '../state/dipendenze.dart';

// Componenti per mostrare, aggiungere e riordinare foto: usati da moduli e
// schede di pescate, catture memorabili ed esche.

/// Immagine di una foto dal percorso relativo registrato nel database. Se il
/// file manca (per esempio un backup ripristinato senza foto) mostra
/// un'icona al posto dell'immagine, invece di un errore.
class ImmagineFoto extends ConsumerWidget {
  const ImmagineFoto(this.relativo, {super.key, this.fit = BoxFit.cover});

  final String relativo;
  final BoxFit fit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cartella = ref.watch(cartellaFotoProvider);
    return Image.file(
      File(p.join(cartella.path, relativo)),
      fit: fit,
      errorBuilder: (context, errore, traccia) => ColoredBox(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: const Center(child: Icon(Icons.broken_image_outlined)),
      ),
    );
  }
}

/// Fila di anteprime: toccandone una si apre la galleria a tutto schermo.
/// Con [onTogli] ogni anteprima ha una ✕ per togliere la foto. Con
/// [onRiordina] (nei moduli) tenendo premuta un'anteprima la si trascina
/// prima o dopo le altre; l'ordine nuovo arriva come elenco completo. Le
/// foto si salvano in quell'ordine, che è anche quello della galleria.
class AnteprimeFoto extends StatelessWidget {
  const AnteprimeFoto({super.key, required this.foto, this.onTogli, this.onRiordina});

  final List<Foto> foto;
  final ValueChanged<Foto>? onTogli;
  final ValueChanged<List<Foto>>? onRiordina;

  static const lato = 96.0;

  Widget _anteprima(BuildContext context, int i) => Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox.square(
              dimension: lato,
              child: InkWell(
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => GalleriaFotoScreen(foto: foto, iniziale: i),
                  ),
                ),
                child: ImmagineFoto(foto[i].percorsoThumbnail),
              ),
            ),
          ),
          if (onTogli != null)
            Positioned(
              top: 2,
              right: 2,
              child: IconButton.filledTonal(
                tooltip: 'Togli la foto',
                visualDensity: VisualDensity.compact,
                iconSize: 18,
                onPressed: () => onTogli!(foto[i]),
                icon: const Icon(Icons.close),
              ),
            ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final riordina = onRiordina;
    if (riordina == null || foto.length < 2) {
      return SizedBox(
        height: lato,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: foto.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: _anteprima,
        ),
      );
    }
    return SizedBox(
      height: lato,
      child: ReorderableListView.builder(
        scrollDirection: Axis.horizontal,
        // Si trascina tenendo premuta la foto, non da una maniglia.
        buildDefaultDragHandles: false,
        itemCount: foto.length,
        // onReorderItem dà la posizione finale, già corretta per la foto tolta.
        onReorderItem: (da, a) {
          final nuove = [...foto];
          nuove.insert(a, nuove.removeAt(da));
          riordina(nuove);
        },
        itemBuilder: (context, i) => Padding(
          key: ValueKey(foto[i].percorso),
          padding: const EdgeInsets.only(right: 8),
          child: ReorderableDelayedDragStartListener(
            index: i,
            child: _anteprima(context, i),
          ),
        ),
      ),
    );
  }
}

/// Sezione "Foto" di un modulo: anteprime con la ✕, da riordinare tenendole
/// premute, e i pulsanti per aggiungerne dalla galleria o dalla fotocamera.
class SezioneFoto extends ConsumerStatefulWidget {
  const SezioneFoto({
    super.key,
    required this.foto,
    required this.onAggiunte,
    required this.onTogli,
    required this.onRiordina,
  });

  final List<Foto> foto;
  final ValueChanged<List<Foto>> onAggiunte;
  final ValueChanged<Foto> onTogli;

  /// Nuovo ordine delle foto, dopo averne trascinata una.
  final ValueChanged<List<Foto>> onRiordina;

  @override
  ConsumerState<SezioneFoto> createState() => _SezioneFotoState();
}

class _SezioneFotoState extends ConsumerState<SezioneFoto> {
  bool _inCorso = false;

  Future<void> _aggiungi(bool fotocamera) async {
    final servizio = ref.read(fotoServiceProvider);
    final messaggi = ScaffoldMessenger.of(context);
    setState(() => _inCorso = true);
    try {
      final nuove = <Foto>[];
      if (fotocamera) {
        final scattata = await servizio.dallaFotocamera();
        if (scattata != null) nuove.add(scattata);
      } else {
        nuove.addAll(await servizio.dallaGalleria());
      }
      if (nuove.isNotEmpty) widget.onAggiunte(nuove);
    } catch (e) {
      messaggi.showSnackBar(SnackBar(content: Text('Foto non aggiunta: $e')));
    } finally {
      if (mounted) setState(() => _inCorso = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.foto.isNotEmpty) ...[
          AnteprimeFoto(foto: widget.foto, onTogli: widget.onTogli, onRiordina: widget.onRiordina),
          if (widget.foto.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Tieni premuta una foto per spostarla.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          const SizedBox(height: 8),
        ],
        if (_inCorso)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: LinearProgressIndicator(),
          )
        else
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => _aggiungi(false),
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('Dalla galleria'),
              ),
              OutlinedButton.icon(
                onPressed: () => _aggiungi(true),
                icon: const Icon(Icons.photo_camera_outlined),
                label: const Text('Scatta'),
              ),
            ],
          ),
      ],
    );
  }
}

/// Foto a tutto schermo: si scorre tra le foto e si ingrandisce con due
/// dita. Mostra le foto intere, non le anteprime.
class GalleriaFotoScreen extends StatefulWidget {
  const GalleriaFotoScreen({super.key, required this.foto, this.iniziale = 0});

  final List<Foto> foto;
  final int iniziale;

  @override
  State<GalleriaFotoScreen> createState() => _GalleriaFotoScreenState();
}

class _GalleriaFotoScreenState extends State<GalleriaFotoScreen> {
  late final _pagine = PageController(initialPage: widget.iniziale);
  late int _attuale = widget.iniziale;

  @override
  void dispose() {
    _pagine.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text('${_attuale + 1} di ${widget.foto.length}'),
      ),
      body: PageView.builder(
        controller: _pagine,
        itemCount: widget.foto.length,
        onPageChanged: (i) => setState(() => _attuale = i),
        itemBuilder: (context, i) => InteractiveViewer(
          maxScale: 5,
          child: Center(child: ImmagineFoto(widget.foto[i].percorso, fit: BoxFit.contain)),
        ),
      ),
    );
  }
}
