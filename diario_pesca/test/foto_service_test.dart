import 'dart:io';
import 'dart:math';

import 'package:diario_pesca/data/archivio_foto.dart';
import 'package:diario_pesca/services/foto_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// Galleria e fotocamera finte: restituiscono file temporanei creati qui,
/// come farebbe `image_picker`.
class _SorgenteFinta implements SorgenteImmagini {
  _SorgenteFinta(this.cartella);

  final Directory cartella;
  int _creati = 0;

  /// Foto che la galleria restituirà (contenuti dei file).
  List<String> galleria = [];

  /// Contenuto della foto scattata; `null` = scatto annullato.
  String? scatto;

  /// Percorsi dei file temporanei consegnati.
  final consegnati = <String>[];

  String _temporaneo(String contenuto) {
    final file = File(p.join(cartella.path, 'temp_${_creati++}.jpg'))..writeAsStringSync(contenuto);
    consegnati.add(file.path);
    return file.path;
  }

  @override
  Future<List<String>> dallaGalleria() async => [for (final c in galleria) _temporaneo(c)];

  @override
  Future<String?> dallaFotocamera() async => scatto == null ? null : _temporaneo(scatto!);
}

void main() {
  late Directory radice;
  late Directory cartellaFoto;
  late _SorgenteFinta sorgente;

  setUp(() {
    radice = Directory.systemTemp.createTempSync('foto_service_test_');
    cartellaFoto = Directory(p.join(radice.path, 'foto'));
    final temporanei = Directory(p.join(radice.path, 'temp'))..createSync();
    sorgente = _SorgenteFinta(temporanei);
  });

  tearDown(() => radice.deleteSync(recursive: true));

  /// Anteprima finta: scrive "anteprima di" + il contenuto della foto.
  Future<void> anteprimaFinta(String origine, String destinazione) async {
    File(destinazione).writeAsStringSync('anteprima di ${File(origine).readAsStringSync()}');
  }

  FotoService servizio({CreaAnteprima? creaAnteprima}) => FotoService(
        cartella: cartellaFoto,
        sorgente: sorgente,
        creaAnteprima: creaAnteprima ?? anteprimaFinta,
        orologio: () => DateTime(2026, 12, 10, 16, 30, 5),
        casuale: Random(1),
      );

  group('FotoService - Acquisizione', () {
    test('copia le foto della galleria nella cartella, con anteprima e percorsi relativi', () async {
      sorgente.galleria = ['uno', 'due'];
      final foto = await servizio().dallaGalleria();

      expect(foto, hasLength(2));
      for (final f in foto) {
        // Nome con data e ora, relativo alla cartella delle foto
        expect(f.percorso, matches(RegExp(r'^20261210_163005_[a-z0-9]{4}\.jpg$')));
        expect(f.percorsoThumbnail, 'anteprime/${f.percorso}');
        expect(f.id, isNull); // nel database solo salvando la pescata
      }
      expect(foto[0].percorso, isNot(foto[1].percorso));
      final s = servizio();
      expect(s.file(foto[0].percorso).readAsStringSync(), 'uno');
      expect(s.file(foto[1].percorsoThumbnail).readAsStringSync(), 'anteprima di due');
      // I file temporanei della galleria non restano
      expect(sorgente.consegnati.where((t) => File(t).existsSync()), isEmpty);
    });

    test('fotocamera: una foto scattata, nulla se lo scatto si annulla', () async {
      expect(await servizio().dallaFotocamera(), isNull);
      expect(await servizio().dallaGalleria(), isEmpty);

      sorgente.scatto = 'scatto';
      final foto = await servizio().dallaFotocamera();
      expect(foto, isNotNull);
      expect(servizio().file(foto!.percorso).readAsStringSync(), 'scatto');
    });

    test('se l\'anteprima non si crea si usa una copia della foto', () async {
      sorgente.galleria = ['grande'];
      final foto = await servizio(
        creaAnteprima: (origine, destinazione) async => throw const FileSystemException('rotto'),
      ).dallaGalleria();

      expect(servizio().file(foto.single.percorsoThumbnail).readAsStringSync(), 'grande');
    });
  });

  group('FotoService - Pulizia', () {
    test('eliminaOrfane toglie solo i file che il database non usa', () async {
      sorgente.galleria = ['tenuta', 'scartata'];
      final s = servizio();
      final foto = await s.dallaGalleria();
      final tenuta = foto[0];
      final scartata = foto[1];

      final eliminati = await s.eliminaOrfane({tenuta.percorso, tenuta.percorsoThumbnail});

      expect(eliminati, 2); // foto e anteprima della scartata
      expect(s.file(tenuta.percorso).existsSync(), isTrue);
      expect(s.file(tenuta.percorsoThumbnail).existsSync(), isTrue);
      expect(s.file(scartata.percorso).existsSync(), isFalse);
      expect(s.file(scartata.percorsoThumbnail).existsSync(), isFalse);
    });

    test('senza cartella delle foto non c\'è niente da pulire', () async {
      expect(await servizio().eliminaOrfane({}), 0);
    });
  });

  group('ArchivioFoto', () {
    test('elimina i file dai percorsi relativi alla cartella e ignora quelli assenti', () async {
      sorgente.galleria = ['uno'];
      final foto = (await servizio().dallaGalleria()).single;
      final archivio = ArchivioFoto(cartella: cartellaFoto);

      await archivio.eliminaFile([foto.percorso, foto.percorsoThumbnail, 'mai_esistita.jpg']);

      expect(servizio().file(foto.percorso).existsSync(), isFalse);
      expect(servizio().file(foto.percorsoThumbnail).existsSync(), isFalse);
    });
  });
}
