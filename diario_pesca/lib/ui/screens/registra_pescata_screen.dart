import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/catalogo/esca.dart';
import '../../models/catalogo/specie.dart';
import '../../models/pescate/cattura_memorabile.dart';
import '../../models/enums.dart';
import '../../models/territorio/coordinata.dart';
import '../../models/territorio/spot.dart';
import '../mappa/disegna_tratto_screen.dart';
import '../state/catalogo_state.dart';
import '../state/dipendenze.dart';
import '../state/modulo_pescata_state.dart';
import '../state/obiettivi_state.dart';
import '../state/spot_state.dart';
import '../widgets/dialoghi.dart';
import '../widgets/dialogo_nome.dart';
import '../widgets/etichette.dart';
import '../widgets/foto_widgets.dart';
import '../widgets/icone.dart';
import '../widgets/scelta_spot.dart';
import '../widgets/vista_asincrona.dart';
import 'cataloghi/modulo_esca_screen.dart';
import 'cattura_memorabile_screen.dart';
import 'modulo_spot_screen.dart';
import 'obiettivi_screen.dart';

/// Modulo per registrare una nuova pescata ([REQ-FUN-06] e [REQ-FUN-07]):
/// spot, data, fascia oraria, condizioni dell'ambiente dello spot,
/// temperature, esche usate, catture per specie con le caratteristiche e note.
///
/// Il contenuto del modulo sta in [moduloPescataProvider]; questa schermata
/// lo mostra e inoltra le modifiche. Le foto e le catture memorabili si
/// aggiungeranno quando sarà pronto il `FotoService`.
class RegistraPescataScreen extends ConsumerStatefulWidget {
  const RegistraPescataScreen({super.key, this.apertura, this.spotIniziale});

  /// Pescata da modificare; `null` per registrarne una nuova.
  final AperturaPescata? apertura;

  /// Spot già scelto per una pescata nuova (es. aperta dalla mappa).
  final ({String nome, String ambiente})? spotIniziale;

  @override
  ConsumerState<RegistraPescataScreen> createState() => _RegistraPescataScreenState();
}

class _RegistraPescataScreenState extends ConsumerState<RegistraPescataScreen> {
  bool _salvataggioInCorso = false;

