import 'dart:io';
import 'dart:math';

import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;

import '../models/foto.dart';

/// Da dove arrivano le immagini: la galleria o la fotocamera del telefono.
/// Restituisce i percorsi di file temporanei, già ridotti e compressi.
/// Nei test si sostituisce con una versione finta.
abstract interface class SorgenteImmagini {
  /// Una o più foto scelte dalla galleria; lista vuota se l'utente annulla.
  Future<List<String>> dallaGalleria();

  /// Una foto scattata ora; `null` se l'utente annulla.
  Future<String?> dallaFotocamera();
}

/// Galleria e fotocamera di Android, con `image_picker`. La riduzione a
/// [FotoService.latoMassimo] pixel e la compressione JPEG le fa già il
/// plugin, con il codice nativo del telefono (INT-SW-03).
///
/// Su Android 13 e successivi la galleria usa il selettore di foto di
/// sistema, che non richiede permessi: l'app vede solo le foto scelte.
class SorgenteImmaginiDiSistema implements SorgenteImmagini {
  const SorgenteImmaginiDiSistema();

  static final _selettore = ImagePicker();

  @override
  Future<List<String>> dallaGalleria() async {
    final scelte = await _selettore.pickMultiImage(
      maxWidth: FotoService.latoMassimo.toDouble(),
      maxHeight: FotoService.latoMassimo.toDouble(),
      imageQuality: FotoService.qualita,
    );
    return [for (final f in scelte) f.path];
  }

  @override
  Future<String?> dallaFotocamera() async {
    final scattata = await _selettore.pickImage(
      source: ImageSource.camera,
      maxWidth: FotoService.latoMassimo.toDouble(),
      maxHeight: FotoService.latoMassimo.toDouble(),
      imageQuality: FotoService.qualita,
    );
    return scattata?.path;
  }
}

/// Crea l'anteprima di [origine] in [destinazione] (JPEG).
typedef CreaAnteprima = Future<void> Function(String origine, String destinazione);

/// Anteprima con `flutter_image_compress` (codice nativo, veloce): lato
/// corto di [FotoService.latoAnteprima] pixel.
Future<void> anteprimaNativa(String origine, String destinazione) async {
  final risultato = await FlutterImageCompress.compressAndGetFile(
    origine,
    destinazione,
    minWidth: FotoService.latoAnteprima,
    minHeight: FotoService.latoAnteprima,
    quality: 70,
  );
  if (risultato == null) throw FileSystemException('Anteprima non creata', destinazione);
}

/// Acquisizione e archiviazione delle foto (REQ-FUN-07, INT-HW-01,
/// INT-SW-03, REQ-DES-03).
///
/// Una foto scelta dalla galleria o scattata viene **copiata** nella
/// cartella delle foto dell'app, già ridotta a [latoMassimo] pixel sul lato
/// lungo e compressa in JPEG; accanto si crea un'anteprima piccola, usata
/// negli elenchi. L'originale nella galleria resta dov'è.
///
/// Il database registra i percorsi **relativi** alla cartella delle foto
/// (es. `20261210_163015_a1b2.jpg` e `anteprime/20261210_163015_a1b2.jpg`):
/// così restano validi dopo un ripristino su un altro telefono, e il backup
/// salva i file con lo stesso percorso.
///
/// La copia ridotta perde i metadati dell'originale (posizione GPS, modello
/// del telefono): una protezione in più, visto che le foto finiscono anche
/// nel backup.
class FotoService {
  FotoService({
    required this.cartella,
    this.sorgente = const SorgenteImmaginiDiSistema(),
    this.creaAnteprima = anteprimaNativa,
    this.orologio = DateTime.now,
    Random? casuale,
  }) : _casuale = casuale ?? Random();

  /// Lato lungo massimo delle foto salvate, in pixel.
  static const latoMassimo = 1600;

  /// Qualità JPEG delle foto salvate (0–100).
  static const qualita = 85;

  /// Lato corto delle anteprime, in pixel.
  static const latoAnteprima = 320;

  /// Sottocartella delle anteprime.
  static const cartellaAnteprime = 'anteprime';

  /// Cartella delle foto dell'app.
  final Directory cartella;
  final SorgenteImmagini sorgente;
  final CreaAnteprima creaAnteprima;
  final DateTime Function() orologio;
  final Random _casuale;

  /// File di una foto, dal percorso relativo registrato nel database.
  File file(String relativo) => File(p.join(cartella.path, relativo));

  /// Foto scelte dalla galleria e già copiate nella cartella dell'app; non
  /// ancora nel database: lo saranno quando si salva la pescata.
  Future<List<Foto>> dallaGalleria() async => _importa(await sorgente.dallaGalleria());

  /// Foto scattata ora e già copiata nella cartella dell'app.
  Future<Foto?> dallaFotocamera() async {
    final scattata = await sorgente.dallaFotocamera();
    if (scattata == null) return null;
    final importate = await _importa([scattata]);
    return importate.isEmpty ? null : importate.single;
  }

  Future<List<Foto>> _importa(List<String> temporanei) async {
    await Directory(p.join(cartella.path, cartellaAnteprime)).create(recursive: true);
    final foto = <Foto>[];
    for (final temporaneo in temporanei) {
      final nome = '${_nomeNuovo()}.jpg';
      final relativo = nome;
      final relativoAnteprima = p.posix.join(cartellaAnteprime, nome);
      await File(temporaneo).copy(file(relativo).path);
      try {
        await creaAnteprima(file(relativo).path, file(relativoAnteprima).path);
      } on Object {
        // Senza anteprima si usa la foto stessa: più lenta da mostrare, ma
        // la foto non si perde.
        await File(temporaneo).copy(file(relativoAnteprima).path);
      }
      try {
        await File(temporaneo).delete();
      } on FileSystemException {
        // Il file temporaneo lo pulirà comunque il sistema.
      }
      foto.add(Foto(percorso: relativo, percorsoThumbnail: relativoAnteprima));
    }
    return foto;
  }

  /// Nome unico: data e ora più quattro caratteri a caso.
  String _nomeNuovo() {
    final t = orologio();
    String due(int n) => n.toString().padLeft(2, '0');
    const lettere = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final caso = String.fromCharCodes([
      for (var i = 0; i < 4; i++) lettere.codeUnitAt(_casuale.nextInt(lettere.length)),
    ]);
    return '${t.year}${due(t.month)}${due(t.day)}_${due(t.hour)}${due(t.minute)}${due(t.second)}_$caso';
  }

  /// Elimina i file della cartella che nessuna riga del database usa
  /// ([usati]: percorsi relativi): foto scelte in un modulo poi chiuso senza
  /// salvare, o rimaste da un salvataggio interrotto. Restituisce quanti
  /// file ha eliminato. Si chiama all'avvio, quando nessun modulo è aperto.
  Future<int> eliminaOrfane(Set<String> usati) async {
    if (!await cartella.exists()) return 0;
    var eliminati = 0;
    await for (final elemento in cartella.list(recursive: true)) {
      if (elemento is! File) continue;
      final relativo = p.relative(elemento.path, from: cartella.path).replaceAll(r'\', '/');
      if (usati.contains(relativo)) continue;
      try {
        await elemento.delete();
        eliminati++;
      } on FileSystemException {
        // File in uso o già rimosso: ci si riprova al prossimo avvio.
      }
    }
    return eliminati;
  }
}
