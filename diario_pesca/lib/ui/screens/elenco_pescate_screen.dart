import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/pescate/pescata.dart';
import '../../services/meteo_service.dart';
import '../state/pescate_state.dart';
import '../state/spot_state.dart';
import '../widgets/colori.dart';
import '../widgets/etichette.dart';
import '../widgets/guida_vuota.dart';
import '../widgets/icone.dart';
import '../widgets/vista_asincrona.dart';
import 'backup_screen.dart';
import 'cataloghi/cataloghi_screen.dart';
import 'galleria_screen.dart';
import 'importa_screen.dart';
import 'registra_pescata_screen.dart';
import 'scheda_pescata_screen.dart';

/// Elenco delle pescate dalla più recente, divise per mese (scheda
/// "Pescate" della schermata principale). Per ogni pescata: data, fascia,
/// spot, totale delle catture e, se manca, il meteo da scaricare.
/// Dal menu in alto si scarica il meteo di tutte le pescate che non l'hanno.
class ElencoPescateScreen extends ConsumerWidget {
  const ElencoPescateScreen({super.key});

  Future<void> _aggiornaMeteo(BuildContext context, WidgetRef ref) async {
    final messaggi = ScaffoldMessenger.of(context);
    try {
      final esito = await ref.read(aggiornamentoMeteoProvider.notifier).aggiorna();
      if (esito != null) {
        messaggi..clearSnackBars()..showSnackBar(SnackBar(content: Text(descriviEsitoMeteo(esito))));
      }
    } catch (e) {
      messaggi..clearSnackBars()..showSnackBar(SnackBar(content: Text('Meteo non scaricato: $e')));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final elenco = ref.watch(elencoPescateProvider);
    final scaricando = ref.watch(aggiornamentoMeteoProvider).isLoading;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pescate'),
        actions: [
          if (scaricando)
            const Padding(
              padding: EdgeInsets.all(14),
              child: SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else
            IconButton(
              tooltip: 'Scarica il meteo mancante',
              onPressed: () => _aggiornaMeteo(context, ref),
              icon: const Icon(Icons.cloud_download_outlined),
            ),
          IconButton(
            tooltip: 'Catture da ricordare',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const GalleriaScreen()),
            ),
            icon: const Icon(Icons.photo_library_outlined),
          ),
          PopupMenuButton<String>(
            onSelected: (voce) => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => switch (voce) {
                  'cataloghi' => const CataloghiScreen(),
                  'importa' => const ImportaScreen(),
                  _ => const BackupScreen(),
                },
              ),
            ),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'cataloghi', child: Text('Cataloghi')),
              PopupMenuItem(value: 'backup', child: Text('Backup e ripristino')),
              // Import dello storico: solo con `flutter run`, non nell'app
              // distribuita (vedi REQ-FUN-19).
              if (kDebugMode) PopupMenuItem(value: 'importa', child: Text('Importa dati')),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        // Le schede della home restano tutte montate: senza tag diversi i
        // pulsanti si contendono l'animazione di passaggio tra le pagine.
        heroTag: null,
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const RegistraPescataScreen()),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Nuova pescata'),
      ),
      body: VistaAsincrona<List<Pescata>>(
        valore: elenco,
        riprova: () => ref.invalidate(elencoPescateProvider),
        dati: (pescate) => RefreshIndicator(
          onRefresh: () => ref.refresh(elencoPescateProvider.future),
          child: pescate.isEmpty
              ? ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: const [_ElencoVuoto()],
                )
              : _Elenco(pescate: pescate),
        ),
      ),
    );
  }
}

/// Elenco vuoto. Al primo avvio (nessuno spot) spiega da dove si parte e
/// propone anche di ripristinare un backup, per chi cambia telefono o
/// reinstalla l'app; con degli spot ma nessuna pescata, solo l'invito a
/// registrare la prima.
class _ElencoVuoto extends ConsumerWidget {
  const _ElencoVuoto();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final navigatore = Navigator.of(context);
    void nuovaPescata() => navigatore.push(MaterialPageRoute<void>(builder: (_) => const RegistraPescataScreen()));
    final stile = StileSezione.di(Icons.menu_book_outlined, StileSezione.verdeAcqua);
    final senzaSpot = ref.watch(elencoSpotProvider).value?.isEmpty ?? true;
    if (!senzaSpot) {
      return GuidaVuota(
        stile: stile,
        titolo: 'Nessuna pescata registrata.',
        testo: 'Registra la prima uscita: lo spot, la fascia oraria, le catture. '
            'Il meteo si scarica da solo quando c\'è internet.',
        azione: nuovaPescata,
        etichettaAzione: 'Registra la prima pescata',
      );
    }
    return GuidaVuota(
      stile: stile,
      titolo: 'Benvenuto nel tuo diario di pesca',
      testo: 'Ogni pescata si registra in uno spot, il tratto di torrente o di lago dove hai pescato. '
          'Puoi creare lo spot mentre registri la prima pescata, oppure prima dalla Mappa con «Disegna».\n\n'
          'Con le uscite registrate, le Statistiche ti mostrano dove, quando e con che meteo peschi meglio.',
      azione: nuovaPescata,
      etichettaAzione: 'Registra la prima pescata',
      altraAzione: () => navigatore.push(MaterialPageRoute<void>(builder: (_) => const BackupScreen())),
      etichettaAltraAzione: 'Hai un backup? Ripristinalo',
    );
  }
}