  @override
  void initState() {
    super.initState();
    final spot = widget.spotIniziale;
    if (spot != null && widget.apertura == null) {
      // Dopo il primo disegno: durante la costruzione dei widget non si
      // può modificare lo stato di un provider.
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        final modulo = ref.read(moduloPescataProvider(null).notifier)
          ..impostaSpot(spot.nome, spot.ambiente)
          ..fissaComeIniziale();
        // Anche le specie cercate proposte per lo spot non sono una modifica
        // dell'utente, se nel frattempo non ha toccato niente.
        final proposta = await modulo.specieCercateProposte();
        if (!mounted || modulo.modificato || ref.read(moduloPescataProvider(null)).spotNome != spot.nome) return;
        modulo
          ..usaSpecieCercateProposte(proposta)
          ..fissaComeIniziale();
      });
    }
  }

  Future<void> _salva() async {
    final messaggi = ScaffoldMessenger.of(context);
    final navigatore = Navigator.of(context);
    // Il pulsante "Vedi" dell'avviso funziona dopo la chiusura del modulo,
    // quando il suo ref non si può più usare.
    final contenitore = ProviderScope.containerOf(context, listen: false);
    List<String>? problemi;
    setState(() => _salvataggioInCorso = true);
    try {
      final esito = await ref.read(moduloPescataProvider(widget.apertura).notifier).salvaControllandoObiettivi();
      final raggiunti = esito.obiettiviRaggiunti;
      messaggi
        ..clearSnackBars()
        ..showSnackBar(
          raggiunti.isEmpty
              ? const SnackBar(content: Text('Pescata salvata'))
              : SnackBar(
                  content: Text('Pescata salvata. ${messaggioObiettiviRaggiunti(raggiunti)}'),
                  duration: const Duration(seconds: 8),
                  showCloseIcon: true,
                  action: SnackBarAction(
                    label: 'Vedi',
                    onPressed: () {
                      contenitore.read(annoObiettiviProvider.notifier).scegli(raggiunti.first.obiettivo.anno);
                      navigatore.push(MaterialPageRoute<void>(builder: (_) => const ObiettiviScreen()));
                    },
                  ),
                ),
        );
      navigatore.pop();
    } on BozzaNonValida catch (e) {
      problemi = e.problemi;
    } catch (e) {
      messaggi..clearSnackBars()..showSnackBar(SnackBar(content: Text('Salvataggio non riuscito: $e')));
    } finally {
      if (mounted) setState(() => _salvataggioInCorso = false);
    }
    // Il dialogo si apre dopo aver tolto l'indicatore di salvataggio, che
    // altrimenti resterebbe a girare dietro al dialogo.
    if (problemi != null && mounted) await mostraProblemi(context, problemi);
  }

  @override
  Widget build(BuildContext context) {
    final bozza = ref.watch(moduloPescataProvider(widget.apertura));
    final modulo = ref.read(moduloPescataProvider(widget.apertura).notifier);

    return UscitaProtetta(
      modificato: modulo.modificato,
      messaggio: 'Le modifiche alla pescata andranno perse.',
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.apertura == null ? 'Nuova pescata' : 'Modifica pescata'),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            const SizedBox(height: 8),
            _SceltaSpot(widget.apertura),
            const SizedBox(height: 4),
            _SpecieCercate(widget.apertura),
            const SizedBox(height: 12),
            _CampoData(widget.apertura),
            const _Titolo('Fascia oraria'),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                for (final f in FasciaOraria.values)
                  ChoiceChip(
                    label: Text(etichettaFascia(f)),
                    selected: bozza.fasciaOraria == f,
                    onSelected: (_) => modulo.impostaFascia(f),
                  ),
              ],
            ),
            const _Titolo('Condizioni'),
            _Condizioni(widget.apertura),
            const _Titolo('Temperatura dell\'acqua'),
            TextFormField(
              initialValue: bozza.tempAcqua,
              decoration: const InputDecoration(
                labelText: 'Gradi (°C), facoltativa',
                helperText: 'L\'aria la ricava il meteo scaricato.',
                border: OutlineInputBorder(),
              ),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              onChanged: modulo.impostaTempAcqua,
            ),
            _ErroreCampo(bozza.erroreTempAcqua),
            const _Titolo('Esche usate'),
            _Esche(widget.apertura),
            const _Titolo('Catture'),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                'Scelto lo spot, qui compaiono le specie cercate: lascia vuoto il totale di quelle che non hai preso.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            for (final c in bozza.catture)
              _SchedaCattura(key: ValueKey(c.chiave), chiave: c.chiave, apertura: widget.apertura),
            OutlinedButton.icon(
              onPressed: modulo.aggiungiCattura,
              icon: const Icon(Icons.add),
              label: const Text('Aggiungi specie'),
            ),
            const SizedBox(height: 20),
            Text(
              'Totale pescata: ${bozza.totaleCatture} '
              '${bozza.totaleCatture == 1 ? 'cattura' : 'catture'}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const _Titolo('Catture da ricordare'),
            _CattureMemorabili(widget.apertura),
            const _Titolo('Quanto hai pescato il tratto'),
            Text(spiegazioneSforzo, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              // Toccando di nuovo la scelta fatta la si toglie.
              children: [
                for (final s in SforzoPescata.values)
                  ChoiceChip(
                    label: Text(etichettaSforzo(s)),
                    selected: bozza.sforzo == s,
                    onSelected: (scelto) => modulo.impostaSforzo(scelto ? s : null),
                  ),
              ],
            ),
            const _Titolo('Come hai pescato'),
            Text(spiegazioneVoto, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              // Toccando di nuovo il voto scelto lo si toglie.
              children: [
                for (final v in VotoPescata.values)
                  ChoiceChip(
                    label: Text(etichettaVoto(v)),
                    selected: bozza.voto == v,
                    onSelected: (scelto) => modulo.impostaVoto(scelto ? v : null),
                  ),
              ],
            ),
            const _Titolo('Note'),
            TextFormField(
              initialValue: bozza.note,
              decoration: const InputDecoration(
                labelText: 'Note (facoltative)',
                border: OutlineInputBorder(),
              ),
              minLines: 3,
              maxLines: 6,
              textCapitalization: TextCapitalization.sentences,
              onChanged: modulo.impostaNote,
            ),
            const _Titolo('Foto'),
            SezioneFoto(
              foto: bozza.foto,
              onAggiunte: modulo.aggiungiFoto,
              onTogli: modulo.togliFoto,
              onRiordina: modulo.riordinaFoto,
            ),
            const SizedBox(height: 32),
            FilledButton.icon(
              onPressed: _salvataggioInCorso ? null : _salva,
              icon: _salvataggioInCorso
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save),
              label: const Text('Salva pescata'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Titolo extends StatelessWidget {
  const _Titolo(this.testo);

  final String testo;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 32, bottom: 12),
        child: Text(testo, style: Theme.of(context).textTheme.titleMedium),
      );
}

