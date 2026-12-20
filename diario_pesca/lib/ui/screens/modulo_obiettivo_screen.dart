import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/catalogo/caratteristica.dart';
import '../../models/obiettivi/obiettivo.dart';
import '../state/catalogo_state.dart';
import '../state/dipendenze.dart';
import '../state/obiettivi_state.dart';
import '../widgets/dialoghi.dart';
import '../widgets/dialogo_nome.dart';
import '../widgets/filtri.dart';

/// Modulo di un obiettivo: specie, caratteristica facoltativa (una sola,
/// vedi [REQ-DES-04]), quante catture e anno. Una caratteristica nuova
/// entra nel catalogo della specie quando si salva l'obiettivo.
class ModuloObiettivoScreen extends ConsumerStatefulWidget {
  const ModuloObiettivoScreen({super.key, this.obiettivo, required this.anno});

  /// Obiettivo da modificare; `null` per aggiungerne uno.
  final Obiettivo? obiettivo;

  /// Anno proposto per un obiettivo nuovo.
  final int anno;

  @override
  ConsumerState<ModuloObiettivoScreen> createState() => _ModuloObiettivoScreenState();
}

class _ModuloObiettivoScreenState extends ConsumerState<ModuloObiettivoScreen> {
  String? _specie;
  Caratteristica? _caratteristica;
  late int _anno;
  late final TextEditingController _quantita;
  bool _modificato = false;
  bool _salvataggioInCorso = false;

  bool get _nuovo => widget.obiettivo == null;

  @override
  void initState() {
    super.initState();
    final obiettivo = widget.obiettivo;
    _specie = obiettivo?.specieNome;
    _caratteristica = obiettivo?.caratteristica;
    _anno = obiettivo?.anno ?? widget.anno;
    _quantita = TextEditingController(text: obiettivo == null ? '' : '${obiettivo.quantita}');
  }

  @override
  void dispose() {
    _quantita.dispose();
    super.dispose();
  }

