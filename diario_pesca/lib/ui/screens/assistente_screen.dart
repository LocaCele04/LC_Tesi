import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/assistente/richiesta_salvata.dart';
import '../../models/assistente/risposta_assistente.dart';
import '../state/assistente_state.dart';
import '../widgets/dialoghi.dart';
import 'impostazioni_assistente_screen.dart';

/// Domande d'esempio, da toccare.
const domandeEsempioAssistente = [
  'Quante trote ho preso quest\'anno?',
  'In quale spot ho fatto più catture quest\'anno?',
  'In quali spot ho preso di più il giorno dopo la pioggia?',
  'Come sono andate le catture mese per mese l\'anno scorso?',
];

/// Assistente del diario ([REQ-FUN-22]), dal menu delle statistiche: una
/// domanda in italiano, la risposta (frase, barre o tabella, la query) e le
/// richieste salvate, che si rilanciano senza AI.
class AssistenteScreen extends ConsumerStatefulWidget {
  const AssistenteScreen({super.key});

  @override
  ConsumerState<AssistenteScreen> createState() => _AssistenteScreenState();
}

class _AssistenteScreenState extends ConsumerState<AssistenteScreen> {
  final _domanda = TextEditingController();

  @override
  void dispose() {
    _domanda.dispose();
    super.dispose();
  }

  void _chiedi([String? testo]) {
    if (testo != null) _domanda.text = testo;
    FocusScope.of(context).unfocus();
    ref.read(assistenteProvider.notifier).chiedi(_domanda.text);
  }

  void _apriImpostazioni() => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const ImpostazioniAssistenteScreen()),
      );

  Future<void> _elimina(RichiestaSalvata richiesta) async {
    final conferma = await chiediConferma(
      context,
      titolo: 'Eliminare la richiesta?',
      messaggio: '"${richiesta.domanda}" non sarà più tra le salvate.',
      conferma: 'Elimina',
    );
    if (conferma) await ref.read(assistenteProvider.notifier).elimina(richiesta);
  }

  @override
  Widget build(BuildContext context) {
    final testo = Theme.of(context).textTheme;
    final chiave = ref.watch(chiaveAssistenteProvider);
    final stato = ref.watch(assistenteProvider);
    final haChiave = chiave.value?.isNotEmpty == true;
    final inCorso = stato.risposta.isLoading;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Assistente'),
        actions: [
          IconButton(
            tooltip: 'Impostazioni dell\'assistente',
            icon: const Icon(Icons.settings_outlined),
            onPressed: _apriImpostazioni,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          if (chiave.isLoading)
            const LinearProgressIndicator()
          else if (!haChiave)
            _SenzaChiave(onImposta: _apriImpostazioni)
          else ...[
            TextField(
              controller: _domanda,
              minLines: 1,
              maxLines: 4,
              textInputAction: TextInputAction.send,
              onSubmitted: inCorso ? null : (_) => _chiedi(),
              decoration: const InputDecoration(
                hintText: 'Chiedi al tuo diario…',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: ListenableBuilder(
                listenable: _domanda,
                builder: (context, _) => FilledButton.icon(
                  onPressed: inCorso || _domanda.text.trim().isEmpty ? null : _chiedi,
                  icon: const Icon(Icons.send),
                  label: const Text('Chiedi'),
                ),
              ),
            ),
            Text(
              'A Google arriva solo il testo della domanda, con la descrizione del diario e i nomi del '
              'catalogo: le tue pescate restano sul telefono.',
              style: testo.bodySmall,
            ),
            if (stato.risposta.value == null && !inCorso && !stato.risposta.hasError) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final esempio in domandeEsempioAssistente)
                    ActionChip(label: Text(esempio), onPressed: () => _chiedi(esempio)),
                ],
              ),
            ],
          ],
          const SizedBox(height: 16),
          switch (stato.risposta) {
            AsyncLoading() => const Column(
                children: [
                  LinearProgressIndicator(),
                  SizedBox(height: 8),
                  Text('Sto cercando la risposta…'),
                ],
              ),
            AsyncError(:final error) => Text(
                messaggioErroreAssistente(error),
                style: testo.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.error),
              ),
            AsyncData(:final value) => value == null
                ? const SizedBox.shrink()
                : _Risposta(
                    value,
                    salvata: stato.salvata,
                    onSalva: () => ref.read(assistenteProvider.notifier).salva(),
                  ),
          },
          const SizedBox(height: 24),
          Text('Richieste salvate', style: testo.titleMedium),
          const SizedBox(height: 4),
          _RichiesteSalvate(
            onApri: (r) {
              _domanda.text = r.domanda;
              ref.read(assistenteProvider.notifier).rilancia(r);
            },
            onElimina: _elimina,
          ),
        ],
      ),
    );
  }
}

class _SenzaChiave extends StatelessWidget {
  const _SenzaChiave({required this.onImposta});

  final VoidCallback onImposta;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Serve una chiave di Gemini', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              const Text(
                'L\'assistente usa Gemini di Google per trasformare la tua domanda in una ricerca nel diario. '
                'Ognuno usa la propria chiave, gratuita: si crea in due minuti su Google AI Studio. '
                'Le richieste salvate funzionano anche senza.',
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: onImposta,
                icon: const Icon(Icons.key),
                label: const Text('Imposta la chiave'),
              ),
            ],
          ),
        ),
      );
}