class _SceltaSpot extends ConsumerWidget {
  const _SceltaSpot(this.apertura);

  final AperturaPescata? apertura;

  /// Crea uno spot al momento ([REQ-FUN-06]) e lo sceglie per la pescata.
  /// Come dalla mappa: prima si disegna il tratto, poi si compila lo spot.
  /// Chiudendo il disegno senza confermare non si apre niente.
  Future<void> _nuovoSpot(BuildContext context, WidgetRef ref) async {
    final modulo = ref.read(moduloPescataProvider(apertura).notifier);
    final navigatore = Navigator.of(context);
    final punti = await navigatore.push<List<Coordinata>>(
      MaterialPageRoute(builder: (_) => const DisegnaTrattoScreen(titolo: 'Nuovo spot')),
    );
    if (punti == null || punti.isEmpty || !context.mounted) return;
    final nuovo = await navigatore.push<Spot>(
      MaterialPageRoute(builder: (_) => ModuloSpotScreen(puntiIniziali: punti)),
    );
    if (nuovo == null) return;
    modulo.impostaSpot(nuovo.nome, nuovo.ambiente);
    if (context.mounted) await proponiSpecieCercate(context, ref, apertura);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final spotNome = ref.watch(moduloPescataProvider(apertura).select((b) => b.spotNome));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        sezioneAsincrona<List<Spot>>(ref.watch(elencoSpotProvider), (spot) {
          if (spot.isEmpty) {
            return const Text('Nessuno spot salvato: creane uno con il pulsante qui sotto.');
          }
          // Un campo che apre il pannello di ricerca: con molti spot il menu a
          // tendina era lento (vedi scegliSpot).
          return InkWell(
            borderRadius: BorderRadius.circular(4),
            onTap: () async {
              final s = await scegliSpot(context, spot, attuale: spotNome);
              if (s == null) return;
              ref.read(moduloPescataProvider(apertura).notifier).impostaSpot(s.nome, s.ambiente);
              if (context.mounted) await proponiSpecieCercate(context, ref, apertura);
            },
            child: InputDecorator(
              decoration: const InputDecoration(
                labelText: 'Spot',
                border: OutlineInputBorder(),
                suffixIcon: Icon(Icons.search),
              ),
              isEmpty: spotNome == null,
              child: Text(spotNome ?? ''),
            ),
          );
        }),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => _nuovoSpot(context, ref),
            icon: const Icon(Icons.add_location_alt_outlined, size: 18),
            label: const Text('Nuovo spot'),
          ),
        ),
      ],
    );
  }
}