  void _avvisa(String testo) => ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(testo)));

  Future<void> _scegliSpecie() async {
    final tutte = await ref.read(specieProvider.future);
    // Le specie nascoste non si propongono, tranne quella già scelta
    final valori = [for (final s in tutte) if (s.attiva || s.nome == _specie) s.nome];
    if (!mounted) return;
    if (valori.isEmpty) {
      _avvisa('Nessuna specie nel catalogo: si aggiungono registrando una pescata.');
      return;
    }
    final scelta = await scegliUno<String>(
      context,
      titolo: 'Specie',
      tutti: null,
      valori: valori,
      etichetta: (s) => s,
      attuale: _specie,
    );
    final valore = scelta?.valore;
    if (valore == null || valore == _specie) return;
    setState(() {
      _specie = valore;
      // Le caratteristiche sono della specie: cambiandola si riparte
      _caratteristica = null;
      _modificato = true;
    });
  }

  Future<List<Caratteristica>> _caratteristicheDellaSpecie() async {
    final tutte = await ref.read(caratteristicheProvider(_specie!).future);
    final attuale = _caratteristica;
    return [
      for (final c in tutte)
        if (c.attiva || c.id == attuale?.id) c,
      // Una caratteristica scritta ora, non ancora nel catalogo
      if (attuale != null && attuale.isNuovo) attuale,
    ];
  }

  Future<void> _scegliCaratteristica() async {
    final valori = await _caratteristicheDellaSpecie();
    if (!mounted) return;
    final scelta = await scegliUno<Caratteristica>(
      context,
      titolo: 'Caratteristica',
      tutti: 'Tutta la specie',
      valori: valori,
      etichetta: (c) => c.nome,
      attuale: _caratteristica,
    );
    if (scelta == null || scelta.valore == _caratteristica) return;
    setState(() {
      _caratteristica = scelta.valore;
      _modificato = true;
    });
  }

  Future<void> _nuovaCaratteristica() async {
    final nome = await chiediNome(context, titolo: 'Nuova caratteristica', etichetta: 'Nome (es. Over 40)');
    if (nome == null || !mounted) return;
    final esistenti = await _caratteristicheDellaSpecie();
    if (!mounted) return;
    final uguale = esistenti.where((c) => c.nome.trim().toLowerCase() == nome.toLowerCase());
    setState(() {
      // Se c'è già, si usa quella invece di crearne un doppione
      _caratteristica = uguale.isNotEmpty ? uguale.first : Caratteristica(specieNome: _specie!, nome: nome);
      _modificato = true;
    });
  }

  Future<void> _scegliAnno() async {
    // Gli anni si leggono con watch in build: il provider è autoDispose e,
    // letto solo qui con read, verrebbe scartato prima di finire.
    final caricati =
        ref.read(anniObiettiviProvider).value ?? anniObiettivi(annoInCorso: ref.read(orologioProvider)().year);
    final anni = {...caricati, _anno}.toList()..sort((a, b) => b - a);
    final scelta = await scegliUno<int>(
      context,
      titolo: 'Anno',
      tutti: null,
      valori: anni,
      etichetta: (a) => '$a',
      attuale: _anno,
    );
    final valore = scelta?.valore;
    if (valore == null || valore == _anno) return;
    setState(() {
      _anno = valore;
      _modificato = true;
    });
  }

  Future<void> _salva() async {
    final messaggi = ScaffoldMessenger.of(context);
    final navigatore = Navigator.of(context);
    final specie = _specie;
    if (specie == null) {
      await mostraProblemi(context, const ['Scegli la specie.']);
      return;
    }
    final obiettivo = Obiettivo(
      id: widget.obiettivo?.id,
      specieNome: specie,
      anno: _anno,
      quantita: int.tryParse(_quantita.text.trim()) ?? 0,
      caratteristica: _caratteristica,
    );
    setState(() => _salvataggioInCorso = true);
    List<String> problemi = const [];
    try {
      final altri = await ref.read(obiettiviRepositoryProvider).getObiettivi(anno: _anno);
      problemi = problemiObiettivo(obiettivo, altri);
      if (problemi.isEmpty) {
        await salvaObiettivo(ref, obiettivo);
        // L'elenco mostra l'anno dell'obiettivo appena salvato
        ref.read(annoObiettiviProvider.notifier).scegli(_anno);
        messaggi
          ..clearSnackBars()
          ..showSnackBar(const SnackBar(content: Text('Obiettivo salvato')));
        navigatore.pop();
      }
    } catch (e) {
      messaggi
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text('Salvataggio non riuscito: $e')));
    } finally {
      if (mounted) setState(() => _salvataggioInCorso = false);
    }
    if (problemi.isNotEmpty && mounted) await mostraProblemi(context, problemi);
  }

  Future<void> _elimina() async {
    final obiettivo = widget.obiettivo!;
    final messaggi = ScaffoldMessenger.of(context);
    final navigatore = Navigator.of(context);
    final conferma = await chiediConferma(
      context,
      titolo: 'Eliminare l\'obiettivo?',
      messaggio: '${nomeObiettivo(obiettivo)}, ${obiettivo.quantita} nel ${obiettivo.anno}. Le pescate non cambiano.',
      conferma: 'Elimina',
    );
    if (!conferma) return;
    try {
      await eliminaObiettivo(ref, obiettivo.id!);
      messaggi
        ..clearSnackBars()
        ..showSnackBar(const SnackBar(content: Text('Obiettivo eliminato')));
      navigatore.pop();
    } catch (e) {
      messaggi
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text('Eliminazione non riuscita: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final testo = Theme.of(context).textTheme;
    final specie = _specie;
    // Tiene vivi gli anni da scegliere finché il modulo è aperto
    ref.watch(anniObiettiviProvider);
    return UscitaProtetta(
      modificato: _modificato,
      messaggio: 'Le modifiche all\'obiettivo andranno perse.',
      child: Scaffold(
        appBar: AppBar(
          title: Text(_nuovo ? 'Nuovo obiettivo' : 'Modifica obiettivo'),
          actions: [
            if (!_nuovo)
              IconButton(
                tooltip: 'Elimina',
                icon: const Icon(Icons.delete_outline),
                onPressed: _elimina,
              ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Specie'),
              subtitle: Text(specie ?? 'Scegli la specie'),
              trailing: const Icon(Icons.arrow_drop_down),
              onTap: _scegliSpecie,
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              enabled: specie != null,
              title: const Text('Caratteristica'),
              subtitle: Text(_caratteristica?.nome ?? 'Tutta la specie'),
              trailing: const Icon(Icons.arrow_drop_down),
              onTap: _scegliCaratteristica,
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: specie == null ? null : _nuovaCaratteristica,
                icon: const Icon(Icons.add),
                label: const Text('Nuova caratteristica'),
              ),
            ),
            Text(
              'Un obiettivo ha al massimo una caratteristica: per "marmorate over 70" crea una caratteristica '
              'con quel nome.',
              style: testo.bodySmall,
            ),
            const SizedBox(height: 24),
            TextField(
              controller: _quantita,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Quante catture',
                border: OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() => _modificato = true),
            ),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Anno'),
              subtitle: Text('$_anno'),
              trailing: const Icon(Icons.arrow_drop_down),
              onTap: _scegliAnno,
            ),
            Text(
              'Contano tutte le catture registrate nelle pescate del $_anno, anche quando non cercavi questa specie. '
              'L\'obiettivo vale fino alla fine dell\'anno.',
              style: testo.bodySmall,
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
              label: const Text('Salva obiettivo'),
            ),
          ],
        ),
      ),
    );
  }
}