/// Frase per l'utente sull'esito di uno scaricamento del meteo.
String descriviEsitoMeteo(EsitoAggiornamentoMeteo esito) {
  if (esito.completate == 0 && esito.incomplete == 0 && esito.errori == 0) {
    return 'Il meteo delle pescate passate è già tutto scaricato.';
  }
  final parti = <String>[
    if (esito.completate > 0)
      esito.completate == 1 ? 'meteo scaricato per 1 pescata' : 'meteo scaricato per ${esito.completate} pescate',
    if (esito.incomplete > 0) '${esito.incomplete} ancora incomplete',
    if (esito.errori > 0) 'errori di rete: riprova più tardi',
  ];
  if (parti.isEmpty) return 'Nessun nuovo dato meteo.';
  final frase = parti.join(', ');
  return '${frase[0].toUpperCase()}${frase.substring(1)}.';
}

/// Pescate dello stesso giorno, ordinate per fascia oraria: nello stesso
/// giorno si pescano spesso più tratti, e ognuno è una pescata a sé.
class GiornataDiPesca {
  GiornataDiPesca(this.data, List<Pescata> pescate)
      : pescate = [...pescate]
          ..sort((a, b) {
            final perFascia = a.fasciaOraria.index.compareTo(b.fasciaOraria.index);
            return perFascia != 0 ? perFascia : (a.id ?? 0).compareTo(b.id ?? 0);
          });

  final DateTime data;
  final List<Pescata> pescate;

  /// Raggruppa per giorno un elenco già ordinato per data (dal più recente),
  /// mantenendo l'ordine dei giorni.
  static List<GiornataDiPesca> raggruppa(List<Pescata> pescate) {
    final giorni = <GiornataDiPesca>[];
    var inCorso = <Pescata>[];
    DateTime? giorno;
    for (final p in pescate) {
      final data = DateTime(p.data.year, p.data.month, p.data.day);
      if (data != giorno) {
        if (giorno != null) giorni.add(GiornataDiPesca(giorno, inCorso));
        giorno = data;
        inCorso = [];
      }
      inCorso.add(p);
    }
    if (giorno != null) giorni.add(GiornataDiPesca(giorno, inCorso));
    return giorni;
  }
}

class _Elenco extends ConsumerWidget {
  const _Elenco({required this.pescate});

  final List<Pescata> pescate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final totali = ref.watch(totaliCattureProvider).value ?? const {};
    final senzaMeteo = ref.watch(pescateSenzaMeteoProvider).value ?? const {};
    final icone = ref.watch(iconeCondizioniProvider).value ?? const <int, List<String>>{};
    final conFoto = ref.watch(pescateConFotoProvider).value ?? const <int>{};
    final conMemorabili = ref.watch(pescateConMemorabiliProvider).value ?? const <int>{};

    final righe = <Widget>[];
    String? meseCorrente;
    for (final giornata in GiornataDiPesca.raggruppa(pescate)) {
      final mese = formattaMese(giornata.data);
      if (mese != meseCorrente) {
        meseCorrente = mese;
        righe.add(_TitoloMese(mese));
      }
      righe.add(_Giornata(
        giornata: giornata,
        totali: totali,
        senzaMeteo: senzaMeteo,
        icone: icone,
        conFoto: conFoto,
        conMemorabili: conMemorabili,
      ));
    }
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 88),
      children: righe,
    );
  }
}

/// Un giorno di pesca: intestazione con data, numero di tratti e catture
/// totali, e sotto una riga per ogni tratto pescato.
class _Giornata extends StatelessWidget {
  const _Giornata({
    required this.giornata,
    required this.totali,
    required this.senzaMeteo,
    required this.icone,
    required this.conFoto,
    required this.conMemorabili,
  });

