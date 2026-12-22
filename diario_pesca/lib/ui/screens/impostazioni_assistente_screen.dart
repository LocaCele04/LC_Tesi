import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/assistente/cliente_ai.dart';
import '../state/assistente_state.dart';

/// Impostazioni dell'assistente ([REQ-FUN-22]): la chiave di Gemini, da
/// incollare, e i due modelli, scelti dall'elenco di quelli che la chiave
/// può usare.
class ImpostazioniAssistenteScreen extends ConsumerStatefulWidget {
  const ImpostazioniAssistenteScreen({super.key});

  @override
  ConsumerState<ImpostazioniAssistenteScreen> createState() => _ImpostazioniAssistenteScreenState();
}

class _ImpostazioniAssistenteScreenState extends ConsumerState<ImpostazioniAssistenteScreen> {
  final _chiave = TextEditingController();
  bool _nascosta = true;
  bool _prova = false;
  String? _esito;
  bool _esitoPositivo = false;
  List<ModelloAi>? _modelli;

  @override
  void initState() {
    super.initState();
    ref.read(custodeChiaveProvider).leggi().then((chiave) {
      if (mounted && chiave != null) setState(() => _chiave.text = chiave);
    });
  }

  @override
  void dispose() {
    _chiave.dispose();
    super.dispose();
  }

  Future<void> _salva() async {
    await ref.read(custodeChiaveProvider).scrivi(_chiave.text);
    ref.invalidate(chiaveAssistenteProvider);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(_chiave.text.trim().isEmpty ? 'Chiave eliminata' : 'Chiave salvata')));
  }

  Future<void> _elimina() async {
    _chiave.clear();
    setState(() {
      _modelli = null;
      _esito = null;
    });
    await _salva();
  }

  /// Chiede a Google l'elenco dei modelli: non conta nelle richieste.
  Future<void> _provaChiave() async {
    final chiave = _chiave.text.trim();
    if (chiave.isEmpty) return;
    setState(() {
      _prova = true;
      _esito = null;
    });
    final ai = ref.read(clienteAiProvider)(chiave);
    try {
      final modelli = await ai.modelli();
      await ref.read(custodeChiaveProvider).scrivi(chiave);
      ref.invalidate(chiaveAssistenteProvider);
      if (!mounted) return;
      setState(() {
        _modelli = modelli;
        _esitoPositivo = true;
        _esito = 'La chiave funziona ed è salvata: ${modelli.length} modelli disponibili. Scegli qui sotto quali usare.';
      });
    } on ErroreAi catch (e) {
      if (!mounted) return;
      setState(() {
        _esitoPositivo = false;
        _esito = e.messaggio;
      });
    } finally {
      ai.chiudi();
      if (mounted) setState(() => _prova = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final testo = Theme.of(context).textTheme;
    final colori = Theme.of(context).colorScheme;
    final modelli = ref.watch(modelliAssistenteProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Impostazioni dell\'assistente')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Text('Chiave di Gemini', style: testo.titleMedium),
          const SizedBox(height: 8),
          const Text(
            'Per averne una, gratis:\n'
            '1. apri aistudio.google.com/apikey e accedi con il tuo account Google;\n'
            '2. crea un progetto nuovo e premi "Create API key";\n'
            '3. non collegare un metodo di pagamento: resti nel piano gratuito;\n'
            '4. copia la chiave e incollala qui sotto.',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _chiave,
            obscureText: _nascosta,
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(
              labelText: 'Chiave',
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                tooltip: _nascosta ? 'Mostra' : 'Nascondi',
                icon: Icon(_nascosta ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                onPressed: () => setState(() => _nascosta = !_nascosta),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              FilledButton.icon(
                onPressed: _prova ? null : _provaChiave,
                icon: _prova
                    ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.check),
                label: const Text('Prova e salva'),
              ),
              OutlinedButton(onPressed: _salva, child: const Text('Salva senza provare')),
              TextButton(onPressed: _elimina, child: const Text('Elimina la chiave')),
            ],
          ),
          if (_esito != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_esito!, style: testo.bodyMedium?.copyWith(color: _esitoPositivo ? null : colori.error)),
            ),
          const SizedBox(height: 4),
          Text(
            'La chiave resta nella memoria protetta del telefono: non entra nel backup e non viene mai mostrata '
            'ad altri. Ognuno usa la propria.',
            style: testo.bodySmall,
          ),
          const SizedBox(height: 24),
          Text('Modelli', style: testo.titleMedium),
          const SizedBox(height: 8),
          const Text(
            'Il principale scrive le ricerche; quando finisce le richieste del giorno, o è sovraccarico, si passa da '
            'soli a quello di riserva.',
          ),
          const SizedBox(height: 4),
          Text(
            'L\'elenco contiene tutti i modelli che la chiave può chiamare, anche quelli a pagamento. Senza un metodo '
            'di pagamento non spendi niente: un modello a pagamento risponde solo "limite raggiunto". Quali sono '
            'gratuiti lo vedi su aistudio.google.com/rate-limit (quelli con limiti diversi da 0).',
            style: testo.bodySmall,
          ),
          const SizedBox(height: 12),
          if (_modelli == null) ...[
            Text('Principale: ${modelli.principale}'),
            Text('Di riserva: ${modelli.riserva}'),
            const SizedBox(height: 4),
            Text('Per cambiarli premi "Prova e salva" e scegli dall\'elenco.', style: testo.bodySmall),
          ] else ...[
            _SceltaModello(
              etichetta: 'Principale',
              modelli: _modelli!,
              scelto: modelli.principale,
              onScelta: (m) => ref.read(modelliAssistenteProvider.notifier).imposta(principale: m),
            ),
            const SizedBox(height: 12),
            _SceltaModello(
              etichetta: 'Di riserva',
              modelli: _modelli!,
              scelto: modelli.riserva,
              onScelta: (m) => ref.read(modelliAssistenteProvider.notifier).imposta(riserva: m),
            ),
          ],
        ],
      ),
    );
  }
}

class _SceltaModello extends StatelessWidget {
  const _SceltaModello({
    required this.etichetta,
    required this.modelli,
    required this.scelto,
    required this.onScelta,
  });

  final String etichetta;
  final List<ModelloAi> modelli;
  final String scelto;
  final ValueChanged<String> onScelta;

  @override
  Widget build(BuildContext context) {
    // Il modello scelto resta tra le voci anche se non è più nell'elenco
    final voci = [
      ...modelli,
      if (!modelli.any((m) => m.nome == scelto)) ModelloAi(scelto, '$scelto (non disponibile)'),
    ];
    return DropdownButtonFormField<String>(
      initialValue: scelto,
      isExpanded: true,
      decoration: InputDecoration(labelText: etichetta, border: const OutlineInputBorder()),
      items: [
        for (final m in voci) DropdownMenuItem(value: m.nome, child: Text('${m.nomeVisibile} · ${m.nome}')),
      ],
      onChanged: (m) {
        if (m != null) onScelta(m);
      },
    );
  }
}
