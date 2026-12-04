import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/cataloghi_state.dart';

// Elementi comuni alle schermate dei cataloghi: la riga di un elemento con
// il suo menu, il dialogo per nome e descrizione, l'esecuzione di una
// modifica con il messaggio di esito.

/// Azioni del menu di un elemento del catalogo.
enum AzioneCatalogo { modifica, nascondi, mostra, elimina }

/// "Mai usata", "Usata in 1 pescata", "Usato in 3 pescate"…
String testoUtilizzo(int pescate, {bool femminile = true}) {
  final o = femminile ? 'a' : 'o';
  return switch (pescate) {
    0 => 'Mai usat$o',
    1 => 'Usat$o in 1 pescata',
    _ => 'Usat$o in $pescate pescate',
  };
}

/// Riga di un elemento del catalogo: nome, dettagli, quante volte è usato
/// e il menu con le azioni possibili. Un elemento usato non si elimina:
/// il menu propone di nasconderlo.
class VoceCatalogo extends StatelessWidget {
  const VoceCatalogo({
    super.key,
    required this.titolo,
    this.righe = const [],
    this.nascosta = false,
    this.puoNascondere = true,
    required this.eliminabile,
    required this.onAzione,
    this.leading,
    this.onTap,
    this.etichettaModifica = 'Modifica',
  });

  final String titolo;

  /// Righe del sottotitolo (dettagli, utilizzo…); quelle vuote si saltano.
  final List<String> righe;
  final bool nascosta;
  final bool puoNascondere;
  final bool eliminabile;
  final ValueChanged<AzioneCatalogo> onAzione;
  final Widget? leading;
  final VoidCallback? onTap;
  final String etichettaModifica;

  @override
  Widget build(BuildContext context) {
    final colori = Theme.of(context).colorScheme;
    final sottotitolo = [
      ...righe.where((r) => r.isNotEmpty),
      if (nascosta) 'Nascosta: non compare nei moduli',
    ].join('\n');
    return ListTile(
      leading: leading,
      title: Text(
        titolo,
        style: nascosta ? TextStyle(color: colori.onSurfaceVariant, fontStyle: FontStyle.italic) : null,
      ),
      subtitle: sottotitolo.isEmpty ? null : Text(sottotitolo),
      isThreeLine: sottotitolo.contains('\n'),
      onTap: onTap,
      trailing: PopupMenuButton<AzioneCatalogo>(
        tooltip: 'Azioni',
        onSelected: onAzione,
        itemBuilder: (_) => [
          PopupMenuItem(value: AzioneCatalogo.modifica, child: Text(etichettaModifica)),
          if (puoNascondere)
            nascosta
                ? const PopupMenuItem(value: AzioneCatalogo.mostra, child: Text('Mostra nei moduli'))
                : const PopupMenuItem(value: AzioneCatalogo.nascondi, child: Text('Nascondi')),
          if (eliminabile) const PopupMenuItem(value: AzioneCatalogo.elimina, child: Text('Elimina')),
        ],
      ),
    );
  }
}

/// Intestazione di un gruppo di righe (es. "Nascoste").
class IntestazioneCatalogo extends StatelessWidget {
  const IntestazioneCatalogo(this.testo, {super.key});

  final String testo;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
        child: Text(
          testo,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: Theme.of(context).colorScheme.primary,
              ),
        ),
      );
}

/// Testo mostrato quando un catalogo è vuoto.
class CatalogoVuoto extends StatelessWidget {
  const CatalogoVuoto(this.testo, {super.key});

  final String testo;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(testo, textAlign: TextAlign.center),
        ),
      );
}

/// Chiede nome e un testo facoltativo (descrizione, informazioni, note).
/// Restituisce `null` se l'utente annulla; il testo vuoto diventa `null`.
Future<({String nome, String? testo})?> chiediNomeETesto(
  BuildContext context, {
  required String titolo,
  String etichettaNome = 'Nome',
  String? etichettaTesto = 'Descrizione (facoltativa)',
  String nome = '',
  String? testo,
  String conferma = 'Salva',
}) {
  return showDialog<({String nome, String? testo})>(
    context: context,
    builder: (_) => _DialogoNomeETesto(
      titolo: titolo,
      etichettaNome: etichettaNome,
      etichettaTesto: etichettaTesto,
      nome: nome,
      testo: testo,
      conferma: conferma,
    ),
  );
}

class _DialogoNomeETesto extends StatefulWidget {
  const _DialogoNomeETesto({
    required this.titolo,
    required this.etichettaNome,
    required this.etichettaTesto,
    required this.nome,
    required this.testo,
    required this.conferma,
  });

  final String titolo;
  final String etichettaNome;
  final String? etichettaTesto;
  final String nome;
  final String? testo;
  final String conferma;

  @override
  State<_DialogoNomeETesto> createState() => _DialogoNomeETestoState();
}

class _DialogoNomeETestoState extends State<_DialogoNomeETesto> {
  late final _nome = TextEditingController(text: widget.nome);
  late final _testo = TextEditingController(text: widget.testo ?? '');
  bool _nomeVuoto = false;

  @override
  void dispose() {
    _nome.dispose();
    _testo.dispose();
    super.dispose();
  }

  void _conferma() {
    final nome = _nome.text.trim();
    if (nome.isEmpty) {
      setState(() => _nomeVuoto = true);
      return;
    }
    final testo = _testo.text.trim();
    Navigator.of(context).pop((nome: nome, testo: testo.isEmpty ? null : testo));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.titolo),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _nome,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: widget.etichettaNome,
              errorText: _nomeVuoto ? 'Scrivi un nome' : null,
            ),
            onSubmitted: (_) => _conferma(),
          ),
          if (widget.etichettaTesto != null) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _testo,
              textCapitalization: TextCapitalization.sentences,
              minLines: 1,
              maxLines: 4,
              decoration: InputDecoration(labelText: widget.etichettaTesto),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Annulla')),
        FilledButton(onPressed: _conferma, child: Text(widget.conferma)),
      ],
    );
  }
}

/// `true` se [nome] è già usato da un altro elemento di [esistenti]
/// (senza distinzione di maiuscole e spazi).
bool nomeGiaUsato(String nome, Iterable<String> esistenti) {
  final cercato = nome.trim().toLowerCase();
  return esistenti.any((e) => e.trim().toLowerCase() == cercato);
}

/// Esegue una modifica ai cataloghi: se riesce fa rileggere i dati e mostra
/// [fatto]; se fallisce mostra il motivo in parole. Restituisce `true` se è
/// riuscita.
Future<bool> eseguiModifica(
  BuildContext context,
  WidgetRef ref,
  Future<void> Function() modifica, {
  String? fatto,
}) async {
  final messaggi = ScaffoldMessenger.of(context);
  try {
    await modifica();
  } catch (e) {
    messaggi
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(messaggioErroreCatalogo(e))));
    return false;
  }
  ricaricaCataloghi(ref);
  if (fatto != null) {
    messaggi
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(fatto)));
  }
  return true;
}

/// Avvisa che il nome scelto è già usato.
void avvisaNomeGiaUsato(BuildContext context, String nome) {
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text('Esiste già "$nome".')));
}
