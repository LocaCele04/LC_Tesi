import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/catalogo/condizione.dart';
import '../../../models/catalogo/valore_condizione.dart';
import '../../../repositories/catalogo_repository.dart';
import '../../state/cataloghi_state.dart';
import '../../state/dipendenze.dart';
import '../../state/spot_state.dart';
import '../../widgets/dialoghi.dart';
import '../../widgets/icone.dart';
import '../../widgets/vista_asincrona.dart';
import 'comuni_cataloghi.dart';

/// Condizioni registrate nelle pescate (Livello, Trasparenza, Meteo…).
/// Trascinando si cambia l'ordine in cui compaiono nel modulo della
/// pescata; toccando una condizione se ne modificano valori, icone e
/// ambienti.
class CondizioniScreen extends ConsumerStatefulWidget {
  const CondizioniScreen({super.key});

  @override
  ConsumerState<CondizioniScreen> createState() => _CondizioniScreenState();
}

class _CondizioniScreenState extends ConsumerState<CondizioniScreen> {
  /// Ordine appena scelto trascinando, mostrato finché il database non lo
  /// ha salvato (evita che la riga torni indietro per un istante).
  List<Condizione>? _ordineInCorso;

  Future<void> _riordina(List<Condizione> elenco, int da, int a) async {
    final nuovo = [...elenco];
    final spostata = nuovo.removeAt(da);
    nuovo.insert(a, spostata);
    setState(() => _ordineInCorso = nuovo);
    await eseguiModifica(
      context,
      ref,
      () => ref.read(catalogoRepositoryProvider).riordinaCondizioni([for (final c in nuovo) c.id!]),
    );
    await ref.read(condizioniCatalogoProvider.future).catchError((_) => const <Condizione>[]);
    if (mounted) setState(() => _ordineInCorso = null);
  }

  void _apri(Condizione? condizione) => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => ModuloCondizioneScreen(condizione: condizione)),
      );

  @override
  Widget build(BuildContext context) {
    final condizioni = ref.watch(condizioniCatalogoProvider);
    final ambienti = ref.watch(ambientiPerCondizioneProvider).value ?? const <int, List<String>>{};

    return Scaffold(
      appBar: AppBar(title: const Text('Condizioni')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () => _apri(null),
        icon: const Icon(Icons.add),
        label: const Text('Nuova condizione'),
      ),
      body: VistaAsincrona<List<Condizione>>(
        valore: condizioni,
        riprova: () => ref.invalidate(condizioniCatalogoProvider),
        dati: (caricate) {
          final elenco = _ordineInCorso ?? caricate;
          if (elenco.isEmpty) return const CatalogoVuoto('Nessuna condizione.');
          return ReorderableListView.builder(
            padding: const EdgeInsets.only(bottom: 88),
            buildDefaultDragHandles: false,
            // Con il solo Meteo (come alla prima apertura) un suggerimento
            // su cosa si può aggiungere
            header: elenco.length == 1
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    child: Text(
                      'Aggiungi le condizioni che ti interessano, per esempio il livello o la trasparenza '
                      'dell\'acqua: si propongono nel modulo della pescata secondo l\'ambiente dello spot.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  )
                : null,
            itemCount: elenco.length,
            // onReorderItem dà la posizione finale, già corretta per la riga tolta.
            onReorderItem: (da, a) => _riordina(elenco, da, a),
            itemBuilder: (context, i) {
              final c = elenco[i];
              final valori = [
                for (final v in c.valori) v.attivo ? v.nome : '(${v.nome})',
              ].join(' · ');
              final dove = ambienti[c.id] ?? const <String>[];
              final righe = [
                valori,
                dove.isEmpty ? 'Non proposta in nessun ambiente' : 'Proposta per: ${dove.join(', ')}',
                if (!c.attiva) 'Disattivata: non compare nelle nuove pescate',
              ];
              return ListTile(
                key: ValueKey('condizione-${c.id}'),
                leading: ReorderableDragStartListener(
                  index: i,
                  child: const Icon(Icons.drag_handle),
                ),
                title: Text(
                  c.nome,
                  style: c.attiva ? null : const TextStyle(fontStyle: FontStyle.italic),
                ),
                subtitle: Text(righe.join('\n')),
                isThreeLine: true,
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _apri(c),
              );
            },
          );
        },
      ),
    );
  }
}