  final GiornataDiPesca giornata;
  final Map<int, int> totali;
  final Set<int> senzaMeteo;
  final Map<int, List<String>> icone;
  final Set<int> conFoto;
  final Set<int> conMemorabili;

  @override
  Widget build(BuildContext context) {
    final tratti = giornata.pescate.length;
    final catture = giornata.pescate.fold<int>(0, (somma, p) => somma + (totali[p.id] ?? 0));
    final data = formattaData(giornata.data);
    // Riquadri bianchi sullo sfondo del tema: a separare le giornate
    // bastano lo spazio tra i riquadri e l'intestazione.
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 5, 12, 5),
      color: Theme.of(context).colorScheme.surfaceContainerLowest,
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 2),
            child: Text(
              '${data[0].toUpperCase()}${data.substring(1)} · '
              '${tratti == 1 ? '1 tratto' : '$tratti tratti'} · '
              '${catture == 1 ? '1 cattura' : '$catture catture'}',
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          for (final p in giornata.pescate)
            _RigaPescata(
              pescata: p,
              totale: totali[p.id] ?? 0,
              meteoDaScaricare: senzaMeteo.contains(p.id),
              icone: icone[p.id] ?? const [],
              haFoto: conFoto.contains(p.id),
              haMemorabili: conMemorabili.contains(p.id),
            ),
        ],
      ),
    );
  }
}

class _TitoloMese extends StatelessWidget {
  const _TitoloMese(this.mese);

  final String mese;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 6),
        child: Text(
          mese,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: Theme.of(context).colorScheme.primary,
              ),
        ),
      );
}

class _RigaPescata extends StatelessWidget {
  const _RigaPescata({
    required this.pescata,
    required this.totale,
    required this.meteoDaScaricare,
    required this.icone,
    this.haFoto = false,
    this.haMemorabili = false,
  });

  final Pescata pescata;
  final int totale;
  final bool meteoDaScaricare;

  /// Icone delle condizioni osservate (es. il sole per "Meteo: Sereno").
  final List<String> icone;

  /// La pescata ha almeno una foto: icona della macchina fotografica.
  final bool haFoto;

  /// La pescata ha almeno una cattura memorabile: stella.
  final bool haMemorabili;

  @override
  Widget build(BuildContext context) {
    final colori = Theme.of(context).colorScheme;
    return ListTile(
      // Rientrato di poco rispetto all'intestazione della giornata: si vede
      // che il tratto sta sotto quel giorno senza spingere il nome al centro.
      contentPadding: const EdgeInsets.only(left: 28, right: 16),
      // La data è nell'intestazione della giornata.
      title: Text(pescata.spotNome ?? 'Spot eliminato'),
      subtitle: Row(
        children: [
          // Il pallino ha il colore della fascia, lo stesso delle statistiche
          Container(
            width: 8,
            height: 8,
            margin: const EdgeInsets.only(right: 6),
            decoration: BoxDecoration(color: coloreFascia(pescata.fasciaOraria), shape: BoxShape.circle),
          ),
          Text(etichettaFascia(pescata.fasciaOraria)),
          for (final nome in icone)
            if (iconaValore(nome) != null)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Icon(iconaValore(nome), size: 16, color: colori.onSurfaceVariant),
              ),
          if (iconaSforzo(pescata.sforzo) case final icona?)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Tooltip(
                message: 'Tratto pescato ${etichettaSforzo(pescata.sforzo!).toLowerCase()}',
                child: Icon(icona, size: 16, color: colori.onSurfaceVariant),
              ),
            ),
          if (haMemorabili)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Tooltip(
                message: 'Con catture da ricordare',
                child: Icon(Icons.star_outline, size: 16, color: colori.onSurfaceVariant),
              ),
            ),
          if (haFoto)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Tooltip(
                message: 'Con foto',
                child: Icon(Icons.photo_camera_outlined, size: 16, color: colori.onSurfaceVariant),
              ),
            ),
          // Il meteo da scaricare tra le icone della riga: una colonna a
          // sinistra solo per questa icona spingeva il nome verso il centro.
          if (meteoDaScaricare)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Tooltip(
                message: 'Meteo da scaricare',
                child: Icon(Icons.cloud_off_outlined, size: 16, color: colori.outline),
              ),
            ),
        ],
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // Le catture in verde, gli zeri in grigio: l'occhio va ai giorni buoni
          Text(
            '$totale',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: totale > 0 ? colori.primary : colori.onSurfaceVariant,
                  fontWeight: totale > 0 ? FontWeight.w600 : FontWeight.w400,
                ),
          ),
          Text(totale == 1 ? 'cattura' : 'catture', style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => SchedaPescataScreen(id: pescata.id!)),
      ),
    );
  }
}
