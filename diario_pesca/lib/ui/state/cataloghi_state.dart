import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart' show DatabaseException;

import '../../models/catalogo/caratteristica.dart';
import '../../models/catalogo/condizione.dart';
import '../../repositories/eccezioni.dart';
import 'catalogo_state.dart';
import 'dipendenze.dart';
import 'mappa_state.dart';
import 'pescate_state.dart';
import 'spot_state.dart';

// Dati delle schermate "Cataloghi": gli elenchi completi (anche gli
// elementi nascosti) e quante pescate o spot usano ogni elemento, per
// decidere se proporre "Elimina" (mai usato) o "Nascondi".
//
// Sono tutti `autoDispose`: quando si esce dai cataloghi vengono scartati e
// alla riapertura si rileggono dal database. Così i conteggi sono sempre
// aggiornati, anche dopo modifiche fatte altrove (una pescata salvata, un
// ripristino, l'import), senza dover ricordare ogni volta di invalidarli.

/// Tutte le condizioni con tutti i valori, anche disattivati.
final condizioniCatalogoProvider = FutureProvider.autoDispose<List<Condizione>>(
  (ref) => ref.watch(catalogoRepositoryProvider).getCondizioni(),
);

/// Ambienti in cui ogni condizione viene proposta (id → nomi).
final ambientiPerCondizioneProvider = FutureProvider.autoDispose<Map<int, List<String>>>(
  (ref) => ref.watch(catalogoRepositoryProvider).getAmbientiPerCondizione(),
);

/// Tutte le caratteristiche di tutte le specie.
final tutteCaratteristicheProvider = FutureProvider.autoDispose<List<Caratteristica>>(
  (ref) => ref.watch(catalogoRepositoryProvider).getCaratteristiche(),
);

final pescatePerEscaProvider = FutureProvider.autoDispose<Map<int, int>>(
  (ref) => ref.watch(catalogoRepositoryProvider).pescatePerEsca(),
);

final pescatePerSpecieProvider = FutureProvider.autoDispose<Map<String, int>>(
  (ref) => ref.watch(catalogoRepositoryProvider).pescatePerSpecie(),
);

final pescatePerCaratteristicaProvider = FutureProvider.autoDispose<Map<int, int>>(
  (ref) => ref.watch(catalogoRepositoryProvider).pescatePerCaratteristica(),
);

final pescatePerValoreProvider = FutureProvider.autoDispose<Map<int, int>>(
  (ref) => ref.watch(catalogoRepositoryProvider).pescatePerValore(),
);

/// Spot per categoria e per ambiente: calcolati dall'elenco degli spot,
/// così si aggiornano da soli quando uno spot viene salvato o spostato,
/// anche dal suo modulo.
final spotPerCategoriaProvider = FutureProvider.autoDispose<Map<String, int>>((ref) async {
  final conteggi = <String, int>{};
  for (final s in await ref.watch(elencoSpotProvider.future)) {
    conteggi[s.categoriaNome] = (conteggi[s.categoriaNome] ?? 0) + 1;
  }
  return conteggi;
});

final spotPerAmbienteProvider = FutureProvider.autoDispose<Map<String, int>>((ref) async {
  final conteggi = <String, int>{};
  for (final s in await ref.watch(elencoSpotProvider.future)) {
    conteggi[s.ambiente] = (conteggi[s.ambiente] ?? 0) + 1;
  }
  return conteggi;
});

/// Fa rileggere tutto ciò che dipende dai cataloghi dopo una modifica:
/// i cataloghi stessi, i moduli e le schermate che mostrano nomi di esche,
/// specie, condizioni, categorie o ambienti (una rinomina cambia anche le
/// pescate e gli spot che li usano).
void ricaricaCataloghi(WidgetRef ref) {
  ref
    ..invalidate(condizioniCatalogoProvider)
    ..invalidate(ambientiPerCondizioneProvider)
    ..invalidate(tutteCaratteristicheProvider)
    ..invalidate(pescatePerEscaProvider)
    ..invalidate(pescatePerSpecieProvider)
    ..invalidate(pescatePerCaratteristicaProvider)
    ..invalidate(pescatePerValoreProvider)
    ..invalidate(spotPerCategoriaProvider)
    ..invalidate(spotPerAmbienteProvider)
    ..invalidate(escheProvider)
    ..invalidate(specieProvider)
    ..invalidate(caratteristicheProvider)
    ..invalidate(condizioniPerFormProvider)
    ..invalidate(nomiCondizioniProvider)
    ..invalidate(categorieProvider)
    ..invalidate(ambientiProvider)
    ..invalidate(elencoSpotProvider)
    ..invalidate(dettaglioSpotProvider)
    ..invalidate(spotSullaMappaProvider)
    ..invalidate(elencoPescateProvider)
    ..invalidate(dettaglioPescataProvider);
}

/// Messaggio per l'utente quando una modifica ai cataloghi non riesce.
String messaggioErroreCatalogo(Object errore) => switch (errore) {
      ElementoInUsoException(:final nome, :final pescate) =>
        '"$nome" compare in ${pescate == 1 ? 'una pescata' : '$pescate pescate'}: '
            'non si può eliminare, si può solo nascondere.',
      DatabaseException e when e.isUniqueConstraintError() => 'Esiste già un elemento con questo nome.',
      DatabaseException e when e.toString().contains('FOREIGN KEY') =>
        'L\'elemento è ancora usato: non si può eliminare.',
      StateError(:final message) => message,
      _ => 'Operazione non riuscita: $errore',
    };