/// Un valore nel modulo della condizione. [chiave] lo distingue anche
/// quando è nuovo (senza id) o viene trascinato.
class _Valore {
  _Valore(this.chiave, this.valore);

  final int chiave;
  ValoreCondizione valore;
}

/// Modulo di una condizione nuova ([condizione] nulla) o esistente: nome,
/// attiva, valori in ordine di scala con la loro icona, ambienti in cui
/// proporla.
///
/// Un valore già usato in qualche pescata non si elimina: si disattiva,
/// così resta nelle pescate ma non viene più proposto.
class ModuloCondizioneScreen extends ConsumerStatefulWidget {
  const ModuloCondizioneScreen({super.key, required this.condizione});

  final Condizione? condizione;

  @override
  ConsumerState<ModuloCondizioneScreen> createState() => _ModuloCondizioneScreenState();
}

class _ModuloCondizioneScreenState extends ConsumerState<ModuloCondizioneScreen> {
  late final TextEditingController _nome;
  late bool _attiva;
  late List<_Valore> _valori;
  Set<String>? _ambienti;

  /// Ambienti al momento del caricamento, per sapere se sono cambiati.
  Set<String> _ambientiIniziali = {};
  var _prossimaChiave = 0;
  late final String _firmaIniziale;
  bool _salvando = false;

  @override
  void initState() {
    super.initState();
    final c = widget.condizione;
    _nome = TextEditingController(text: c?.nome ?? '')..addListener(() => setState(() {}));
    _attiva = c?.attiva ?? true;
    _valori = [for (final v in c?.valori ?? const <ValoreCondizione>[]) _Valore(_prossimaChiave++, v)];
    if (c == null) {
      _ambienti = {};
    } else {
      final caricati = ref.read(ambientiPerCondizioneProvider).value;
      if (caricati != null) _impostaAmbienti(caricati[c.id]);
    }
    _firmaIniziale = _firma();
  }

  @override
  void dispose() {
    _nome.dispose();
    super.dispose();
  }

  void _impostaAmbienti(List<String>? nomi) {
    _ambienti = {...?nomi};
    _ambientiIniziali = {...?nomi};
  }

  /// Riassunto di nome, stato e valori, per sapere se sono stati modificati.
  String _firma() => [
        _nome.text.trim(),
        _attiva,
        for (final v in _valori) '${v.valore.id}|${v.valore.nome.trim()}|${v.valore.attivo}|${v.valore.icona}',
      ].join('§');

  bool get _ambientiModificati {
    final attuali = _ambienti;
    return attuali != null &&
        (attuali.length != _ambientiIniziali.length || !attuali.containsAll(_ambientiIniziali));
  }

  bool get _modificato => !_salvando && (_firma() != _firmaIniziale || _ambientiModificati);

  void _aggiungiValore() => setState(
        () => _valori.add(_Valore(_prossimaChiave++, const ValoreCondizione(nome: ''))),
      );

  Future<void> _scegliIcona(_Valore v) async {
    final scelta = await showDialog<String>(
      context: context,
      builder: (_) => _SceltaIcona(attuale: v.valore.icona),
    );
    if (scelta == null) return;
    setState(() {
      v.valore = scelta.isEmpty ? v.valore.copyWith(togliIcona: true) : v.valore.copyWith(icona: scelta);
    });
  }

  List<String> _problemi() {
    final problemi = <String>[];
    if (_nome.text.trim().isEmpty) problemi.add('Scrivi il nome della condizione.');
    if (_valori.isEmpty) problemi.add('Aggiungi almeno un valore.');
    if (_valori.any((v) => v.valore.nome.trim().isEmpty)) problemi.add('Ogni valore deve avere un nome.');
    final nomi = <String>{};
    for (final v in _valori) {
      final n = v.valore.nome.trim().toLowerCase();
      if (n.isNotEmpty && !nomi.add(n)) problemi.add('Il valore "${v.valore.nome.trim()}" è ripetuto.');
    }
    final altre = (ref.read(condizioniCatalogoProvider).value ?? const <Condizione>[])
        .where((c) => c.id != widget.condizione?.id)
        .map((c) => c.nome);
    if (nomeGiaUsato(_nome.text, altre)) problemi.add('Esiste già una condizione "${_nome.text.trim()}".');
    return problemi;
  }