/// Propone le specie cercate per lo spot (e la data) della bozza di una
/// pescata nuova, senza chiedere niente. Scegliendo uno spot ([dopoSpot])
/// la proposta sostituisce le specie scelte, anche a mano: lo spot cambia
/// il contesto, e la proposta si corregge con un tocco. Se per lo spot non
/// c'è proposta restano le specie scelte a mano. Cambiando la data la
/// proposta si usa solo se le specie non sono state scelte a mano. Una
/// pescata già salvata tiene le sue: non si ricalcola niente.
Future<void> proponiSpecieCercate(
  BuildContext context,
  WidgetRef ref,
  AperturaPescata? apertura, {
  bool dopoSpot = true,
}) async {
  if (apertura != null) return;
  final modulo = ref.read(moduloPescataProvider(apertura).notifier);
  final spot = ref.read(moduloPescataProvider(apertura)).spotNome;
  final proposta = await modulo.specieCercateProposte();
  if (!context.mounted) return;
  final bozza = ref.read(moduloPescataProvider(apertura));
  // Nel frattempo è stato scelto un altro spot: vale la sua proposta.
  if (bozza.spotNome != spot) return;
  final uguali = proposta.length == bozza.specieCercate.length && proposta.every(bozza.cerca);
  if (uguali) return;
  if (!modulo.specieCercateAMano || (dopoSpot && proposta.isNotEmpty)) {
    modulo.usaSpecieCercateProposte(proposta);
  }
}

/// Specie cercate nella pescata: almeno una. Contano per le statistiche,
/// così un cappotto pesa solo sulle specie che si cercavano. In una pescata
/// nuova le propone l'app quando si sceglie lo spot.
class _SpecieCercate extends ConsumerStatefulWidget {
  const _SpecieCercate(this.apertura);

  final AperturaPescata? apertura;

  @override
  ConsumerState<_SpecieCercate> createState() => _SpecieCercateState();
}

class _SpecieCercateState extends ConsumerState<_SpecieCercate> {
  Future<void> _nuova(List<Specie> catalogo) async {
    final nome = await chiediNome(context, titolo: 'Specie cercata', etichetta: 'Nome della specie');
    if (nome == null || !mounted) return;
    ref.read(moduloPescataProvider(widget.apertura).notifier).aggiungiSpecieCercataNuova(nome, catalogo);
  }

  @override
  Widget build(BuildContext context) {
    final bozza = ref.watch(moduloPescataProvider(widget.apertura));
    final modulo = ref.read(moduloPescataProvider(widget.apertura).notifier);
    return sezioneAsincrona<List<Specie>>(ref.watch(specieProvider), (catalogo) {
      // Prima le specie scritte ora (non ancora nel catalogo), poi quelle
      // del catalogo; una specie nascosta resta solo se è già scelta.
      final nomi = <String>[];
      void aggiungi(String nome) {
        if (!nomi.any((n) => n.trim().toLowerCase() == nome.trim().toLowerCase())) nomi.add(nome);
      }

      final nelCatalogo = {for (final s in catalogo) s.nome.toLowerCase()};
      for (final n in [...bozza.specieCercate, ...bozza.nuoveSpecie]) {
        if (!nelCatalogo.contains(n.trim().toLowerCase())) aggiungi(n);
      }
      for (final s in catalogo) {
        if (s.attiva || bozza.cerca(s.nome)) aggiungi(s.nome);
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Specie cercate', style: Theme.of(context).textTheme.titleSmall),
          Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 8),
            child: Text(
              bozza.isNuova
                  ? 'Proposte dall\'ultima pescata nello spot o nella sua categoria. '
                      'Servono alle statistiche: un cappotto conta solo per le specie cercate.'
                  : 'Servono alle statistiche: un cappotto conta solo per le specie cercate.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final n in nomi)
                FilterChip(
                  label: Text(nelCatalogo.contains(n.trim().toLowerCase()) ? n : '$n (nuova)'),
                  selected: bozza.cerca(n),
                  onSelected: (_) => modulo.alternaSpecieCercata(n),
                ),
              ActionChip(
                avatar: const Icon(Icons.add, size: 18),
                label: const Text('Altra specie'),
                onPressed: () => _nuova(catalogo),
              ),
            ],
          ),
        ],
      );
    });
  }
}

class _CampoData extends ConsumerWidget {
  const _CampoData(this.apertura);

  final AperturaPescata? apertura;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(moduloPescataProvider(apertura).select((b) => b.data));
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.event),
      title: const Text('Data'),
      subtitle: Text(formattaData(data)),
      trailing: const Icon(Icons.edit_calendar),
      onTap: () async {
        final oggi = ref.read(orologioProvider)();
        final scelta = await showDatePicker(
          context: context,
          initialDate: data,
          firstDate: DateTime(2000),
          lastDate: oggi,
        );
        if (scelta == null) return;
        ref.read(moduloPescataProvider(apertura).notifier).impostaData(scelta);
        // La proposta dipende dalla data (l'ultima pescata fino a quel
        // giorno), ma cambiando la data non si chiede niente: si aggiorna
        // solo se l'utente non ha scelto le specie a mano.
        if (context.mounted) await proponiSpecieCercate(context, ref, apertura, dopoSpot: false);
      },
    );
  }
}

