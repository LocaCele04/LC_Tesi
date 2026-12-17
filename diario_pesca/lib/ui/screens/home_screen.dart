import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../mappa/mappa_screen.dart';
import '../state/dipendenze.dart';
import '../state/mappa_state.dart';
import '../state/memoria_ui.dart';
import 'elenco_pescate_screen.dart';
import 'statistiche_screen.dart';

/// Sezioni della schermata principale, nell'ordine della barra in basso.
enum Sezione { pescate, mappa, statistiche }

/// Sezione da aprire all'avvio, da quella salvata nella [MemoriaUi].
///
/// Oggi si salva il nome della sezione. Fino alla versione con tre sezioni
/// (Pescate, Spot, Mappa) si salvava la posizione nella barra: 2 era la
/// Mappa, mentre la sezione Spot (1), che non c'è più, riparte dalle
/// Pescate. Un valore sconosciuto riparte dalle Pescate.
Sezione sezioneDaMemoria(Object? salvata) => switch (salvata) {
      String nome => Sezione.values.asNameMap()[nome] ?? Sezione.pescate,
      2 => Sezione.mappa,
      _ => Sezione.pescate,
    };

/// Schermata principale: le sezioni dell'app (Pescate, Mappa e Statistiche) con la
/// barra di navigazione in basso. Gli spot si trovano dalla mappa (con la
/// ricerca) e dai Cataloghi. Le sezioni restano in memoria passando
/// dall'una all'altra, così non perdono la posizione nell'elenco o
/// l'inquadratura della mappa. La mappa viene creata solo la prima volta
/// che si apre la sua sezione, così non scarica tessere se non serve; lo
/// stesso per le statistiche, che non fanno calcoli finché non si aprono.
///
/// La sezione aperta si ricorda anche dopo la chiusura dell'app (vedi
/// [MemoriaUi]): riaprendola si torna lì, per esempio sulla mappa.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  Sezione _sezione = Sezione.pescate;
  bool _mappaAperta = false;
  bool _statisticheAperte = false;

  @override
  void initState() {
    super.initState();
    _sezione = sezioneDaMemoria(ref.read(memoriaUiProvider).leggi(ChiaviMemoria.sezione));
    _mappaAperta = _sezione == Sezione.mappa;
    _statisticheAperte = _sezione == Sezione.statistiche;
    _eliminaFotoOrfane();
  }

  /// Toglie dalla cartella le foto che nessuna pescata usa più, per esempio
  /// quelle aggiunte a un modulo chiuso senza salvare. Avviene in silenzio:
  /// se qualcosa va storto si riprova al prossimo avvio.
  Future<void> _eliminaFotoOrfane() async {
    try {
      final usate = await ref.read(pescateRepositoryProvider).getPercorsiFoto();
      await ref.read(fotoServiceProvider).eliminaOrfane(usate);
    } catch (e) {
      debugPrint('Pulizia delle foto non riuscita: $e');
    }
  }

  void _apriSezione(Sezione sezione) {
    setState(() {
      _sezione = sezione;
      if (sezione == Sezione.mappa) _mappaAperta = true;
      if (sezione == Sezione.statistiche) _statisticheAperte = true;
    });
    ref.read(memoriaUiProvider).scrivi(ChiaviMemoria.sezione, sezione.name);
  }

  @override
  Widget build(BuildContext context) {
    // Un'altra schermata ha chiesto di mostrare uno spot sulla mappa: si
    // apre la sezione Mappa, che si centra da sola sullo spot.
    ref.listen<String?>(spotDaMostrareProvider, (_, nome) {
      if (nome != null && _sezione != Sezione.mappa) _apriSezione(Sezione.mappa);
    });
    return Scaffold(
      body: IndexedStack(
        index: _sezione.index,
        children: [
          const ElencoPescateScreen(),
          if (_mappaAperta) const MappaScreen() else const SizedBox.shrink(),
          if (_statisticheAperte) const StatisticheScreen() else const SizedBox.shrink(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _sezione.index,
        onDestinationSelected: (i) => _apriSezione(Sezione.values[i]),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.book_outlined),
            selectedIcon: Icon(Icons.book),
            label: 'Pescate',
          ),
          NavigationDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map),
            label: 'Mappa',
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_outlined),
            selectedIcon: Icon(Icons.bar_chart),
            label: 'Statistiche',
          ),
        ],
      ),
    );
  }
}
