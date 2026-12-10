import 'dart:io';

import 'package:path/path.dart' as p;

/// Accesso ai file immagine sul file system del dispositivo.
///
/// È la seconda sorgente dati dell'app, accanto al database SQLite: il
/// database conserva solo i percorsi delle foto, relativi alla [cartella]
/// delle foto (REQ-DES-03); i file veri stanno sul disco. I repository usano
/// questa classe per cancellare i file rimasti senza riferimento dopo una
/// modifica o un'eliminazione, sempre dopo il commit della transazione, così
/// un errore nel database non fa perdere foto ancora referenziate.
///
/// Acquisizione, compressione e anteprime spettano a `FotoService`.
class ArchivioFoto {
  const ArchivioFoto({this.cartella});

  /// Cartella delle foto, a cui sono relativi i percorsi del database.
  /// `null` nei test che usano percorsi fittizi.
  final Directory? cartella;

  /// Elimina i file indicati (percorsi relativi alla [cartella], o
  /// assoluti). File già assenti o percorsi non validi (es. percorsi
  /// fittizi nei test) vengono ignorati.
  Future<void> eliminaFile(Iterable<String> percorsi) async {
    for (final percorso in percorsi) {
      try {
        final completo =
            cartella != null && p.isRelative(percorso) ? p.join(cartella!.path, percorso) : percorso;
        final file = File(completo);
        if (await file.exists()) {
          await file.delete();
        }
      } on FileSystemException {
        // File già rimosso o non accessibile: nulla da fare.
      }
    }
  }
}