class _Condizioni extends ConsumerWidget {
  const _Condizioni(this.apertura);

  final AperturaPescata? apertura;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bozza = ref.watch(moduloPescataProvider(apertura));
    final ambiente = bozza.ambiente;
    if (ambiente == null) {
      return const Text('Scegli lo spot per vedere le condizioni del suo ambiente.');
    }
    return sezioneAsincrona(ref.watch(
      condizioniPerFormProvider((ambiente: ambiente, pescataId: bozza.originale?.id)),
    ), (condizioni) {
      if (condizioni.isEmpty) {
        return Text('Nessuna condizione prevista per l\'ambiente $ambiente.');
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final c in condizioni) ...[
            Text(c.nome),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                for (final v in c.valori)
                  ChoiceChip(
                    avatar: iconaValore(v.icona) == null ? null : Icon(iconaValore(v.icona), size: 18),
                    label: Text(v.nome),
                    selected: bozza.valori[c.id]?.id == v.id,
                    onSelected: (_) =>
                        ref.read(moduloPescataProvider(apertura).notifier).impostaValore(c, v),
                  ),
              ],
            ),
            const SizedBox(height: 20),
          ],
        ],
      );
    });
  }
}

/// Catture memorabili della pescata: si aggiungono, si riaprono e si
/// tolgono qui, e si salvano con la pescata. Specie ed esca si scelgono tra
/// quelle già indicate nel modulo.
class _CattureMemorabili extends ConsumerWidget {
  const _CattureMemorabili(this.apertura);

  final AperturaPescata? apertura;

  Future<void> _apri(BuildContext context, WidgetRef ref, {int? indice}) async {
    final bozza = ref.read(moduloPescataProvider(apertura));
    final modulo = ref.read(moduloPescataProvider(apertura).notifier);
    final cattura = await Navigator.of(context).push<CatturaMemorabile>(MaterialPageRoute(
      builder: (_) => ModuloCatturaMemorabileScreen(
        cattura: indice == null ? null : bozza.memorabili[indice],
        specie: bozza.specieDisponibili(escludi: indice),
        esche: bozza.esche,
      ),
    ));
    if (cattura == null) return;
    if (indice == null) {
      modulo.aggiungiMemorabile(cattura);
    } else {
      modulo.sostituisciMemorabile(indice, cattura);
    }
  }

  Future<void> _togli(BuildContext context, WidgetRef ref, int indice) async {
    final cattura = ref.read(moduloPescataProvider(apertura)).memorabili[indice];
    final conferma = await chiediConferma(
      context,
      titolo: 'Togliere la cattura da ricordare?',
      messaggio: 'La cattura da ricordare di ${cattura.specieNome}, con le sue foto e la descrizione, '
          'verrà tolta dalla pescata. Le catture contate restano.',
      conferma: 'Togli',
    );
    if (conferma) ref.read(moduloPescataProvider(apertura).notifier).togliMemorabile(indice);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bozza = ref.watch(moduloPescataProvider(apertura));
    final possibile = bozza.specieDisponibili().isNotEmpty;
    final problemi = bozza.erroriMemorabili;
    final conCatture = bozza.catture.any((c) => c.specieNome != null && c.totale > 0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Se le catture sono cambiate dopo aver aggiunto le memorabili.
        for (final p in problemi) _ErroreCampo(p),
        for (var i = 0; i < bozza.memorabili.length; i++)
          RigaCatturaMemorabile(
            cattura: bozza.memorabili[i],
            onTap: () => _apri(context, ref, indice: i),
            azione: IconButton(
              tooltip: 'Togli la cattura da ricordare',
              icon: const Icon(Icons.close),
              onPressed: () => _togli(context, ref, i),
            ),
          ),
        OutlinedButton.icon(
          onPressed: possibile ? () => _apri(context, ref) : null,
          icon: const Icon(Icons.star_outline),
          label: const Text('Aggiungi cattura da ricordare'),
        ),
        if (!possibile)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              conCatture
                  ? 'Tutte le catture sono già da ricordare: per aggiungerne un\'altra aumenta le catture.'
                  : 'Prima indica le catture: la cattura da ricordare è una di quelle.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
      ],
    );
  }
}