  Future<void> _salva() async {
    final problemi = _problemi();
    if (problemi.isNotEmpty) {
      await mostraProblemi(context, problemi);
      return;
    }
    final originale = widget.condizione;
    final tutte = ref.read(condizioniCatalogoProvider).value ?? const <Condizione>[];
    final condizione = Condizione(
      id: originale?.id,
      nome: _nome.text.trim(),
      // Una condizione nuova va in fondo al modulo della pescata.
      ordine: originale?.ordine ?? tutte.length,
      attiva: _attiva,
      valori: [for (final v in _valori) v.valore.copyWith(nome: v.valore.nome.trim())],
    );
    final ambienti = _ambienti;
    final repo = ref.read(catalogoRepositoryProvider);
    final riuscito = await eseguiModifica(context, ref, () async {
      final salvata = await repo.salvaCondizione(condizione);
      if (ambienti != null) await repo.impostaAmbientiCondizione(salvata.id!, ambienti.toList());
    });
    if (riuscito && mounted) {
      setState(() => _salvando = true);
      Navigator.of(context).pop();
    }
  }

  Future<void> _elimina() async {
    final c = widget.condizione!;
    final conferma = await chiediConferma(
      context,
      titolo: 'Eliminare "${c.nome}"?',
      messaggio: 'La condizione non è mai stata registrata in una pescata: '
          'viene eliminata con i suoi valori.',
      conferma: 'Elimina',
    );
    if (!conferma || !mounted) return;
    final riuscito = await eseguiModifica(
      context,
      ref,
      () => ref.read(catalogoRepositoryProvider).eliminaCondizione(c.id!),
      fatto: '"${c.nome}" eliminata.',
    );
    if (riuscito && mounted) {
      setState(() => _salvando = true);
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final usi = ref.watch(pescatePerValoreProvider).value ?? const <int, int>{};
    final tuttiAmbienti = ref.watch(ambientiProvider);
    // Gli ambienti della condizione arrivano con il provider, se all'apertura
    // non erano ancora caricati.
    if (_ambienti == null) {
      final caricati = ref.watch(ambientiPerCondizioneProvider).value;
      if (caricati != null) _impostaAmbienti(caricati[widget.condizione?.id]);
    }
    final originale = widget.condizione;
    // Il Meteo c'è sempre: non si rinomina né si elimina, ed è l'unica
    // condizione con le icone.
    final meteo = eMeteo(originale?.nome);
    final usata = originale != null && originale.valori.any((v) => (usi[v.id] ?? 0) > 0);
    final testo = Theme.of(context).textTheme;

    return UscitaProtetta(
      modificato: _modificato,
      child: Scaffold(
        appBar: AppBar(
          title: Text(originale == null ? 'Nuova condizione' : 'Modifica condizione'),
          actions: [
            if (originale != null && !usata && !meteo)
              IconButton(
                tooltip: 'Elimina la condizione',
                onPressed: _elimina,
                icon: const Icon(Icons.delete_outline),
              ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: FilledButton(onPressed: _salva, child: const Text('Salva')),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextField(
              controller: _nome,
              readOnly: meteo,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Nome',
                border: const OutlineInputBorder(),
                helperText: meteo ? 'Il Meteo non si può rinominare né eliminare.' : null,
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Attiva'),
              subtitle: const Text('Una condizione disattivata non compare nelle nuove pescate.'),
              value: _attiva,
              onChanged: (v) => setState(() => _attiva = v),
            ),
            const SizedBox(height: 8),
            Text('Valori', style: testo.titleMedium),
            Text(
              'Nell\'ordine della scala: trascina per spostarli. Un valore già usato '
              'in qualche pescata non si elimina, si disattiva.',
              style: testo.bodySmall,
            ),
            const SizedBox(height: 8),
            ReorderableListView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              onReorderItem: (da, a) => setState(() {
                final v = _valori.removeAt(da);
                _valori.insert(a, v);
              }),
              children: [
                for (var i = 0; i < _valori.length; i++)
                  _RigaValore(
                    key: ValueKey('valore-${_valori[i].chiave}'),
                    indice: i,
                    valore: _valori[i].valore,
                    pescate: usi[_valori[i].valore.id] ?? 0,
                    onNome: (nome) => setState(() => _valori[i].valore = _valori[i].valore.copyWith(nome: nome)),
                    onAttivo: (attivo) =>
                        setState(() => _valori[i].valore = _valori[i].valore.copyWith(attivo: attivo)),
                    onElimina: () => setState(() => _valori.removeAt(i)),
                    onIcona: meteo ? () => _scegliIcona(_valori[i]) : null,
                  ),
              ],
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _aggiungiValore,
                icon: const Icon(Icons.add),
                label: const Text('Aggiungi valore'),
              ),
            ),
            const SizedBox(height: 16),
            Text('Proponi negli ambienti', style: testo.titleMedium),
            const SizedBox(height: 8),
            sezioneAsincrona(tuttiAmbienti, (ambienti) {
              final scelti = _ambienti;
              if (scelti == null) return const LinearProgressIndicator();
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final a in ambienti)
                    FilterChip(
                      label: Text(a.nome),
                      selected: scelti.any((s) => s.toLowerCase() == a.nome.toLowerCase()),
                      onSelected: (si) => setState(() {
                        scelti.removeWhere((s) => s.toLowerCase() == a.nome.toLowerCase());
                        if (si) scelti.add(a.nome);
                      }),
                    ),
                ],
              );
            }),
          ],
        ),
      ),
    );
  }
}