/// La risposta: frase, barre o tabella, la query e il pulsante per salvarla.
class _Risposta extends StatelessWidget {
  const _Risposta(this.risultato, {required this.salvata, required this.onSalva});

  final RisultatoAssistente risultato;
  final bool salvata;
  final VoidCallback onSalva;

  @override
  Widget build(BuildContext context) {
    final testo = Theme.of(context).textTheme;
    final piano = risultato.piano;
    final vuoto = risultato.righe.isEmpty;
    final barre = !vuoto && (piano.tipo == TipoRisposta.classifica || piano.tipo == TipoRisposta.andamento);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(risultato.domanda, style: testo.bodySmall),
            const SizedBox(height: 4),
            Text(
              vuoto ? 'Nessun risultato: nel diario non c\'è niente che risponda alla domanda.' : risultato.frase,
              style: testo.titleMedium,
            ),
            if (risultato.troncato)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('Mostro solo le prime ${risultato.righe.length} righe.', style: testo.bodySmall),
              ),
            if (barre) ...[const SizedBox(height: 12), _Barre(risultato)],
            if (!vuoto && piano.tipo == TipoRisposta.tabella) ...[const SizedBox(height: 12), _Tabella(risultato)],
            if (!vuoto && piano.tipo != TipoRisposta.tabella)
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: const Text('Vedi tutti i dati'),
                children: [_Tabella(risultato)],
              ),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('Come l\'ho calcolato'),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  piano.spiegazione.isEmpty
                      ? 'Per questa richiesta non c\'è una spiegazione: è stata salvata con una versione precedente.'
                      : piano.spiegazione,
                ),
                // La query resta per chi vuole controllarla (o per la tesi)
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: Text('Mostra la query SQL', style: testo.bodySmall),
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: SelectableText(piano.sql, style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
                    ),
                    const SizedBox(height: 8),
                  ],
                ),
              ],
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: salvata ? null : onSalva,
                icon: Icon(salvata ? Icons.bookmark : Icons.bookmark_add_outlined),
                label: Text(salvata ? 'Salvata' : 'Salva richiesta'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Barre orizzontali: la prima colonna è l'etichetta, la seconda il numero.
/// Al massimo 20.
class _Barre extends StatelessWidget {
  const _Barre(this.risultato);

  final RisultatoAssistente risultato;

  @override
  Widget build(BuildContext context) {
    final colonne = risultato.colonne;
    if (colonne.length < 2) return const SizedBox.shrink();
    final voci = [
      for (final r in risultato.righe.take(20))
        if (r[colonne[1]] is num) (formattaValore(r[colonne[0]]), (r[colonne[1]] as num).toDouble()),
    ];
    if (voci.isEmpty) return const SizedBox.shrink();
    final massimo = voci.map((v) => v.$2).reduce((a, b) => a > b ? a : b);
    final testo = Theme.of(context).textTheme;
    return Column(
      children: [
        for (final (etichetta, valore) in voci)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(etichetta, style: testo.bodyMedium)),
                    Text(formattaValore(valore), style: testo.titleSmall),
                  ],
                ),
                const SizedBox(height: 2),
                LinearProgressIndicator(
                  value: massimo <= 0 ? 0 : (valore / massimo).clamp(0.0, 1.0).toDouble(),
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(4),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Tabella extends StatelessWidget {
  const _Tabella(this.risultato);

  final RisultatoAssistente risultato;

  @override
  Widget build(BuildContext context) {
    final colonne = risultato.colonne;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columnSpacing: 20,
        headingRowHeight: 40,
        dataRowMinHeight: 32,
        dataRowMaxHeight: 40,
        columns: [for (final c in colonne) DataColumn(label: Text(risultato.piano.etichetta(c)))],
        rows: [
          for (final r in risultato.righe)
            DataRow(cells: [for (final c in colonne) DataCell(Text(formattaValore(r[c])))]),
        ],
      ),
    );
  }
}

class _RichiesteSalvate extends ConsumerWidget {
  const _RichiesteSalvate({required this.onApri, required this.onElimina});

  final ValueChanged<RichiestaSalvata> onApri;
  final ValueChanged<RichiestaSalvata> onElimina;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final richieste = ref.watch(richiesteSalvateProvider);
    final testo = Theme.of(context).textTheme;
    return switch (richieste) {
      AsyncData(:final value) when value.isEmpty => Text(
          'Salva una risposta per rilanciarla quando vuoi: gira solo sul telefono, anche offline, e non usa '
          'richieste di Gemini.',
          style: testo.bodySmall,
        ),
      AsyncData(:final value) => Column(
          children: [
            for (final r in value)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.bookmark_outline),
                title: Text(r.domanda),
                onTap: () => onApri(r),
                trailing: IconButton(
                  tooltip: 'Elimina',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => onElimina(r),
                ),
              ),
          ],
        ),
      AsyncError(:final error) => Text('Impossibile leggere le richieste salvate: $error'),
      _ => const LinearProgressIndicator(),
    };
  }
}