/// Errore mostrato subito sotto un campo o una sezione, in rosso: il
/// salvataggio resta possibile da tentare, ma lo bloccherebbe.
class _ErroreCampo extends StatelessWidget {
  const _ErroreCampo(this.testo, {this.visibile = true});

  final String? testo;
  final bool visibile;

  @override
  Widget build(BuildContext context) {
    final t = testo;
    if (!visibile || t == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 8),
      child: Text(
        t,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.error),
      ),
    );
  }
}

class _Esche extends ConsumerStatefulWidget {
  const _Esche(this.apertura);

  final AperturaPescata? apertura;

  @override
  ConsumerState<_Esche> createState() => _EscheState();
}

class _EscheState extends ConsumerState<_Esche> {
  String _filtro = '';

  /// Apre il modulo completo dell'esca (nome, descrizione, foto) senza
  /// salvarla: l'esca entra nel catalogo solo salvando la pescata.
  Future<void> _nuovaEsca(List<Esca> catalogo) async {
    final nuoveInBozza = ref.read(moduloPescataProvider(widget.apertura)).esche.where((e) => e.isNuovo);
    final esca = await Navigator.of(context).push<Esca>(MaterialPageRoute(
      builder: (_) => ModuloEscaScreen(esistenti: [...catalogo, ...nuoveInBozza], soloBozza: true),
    ));
    if (esca != null && mounted) {
      ref.read(moduloPescataProvider(widget.apertura).notifier).aggiungiEscaNuova(esca, catalogo);
    }
  }

  /// Seleziona o toglie un'esca. Togliere un'esca nuova, non ancora nel
  /// catalogo, la scarta; togliere un'esca usata da catture memorabili la
  /// toglie anche da quelle. In questi casi prima si chiede conferma.
  Future<void> _alterna(Esca esca, bool selezionata) async {
    final usi = selezionata ? ref.read(moduloPescataProvider(widget.apertura)).memorabiliConEsca(esca) : 0;
    final sulleMemorabili = switch (usi) {
      0 => '',
      1 => ' È anche l\'esca di una cattura da ricordare, che resterà senza esca.',
      _ => ' È anche l\'esca di $usi catture da ricordare, che resteranno senza esca.',
    };
    if (esca.isNuovo && selezionata) {
      final conferma = await chiediConferma(
        context,
        titolo: 'Scartare l\'esca "${esca.nome}"?',
        messaggio: 'L\'esca "${esca.nome}" è nuova: entra nel catalogo solo salvando la pescata. '
            'Togliendola dalla selezione viene scartata.$sulleMemorabili',
        conferma: 'Scarta',
      );
      if (!conferma) return;
    } else if (usi > 0) {
      final conferma = await chiediConferma(
        context,
        titolo: 'Togliere l\'esca "${esca.nome}"?',
        messaggio: 'L\'esca verrà tolta dalla pescata.$sulleMemorabili',
        conferma: 'Togli',
      );
      if (!conferma) return;
    }
    ref.read(moduloPescataProvider(widget.apertura).notifier).alternaEsca(esca);
  }

