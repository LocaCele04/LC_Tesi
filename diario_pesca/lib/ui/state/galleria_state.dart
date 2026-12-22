import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/pescate/voce_galleria.dart';
import 'dipendenze.dart';
import 'pescate_state.dart';

/// Filtro della galleria: anno e specie, `null` per tutti.
typedef FiltroGalleria = ({int? anno, String? specie});

/// Tutte le catture da ricordare, dalla più recente. Dipende dall'elenco
/// delle pescate, quindi si aggiorna dopo ogni salvataggio o eliminazione.
final galleriaProvider = FutureProvider.autoDispose<List<VoceGalleria>>((ref) async {
  await ref.watch(elencoPescateProvider.future);
  return ref.watch(pescateRepositoryProvider).getGalleria();
});

/// Filtro scelto nella galleria. Resta finché l'app è aperta.
final filtroGalleriaProvider = NotifierProvider<FiltroGalleriaNotifier, FiltroGalleria>(FiltroGalleriaNotifier.new);

class FiltroGalleriaNotifier extends Notifier<FiltroGalleria> {
  @override
  FiltroGalleria build() => (anno: null, specie: null);

  void scegliAnno(int? anno) => state = (anno: anno, specie: state.specie);

  void scegliSpecie(String? specie) => state = (anno: state.anno, specie: specie);

  void azzera() => state = (anno: null, specie: null);
}

/// Le [voci] che rispettano il [filtro], nello stesso ordine.
List<VoceGalleria> filtraGalleria(List<VoceGalleria> voci, FiltroGalleria filtro) => [
      for (final v in voci)
        if ((filtro.anno == null || v.data.year == filtro.anno) &&
            (filtro.specie == null || v.cattura.specieNome == filtro.specie))
          v,
    ];

/// Anni con catture da ricordare, dal più recente: le scelte del filtro.
List<int> anniGalleria(List<VoceGalleria> voci) => {for (final v in voci) v.data.year}.toList()..sort((a, b) => b - a);

/// Specie con catture da ricordare, in ordine alfabetico: le scelte del
/// filtro.
List<String> specieGalleria(List<VoceGalleria> voci) =>
    {for (final v in voci) v.cattura.specieNome}.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