class _RigaValore extends StatelessWidget {
  const _RigaValore({
    super.key,
    required this.indice,
    required this.valore,
    required this.pescate,
    required this.onNome,
    required this.onAttivo,
    required this.onElimina,
    this.onIcona,
  });

  final int indice;
  final ValoreCondizione valore;
  final int pescate;
  final ValueChanged<String> onNome;
  final ValueChanged<bool> onAttivo;
  final VoidCallback onElimina;

  /// `null` se la condizione non ha icone (tutte tranne il Meteo).
  final VoidCallback? onIcona;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          ReorderableDragStartListener(index: indice, child: const Icon(Icons.drag_handle)),
          if (onIcona != null)
            IconButton(
              tooltip: 'Icona',
              onPressed: onIcona,
              icon: Icon(iconaValore(valore.icona) ?? Icons.add_circle_outline),
            )
          else
            const SizedBox(width: 8),
          Expanded(
            child: TextFormField(
              initialValue: valore.nome,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                isDense: true,
                border: const OutlineInputBorder(),
                helperText: valore.isNuovo ? 'nuovo' : testoUtilizzo(pescate, femminile: false),
              ),
              style: valore.attivo ? null : const TextStyle(fontStyle: FontStyle.italic),
              onChanged: onNome,
            ),
          ),
          if (valore.isNuovo || pescate == 0)
            IconButton(
              tooltip: 'Togli il valore',
              onPressed: onElimina,
              icon: const Icon(Icons.delete_outline),
            )
          else
            Tooltip(
              message: valore.attivo ? 'Attivo' : 'Disattivato',
              child: Switch(value: valore.attivo, onChanged: onAttivo),
            ),
        ],
      ),
    );
  }
}

/// Griglia delle icone; restituisce il nome scelto, `''` per togliere
/// l'icona, `null` se l'utente annulla.
class _SceltaIcona extends StatelessWidget {
  const _SceltaIcona({required this.attuale});

  final String? attuale;

  @override
  Widget build(BuildContext context) {
    final colori = Theme.of(context).colorScheme;
    return AlertDialog(
      title: const Text('Icona del valore'),
      content: SizedBox(
        width: double.maxFinite,
        child: GridView.count(
          shrinkWrap: true,
          crossAxisCount: 5,
          children: [
            for (final MapEntry(key: nome, value: icona) in iconeValori.entries)
              IconButton(
                tooltip: nome,
                style: IconButton.styleFrom(
                  backgroundColor: nome == attuale ? colori.primaryContainer : null,
                ),
                onPressed: () => Navigator.of(context).pop(nome),
                icon: Icon(icona),
              ),
          ],
        ),
      ),
      actions: [
        if (attuale != null) TextButton(onPressed: () => Navigator.of(context).pop(''), child: const Text('Nessuna icona')),
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Annulla')),
      ],
    );
  }
}