  @override
  Widget build(BuildContext context) {
    final bozza = ref.watch(moduloPescataProvider(widget.apertura));
    return sezioneAsincrona<List<Esca>>(ref.watch(escheProvider), (catalogo) {
      // Le esche scritte ora (non ancora nel catalogo) compaiono per prime.
      // Quelle nascoste nei cataloghi restano solo se già selezionate.
      final tutte = [
        ...bozza.esche.where((e) => e.isNuovo),
        ...catalogo.where((e) => e.attiva || bozza.contieneEsca(e)),
      ];
      final filtro = _filtro.trim().toLowerCase();
      final visibili = filtro.isEmpty
          ? tutte
          : tutte.where((e) => e.nome.toLowerCase().contains(filtro)).toList();

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Cerca esca',
              border: OutlineInputBorder(),
            ),
            onChanged: (testo) => setState(() => _filtro = testo),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Text(
              '${bozza.esche.length} selezionate su ${tutte.length}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          if (visibili.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(tutte.isEmpty ? 'Nessuna esca nel catalogo.' : 'Nessuna esca trovata.'),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 240),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: ListView(
                  shrinkWrap: true,
                  // Non è la lista principale: scorre solo se le esche non
                  // ci stanno, altrimenti il trascinamento passa al modulo.
                  primary: false,
                  children: [
                    for (final e in visibili)
                      CheckboxListTile(
                        dense: true,
                        value: bozza.contieneEsca(e),
                        title: Text(e.nome),
                        subtitle: e.isNuovo ? const Text('nuova') : null,
                        onChanged: (_) => _alterna(e, bozza.contieneEsca(e)),
                      ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => _nuovaEsca(catalogo),
            icon: const Icon(Icons.add),
            label: const Text('Nuova esca'),
          ),
        ],
      );
    });
  }
}

class _SchedaCattura extends ConsumerStatefulWidget {
  const _SchedaCattura({super.key, required this.chiave, required this.apertura});

  final int chiave;
  final AperturaPescata? apertura;

  @override
  ConsumerState<_SchedaCattura> createState() => _SchedaCatturaState();
}

class _SchedaCatturaState extends ConsumerState<_SchedaCattura> {
  /// Cambia quando l'utente annulla la scelta di un'altra specie, per
  /// ridisegnare il menu con la specie di prima.
  int _versioneMenu = 0;

  int get chiave => widget.chiave;
  ModuloPescataNotifier get _modulo => ref.read(moduloPescataProvider(widget.apertura).notifier);

  /// Prima di togliere la riga o cambiarne la specie, dice cosa si perde e
  /// chiede conferma: una specie nuova non ancora salvata viene scartata,
  /// le catture memorabili di quella specie vengono tolte, i conteggi delle
  /// caratteristiche si azzerano (cambiando specie). Se non si perde niente
  /// non chiede nulla.
  Future<bool> _confermaPerdite({required bool cambio, String? altra}) async {
    final bozza = ref.read(moduloPescataProvider(widget.apertura));
    final riga = _trova(bozza.catture, chiave);
    final specie = riga?.specieNome;
    if (riga == null || specie == null) return true;
    final scartata = _modulo.specieScartata(chiave, altra: altra);
    final memorabili = bozza.memorabiliSenzaRiga(chiave);
    final conteggi = cambio ? riga.dettagli.values.where((v) => v > 0).length : 0;
    final perdite = [
      if (scartata != null) 'la specie "$scartata", che è nuova, viene scartata',
      if (memorabili == 1) 'la cattura da ricordare di $specie viene tolta, con foto e descrizione',
      if (memorabili > 1) 'le $memorabili catture da ricordare di $specie vengono tolte, con foto e descrizione',
      if (conteggi > 0) 'i conteggi delle caratteristiche di $specie si azzerano',
    ];
    if (perdite.isEmpty) return true;
    return chiediConferma(
      context,
      titolo: cambio ? 'Cambiare la specie della riga?' : 'Togliere la riga di $specie?',
      messaggio: '${cambio ? 'Cambiando specie' : 'Togliendo la riga'} ${perdite.join('; ')}. '
          'Finché non salvi la pescata puoi ancora uscire senza perdere niente.',
      conferma: cambio ? 'Cambia' : 'Togli',
    );
  }

  Future<void> _scegliSpecie(String nome) async {
    if (await _confermaPerdite(cambio: true, altra: nome)) {
      _modulo.impostaSpecie(chiave, nome);
    } else if (mounted) {
      setState(() => _versioneMenu++);
    }
  }

  Future<void> _rimuovi() async {
    if (await _confermaPerdite(cambio: false)) _modulo.rimuoviCattura(chiave);
  }

