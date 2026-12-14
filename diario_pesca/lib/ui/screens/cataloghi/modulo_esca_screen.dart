import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/catalogo/esca.dart';
import '../../../models/foto.dart';
import '../../state/dipendenze.dart';
import '../../widgets/dialoghi.dart';
import '../../widgets/foto_widgets.dart';
import 'comuni_cataloghi.dart';

/// Modulo di un'esca: nome, descrizione e foto. Senza [esca] ne crea una
/// nuova. [esistenti] serve a non ripetere un nome già usato. Salvando si
/// chiude e restituisce l'esca salvata.
///
/// Con [soloBozza] (esca nuova scritta nel modulo della pescata) non salva
/// niente: restituisce l'esca senza id, che entra nel catalogo solo
/// salvando la pescata e viene scartata se la si toglie dalla selezione,
/// come le specie nuove.
///
/// Le foto aggiunte e poi abbandonate (uscita senza salvare) restano nella
/// cartella fino alla pulizia all'avvio dell'app.
class ModuloEscaScreen extends ConsumerStatefulWidget {
  const ModuloEscaScreen({super.key, this.esca, required this.esistenti, this.soloBozza = false});

  final Esca? esca;
  final List<Esca> esistenti;
  final bool soloBozza;

  @override
  ConsumerState<ModuloEscaScreen> createState() => _ModuloEscaScreenState();
}

class _ModuloEscaScreenState extends ConsumerState<ModuloEscaScreen> {
  late final _nome = TextEditingController(text: widget.esca?.nome ?? '');
  late final _descrizione = TextEditingController(text: widget.esca?.descrizione ?? '');
  late List<Foto> _foto = widget.esca?.foto ?? const [];
  bool _nomeVuoto = false;
  bool _salvataggio = false;

  @override
  void dispose() {
    _nome.dispose();
    _descrizione.dispose();
    super.dispose();
  }

  bool get _modificato {
    final e = widget.esca;
    return _nome.text.trim() != (e?.nome ?? '') ||
        _descrizione.text.trim() != (e?.descrizione ?? '') ||
        _foto.map((f) => f.percorso).join('|') != (e?.foto ?? const []).map((f) => f.percorso).join('|');
  }

  /// Il nome scritto è già di un'altra esca.
  String? get _erroreNomeUsato {
    final nome = _nome.text.trim();
    if (nome.isEmpty) return null;
    final altri = widget.esistenti.where((e) => e.id != widget.esca?.id).map((e) => e.nome);
    return nomeGiaUsato(nome, altri) ? 'Esiste già un\'esca chiamata "$nome"' : null;
  }

  Future<void> _salva() async {
    final nome = _nome.text.trim();
    if (nome.isEmpty) {
      setState(() => _nomeVuoto = true);
      return;
    }
    final altri = widget.esistenti.where((e) => e.id != widget.esca?.id).map((e) => e.nome);
    if (nomeGiaUsato(nome, altri)) {
      avvisaNomeGiaUsato(context, nome);
      return;
    }
    final descrizione = _descrizione.text.trim();
    if (widget.soloBozza) {
      Navigator.of(context).pop(Esca(
        nome: nome,
        descrizione: descrizione.isEmpty ? null : descrizione,
        foto: _foto,
      ));
      return;
    }
    setState(() => _salvataggio = true);
    Esca? salvata;
    final riuscito = await eseguiModifica(
      context,
      ref,
      () async => salvata = await ref.read(catalogoRepositoryProvider).salvaEsca(Esca(
            id: widget.esca?.id,
            nome: nome,
            // Costruttore completo: copyWith non svuoterebbe la descrizione.
            descrizione: descrizione.isEmpty ? null : descrizione,
            attiva: widget.esca?.attiva ?? true,
            foto: _foto,
          )),
      fatto: widget.esca == null ? 'Esca "$nome" aggiunta.' : null,
    );
    if (!mounted) return;
    setState(() => _salvataggio = false);
    if (riuscito) Navigator.of(context).pop(salvata);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (uscito, _) async {
        if (uscito) return;
        final navigatore = Navigator.of(context);
        if (!_modificato ||
            await chiediConferma(
              context,
              titolo: 'Uscire senza salvare?',
              messaggio: 'Le modifiche all\'esca andranno perse.',
              conferma: 'Esci',
            )) {
          navigatore.pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(title: Text(widget.esca == null ? 'Nuova esca' : 'Modifica esca')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            TextField(
              controller: _nome,
              autofocus: widget.esca == null,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Nome',
                // Nome mancante: lo segnala il salvataggio. Nome già usato:
                // si vede subito, mentre si scrive.
                errorText: _nomeVuoto ? 'Scrivi un nome' : _erroreNomeUsato,
              ),
              onChanged: (_) => setState(() => _nomeVuoto = false),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descrizione,
              textCapitalization: TextCapitalization.sentences,
              minLines: 1,
              maxLines: 4,
              decoration: const InputDecoration(labelText: 'Descrizione (facoltativa)'),
            ),
            const SizedBox(height: 20),
            Text('Foto', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            SezioneFoto(
              foto: _foto,
              onAggiunte: (nuove) => setState(() => _foto = [..._foto, ...nuove]),
              onTogli: (f) => setState(() => _foto = [
                    for (final g in _foto)
                      if (g.percorso != f.percorso) g,
                  ]),
              onRiordina: (ordinate) => setState(() => _foto = ordinate),
            ),
            const SizedBox(height: 32),
            if (widget.soloBozza) ...[
              Text(
                'L\'esca entra nel catalogo solo salvando la pescata.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
            ],
            FilledButton.icon(
              onPressed: _salvataggio ? null : _salva,
              icon: Icon(widget.soloBozza ? Icons.add : Icons.save_outlined),
              label: Text(widget.soloBozza ? 'Aggiungi alla pescata' : 'Salva'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Miniatura della prima foto di un'esca, per la sua riga nel catalogo:
/// toccandola si aprono le foto a tutto schermo. Senza foto, un'icona.
class MiniaturaEsca extends StatelessWidget {
  const MiniaturaEsca({super.key, required this.esca});

  final Esca esca;

  static const lato = 48.0;

  @override
  Widget build(BuildContext context) {
    final colori = Theme.of(context).colorScheme;
    if (esca.foto.isEmpty) {
      return SizedBox(
        width: lato,
        height: lato,
        child: Icon(Icons.phishing_outlined, color: colori.onSurfaceVariant),
      );
    }
    return Tooltip(
      message: 'Foto di ${esca.nome}',
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => GalleriaFotoScreen(foto: esca.foto)),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            width: lato,
            height: lato,
            child: ImmagineFoto(esca.foto.first.percorsoThumbnail),
          ),
        ),
      ),
    );
  }
}
