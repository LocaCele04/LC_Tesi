import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../models/foto.dart';
import '../state/dipendenze.dart';

// Componenti per mostrare e aggiungere foto: usati dal modulo e dalla scheda
// della pescata, e in futuro da catture memorabili ed esche.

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
/// Con [onTogli] ogni anteprima ha una ✕ per togliere la foto.
class AnteprimeFoto extends StatelessWidget {
  const AnteprimeFoto({super.key, required this.foto, this.onTogli});

  final List<Foto> foto;
  final ValueChanged<Foto>? onTogli;

  static const lato = 96.0;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: lato,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: foto.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) => Stack(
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
        ),
      ),
    );
  }
}

/// Sezione "Foto" di un modulo: anteprime con la ✕ e il pulsante per
/// aggiungerne dalla galleria o dalla fotocamera.
class SezioneFoto extends ConsumerStatefulWidget {
  const SezioneFoto({super.key, required this.foto, required this.onAggiunte, required this.onTogli});

  final List<Foto> foto;
  final ValueChanged<List<Foto>> onAggiunte;
  final ValueChanged<Foto> onTogli;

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
          AnteprimeFoto(foto: widget.foto, onTogli: widget.onTogli),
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