  Future<void> _nuovaSpecie(List<Specie> catalogo) async {
    final nome = await chiediNome(context, titolo: 'Nuova specie', etichetta: 'Nome della specie');
    if (nome == null || !mounted) return;
    if (await _confermaPerdite(cambio: true, altra: nome)) {
      _modulo.aggiungiSpecieNuova(chiave, nome, catalogo);
    }
  }

  @override
  Widget build(BuildContext context) {
    final apertura = widget.apertura;
    final cattura = ref.watch(
      moduloPescataProvider(apertura).select((b) => _trova(b.catture, chiave)),
    );
    // La riga è appena stata tolta: la scheda sta per sparire.
    if (cattura == null) return const SizedBox.shrink();
    final nuoveSpecie = ref.watch(moduloPescataProvider(apertura).select((b) => b.nuoveSpecie));
    final bozza = ref.watch(moduloPescataProvider(apertura));
    final modulo = _modulo;
    final specieNome = cattura.specieNome;
    final catalogo = ref.watch(specieProvider).value ?? const <Specie>[];

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: sezioneAsincrona(ref.watch(specieProvider), (specie) {
                    return DropdownMenu<String>(
                      // Ricostruito quando la specie cambia (es. specie nuova)
                      // o quando l'utente annulla un cambio.
                      key: ValueKey('specie-$chiave-$specieNome-$_versioneMenu'),
                      expandedInsets: EdgeInsets.zero,
                      label: const Text('Specie'),
                      errorText: bozza.erroreSpecie(chiave),
                      initialSelection: specieNome,
                      dropdownMenuEntries: [
                        for (final n in nuoveSpecie) DropdownMenuEntry(value: n, label: '$n (nuova)'),
                        for (final s in specie)
                          // Una specie nascosta resta solo se è quella della riga.
                          if (s.attiva || s.nome == specieNome)
                            DropdownMenuEntry(value: s.nome, label: s.nome),
                      ],
                      onSelected: (nome) {
                        if (nome != null && nome != specieNome) _scegliSpecie(nome);
                      },
                    );
                  }),
                ),
                IconButton(
                  tooltip: 'Togli questa specie',
                  onPressed: _rimuovi,
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => _nuovaSpecie(catalogo),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Nuova specie'),
              ),
            ),
            TextFormField(
              initialValue: cattura.totale == 0 ? '' : '${cattura.totale}',
              decoration: const InputDecoration(
                labelText: 'Totale catture',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.number,
              onChanged: (testo) => modulo.impostaTotale(chiave, int.tryParse(testo.trim()) ?? 0),
            ),
            if (specieNome != null)
              sezioneAsincrona(ref.watch(caratteristicheProvider(specieNome)), (tutte) {
                // Le caratteristiche nascoste restano solo se hanno già un conteggio.
                final caratteristiche = [
                  for (final c in tutte)
                    if (c.attiva || (cattura.dettagli[c] ?? 0) != 0) c,
                ];
                if (caratteristiche.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text('Nessuna caratteristica definita per questa specie.'),
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 16, bottom: 8),
                      child: Text(
                        'Caratteristiche (facoltative): nessun valore può superare il totale.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    for (final car in caratteristiche) ...[
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Row(
                          children: [
                            Expanded(child: Text(car.nome)),
                            SizedBox(
                              width: 90,
                              child: TextFormField(
                                key: ValueKey('dettaglio-$chiave-${car.id}'),
                                initialValue: '${cattura.dettagli[car] ?? ''}',
                                textAlign: TextAlign.center,
                                decoration: const InputDecoration(
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                                keyboardType: TextInputType.number,
                                onChanged: (testo) => modulo.impostaDettaglio(
                                  chiave,
                                  car,
                                  int.tryParse(testo.trim()) ?? 0,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      _ErroreCampo('"${car.nome}": ${bozza.erroreDettaglio(chiave, car) ?? ''}',
                          visibile: bozza.erroreDettaglio(chiave, car) != null),
                    ],
                  ],
                );
              }),
          ],
        ),
      ),
    );
  }
}

BozzaCattura? _trova(List<BozzaCattura> catture, int chiave) {
  for (final c in catture) {
    if (c.chiave == chiave) return c;
  }
  return null;
}
