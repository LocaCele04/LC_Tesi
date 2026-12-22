import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/catalogo/caratteristica.dart';
import '../../models/catalogo/condizione.dart';
import '../../models/catalogo/esca.dart';
import '../../models/catalogo/specie.dart';
import '../../models/catalogo/valore_condizione.dart';
import '../../models/enums.dart';
import '../../models/foto.dart';
import '../../models/obiettivi/progresso_obiettivo.dart';
import '../../models/pescate/cattura_memorabile.dart';
import '../../models/pescate/pescata.dart';
import '../../models/pescate/riepilogo_caratteristica.dart';
import '../../models/pescate/riepilogo_specie.dart';
import 'bozza_non_valida.dart';
import 'dipendenze.dart';

export 'bozza_non_valida.dart';
import 'obiettivi_state.dart';
import 'pescate_state.dart';

/// Catture di una specie nel modulo: specie, totale e quante catture hanno
/// ciascuna caratteristica (es. 7 trote, di cui 5 "Over 30").
class BozzaCattura {
  /// Identifica la riga nel modulo anche se cambia la specie (serve ai
  /// campi di testo per non scambiarsi i valori quando si toglie una riga).
  final int chiave;
  final String? specieNome;
  final int totale;
  final Map<Caratteristica, int> dettagli;

  const BozzaCattura({
    required this.chiave,
    this.specieNome,
    this.totale = 0,
    this.dettagli = const {},
  });

  /// Nessuna cattura contata: la riga non si salva. Una specie cercata
  /// senza catture è una pescata senza catture di quella specie (per le
  /// statistiche un cappotto), proprio come se la riga non ci fosse.
  bool get vuota => totale == 0 && dettagli.values.every((q) => q == 0);

  BozzaCattura copyWith({
    String? specieNome,
    int? totale,
    Map<Caratteristica, int>? dettagli,
  }) {
    return BozzaCattura(
      chiave: chiave,
      specieNome: specieNome ?? this.specieNome,
      totale: totale ?? this.totale,
      dettagli: dettagli ?? this.dettagli,
    );
  }
}

/// Contenuto del modulo "Registra pescata" mentre l'utente lo compila.
///
/// È immutabile come i modelli: ogni modifica crea una nuova bozza. Le
/// temperature restano testo finché non si salva, così un valore scritto a
/// metà ("12,") non viene perso né trasformato.
class BozzaPescata {
  /// Pescata che si sta modificando, `null` per una pescata nuova. Da qui
  /// viene l'id.
  final Pescata? originale;
  final String? spotNome;

  /// Ambiente dello spot scelto: decide quali condizioni compilare.
  final String? ambiente;
  final DateTime data;
  final FasciaOraria? fasciaOraria;

  /// Valore scelto per ogni condizione, per id della condizione.
  final Map<int, ValoreCondizione> valori;
  final List<Esca> esche;
  final List<BozzaCattura> catture;

  /// Specie scritte al momento e non ancora nel catalogo: nascono solo
  /// salvando la pescata, come le esche nuove. Restano qui finché almeno una
  /// riga delle catture le usa.
  final List<String> nuoveSpecie;
  final String tempAcqua;
  final String note;

  /// Foto della pescata: quelle già salvate e quelle appena aggiunte, già
  /// copiate nella cartella dell'app ma non ancora nel database.
  final List<Foto> foto;

  /// Catture memorabili: si aggiungono e si modificano qui e si salvano con
  /// la pescata. Ognuna è una delle catture già contate nel riepilogo (4
  /// trote di cui una memorabile restano 4 trote).
  final List<CatturaMemorabile> memorabili;

  /// Specie che si cercano (almeno una per salvare). In una pescata nuova
  /// le propone l'app quando si sceglie lo spot (vedi
  /// [ModuloPescataNotifier.specieCercateProposte]); una specie scritta al
  /// momento nasce nel catalogo salvando la pescata.
  final List<String> specieCercate;

  /// Come si è pescato (facoltativo): la distanza tra le catture fatte e
  /// quelle che la giornata permetteva senza errori.
  final VotoPescata? voto;

  /// Quanto si è pescato il tratto (facoltativo).
  final SforzoPescata? sforzo;

  const BozzaPescata({
    this.originale,
    this.spotNome,
    this.ambiente,
    required this.data,
    this.fasciaOraria,
    this.valori = const {},
    this.esche = const [],
    this.catture = const [],
    this.nuoveSpecie = const [],
    this.tempAcqua = '',
    this.note = '',
    this.foto = const [],
    this.memorabili = const [],
    this.specieCercate = const [],
    this.voto,
    this.sforzo,
  });

  /// Bozza per modificare [pescata], salvata in uno spot di [ambiente]
  /// (`null` se la pescata non ha più uno spot).
  factory BozzaPescata.da(Pescata pescata, String? ambiente) => BozzaPescata(
        originale: pescata,
        spotNome: pescata.spotNome,
        ambiente: ambiente,
        data: pescata.data,
        fasciaOraria: pescata.fasciaOraria,
        valori: {
          for (final v in pescata.valoriCondizioni)
            if (v.condizioneId != null) v.condizioneId!: v,
        },
        esche: pescata.esche,
        catture: [
          for (var i = 0; i < pescata.riepiloghiSpecie.length; i++)
            BozzaCattura(
              chiave: i,
              specieNome: pescata.riepiloghiSpecie[i].specieNome,
              totale: pescata.riepiloghiSpecie[i].quantita,
              dettagli: {
                for (final d in pescata.riepiloghiSpecie[i].dettagli) d.caratteristica: d.quantita,
              },
            ),
        ],
        tempAcqua: _testo(pescata.tempAcqua),
        note: pescata.note ?? '',
        foto: pescata.foto,
        memorabili: pescata.cattureMemorabili,
        specieCercate: pescata.specieCercate,
        voto: pescata.voto,
        sforzo: pescata.sforzo,
      );

  bool get isNuova => originale == null;

  /// Riassunto di tutto ciò che il salvataggio scriverebbe: due bozze con la
  /// stessa firma salvano la stessa pescata. Serve a capire se l'utente ha
  /// modificato qualcosa. Le righe delle catture vuote non contano, e conta
  /// solo il contenuto delle righe, non la loro chiave. Una riga con la
  /// sola specie è vuota anche lei: non si salva.
  String get firma {
    final condizioni = valori.entries.toList()..sort((a, b) => a.key.compareTo(b.key));
    final escheScelte = esche.map((e) => e.id?.toString() ?? 'nuova:${e.nome.trim().toLowerCase()}').toList()
      ..sort();
    final cercate = specieCercate.map((s) => s.trim().toLowerCase()).toList()..sort();
    return [
      spotNome ?? '',
      'cercate:${cercate.join(',')}',
      '${data.year}-${data.month}-${data.day}',
      fasciaOraria?.name ?? '',
      for (final v in condizioni) '${v.key}=${v.value.id ?? v.value.nome}',
      'esche:${escheScelte.join(',')}',
      for (final c in catture)
        if (!c.vuota)
          [
            c.specieNome ?? '',
            c.totale,
            for (final d in (c.dettagli.entries.where((d) => d.value != 0).toList()
              ..sort((a, b) => a.key.nome.compareTo(b.key.nome))))
              '${d.key.nome}:${d.value}',
          ].join('/'),
      tempAcqua.trim(),
      note.trim(),
      'voto:${voto?.name ?? ''}',
      'sforzo:${sforzo?.name ?? ''}',
      'foto:${foto.map((f) => f.percorso).join(',')}',
      for (final m in memorabili)
        [
          'memorabile',
          m.specieNome,
          m.esca?.nome ?? '',
          for (final c in m.caratteristiche) c.nome,
          for (final f in m.foto) f.percorso,
          m.descrizione ?? '',
        ].join('/'),
    ].join('\u0001');
  }

  BozzaPescata copyWith({
    String? spotNome,
    String? ambiente,
    DateTime? data,
    FasciaOraria? fasciaOraria,
    Map<int, ValoreCondizione>? valori,
    List<Esca>? esche,
    List<BozzaCattura>? catture,
    List<String>? nuoveSpecie,
    String? tempAcqua,
    String? note,
    List<Foto>? foto,
    List<CatturaMemorabile>? memorabili,
    List<String>? specieCercate,
    VotoPescata? voto,
    bool senzaVoto = false,
    SforzoPescata? sforzo,
    bool senzaSforzo = false,
  }) {
    return BozzaPescata(
      originale: originale,
      spotNome: spotNome ?? this.spotNome,
      ambiente: ambiente ?? this.ambiente,
      data: data ?? this.data,
      fasciaOraria: fasciaOraria ?? this.fasciaOraria,
      valori: valori ?? this.valori,
      esche: esche ?? this.esche,
      catture: catture ?? this.catture,
      nuoveSpecie: nuoveSpecie ?? this.nuoveSpecie,
      tempAcqua: tempAcqua ?? this.tempAcqua,
      note: note ?? this.note,
      foto: foto ?? this.foto,
      memorabili: memorabili ?? this.memorabili,
      specieCercate: specieCercate ?? this.specieCercate,
      voto: senzaVoto ? null : (voto ?? this.voto),
      sforzo: senzaSforzo ? null : (sforzo ?? this.sforzo),
    );
  }

  /// `true` se [nome] è tra le specie cercate (senza distinzione di
  /// maiuscole e spazi).
  bool cerca(String nome) => specieCercate.any((s) => _stessoNome(s, nome));

  /// Specie e caratteristiche ancora disponibili per una cattura
  /// memorabile. Ogni memorabile è una delle catture contate: una specie con
  /// 2 catture e già 2 memorabili non si propone più, e lo stesso vale per
  /// una caratteristica contata 1 volta e già usata da una memorabile. Con
  /// [escludi] (la memorabile in posizione [escludi], che si sta
  /// modificando) quella cattura non conta, così le sue scelte restano
  /// disponibili.
  List<({String nome, List<Caratteristica> caratteristiche})> specieDisponibili({int? escludi}) {
    final altre = [
      for (var i = 0; i < memorabili.length; i++)
        if (i != escludi) memorabili[i],
    ];
    return [
      for (final c in catture)
        if (c.specieNome != null &&
            c.totale > altre.where((m) => _stessoNome(m.specieNome, c.specieNome!)).length)
          (
            nome: c.specieNome!,
            caratteristiche: [
              for (final d in c.dettagli.entries)
                if (d.value >
                    altre
                        .where((m) =>
                            _stessoNome(m.specieNome, c.specieNome!) &&
                            m.caratteristiche.any((k) => _stessoNome(k.nome, d.key.nome)))
                        .length)
                  d.key,
            ],
          ),
    ];
  }

  /// Somma delle catture di tutte le specie.
  int get totaleCatture => catture.fold(0, (somma, c) => somma + c.totale);

  bool contieneEsca(Esca esca) => esche.any((e) => _stessaEsca(e, esca));

  /// Catture memorabili di [specie] che resterebbero senza la loro specie
  /// se la riga [chiave] venisse tolta o cambiasse specie (nessun'altra
  /// riga ha la stessa specie).
  int memorabiliSenzaRiga(int chiave) {
    String? specie;
    for (final c in catture) {
      if (c.chiave == chiave) specie = c.specieNome;
    }
    if (specie == null) return 0;
    final altraRiga =
        catture.any((c) => c.chiave != chiave && c.specieNome != null && _stessoNome(c.specieNome!, specie!));
    if (altraRiga) return 0;
    return memorabili.where((m) => _stessoNome(m.specieNome, specie!)).length;
  }

  /// Quante catture memorabili usano [esca].
  int memorabiliConEsca(Esca esca) => memorabili.where((m) => m.esca != null && _stessaEsca(m.esca!, esca)).length;

  /// Problemi che impediscono il salvataggio, in parole per l'utente.
  /// Vuoto se la bozza si può salvare.
  List<String> errori({DateTime? oggi}) {
    final problemi = <String>[];
    // Una pescata già salvata può non avere più lo spot (spot eliminato).
    if (spotNome == null && isNuova) problemi.add('Scegli lo spot.');
    if (fasciaOraria == null) problemi.add('Scegli la fascia oraria.');
    if (specieCercate.isEmpty) problemi.add('Indica almeno una specie cercata.');

    final adesso = oggi ?? DateTime.now();
    if (data.isAfter(DateTime(adesso.year, adesso.month, adesso.day))) {
      problemi.add('La data non può essere nel futuro.');
    }

    final temperatura = erroreTempAcqua;
    if (temperatura != null) problemi.add(temperatura);

    for (var i = 0; i < catture.length; i++) {
      final c = catture[i];
      final nome = c.specieNome ?? 'specie n. ${i + 1}';
      // Una riga senza catture non si salva (vedi [BozzaCattura.vuota]):
      // non serve né la specie né il totale.
      if (c.specieNome == null) {
        if (!c.vuota) problemi.add('Scegli la specie della riga ${i + 1} delle catture.');
      } else if (erroreSpecie(c.chiave) != null) {
        problemi.add('${c.specieNome} compare due volte nelle catture.');
      }
      for (final d in c.dettagli.entries) {
        if (erroreDettaglio(c.chiave, d.key) != null) {
          problemi.add(
            '"${d.key.nome}" ($nome): ${d.value} è più del totale (${c.totale}).',
          );
        }
      }
    }
    problemi.addAll(erroriMemorabili);
    return problemi;
  }

  // Errori da mostrare subito sotto il campo, mentre si compila (vedi
  // docs/scelta_architetturale_controlli_dei_moduli.md). Le stesse regole
  // fermano anche il salvataggio, in [errori].

  /// Temperatura dell'acqua scritta ma non valida; `null` se va bene o è
  /// vuota.
  String? get erroreTempAcqua {
    final problemi = <String>[];
    _controllaTemperatura(problemi, tempAcqua, 'dell\'acqua', 0, 35);
    return problemi.isEmpty ? null : problemi.single;
  }

  /// La specie della riga [chiave] è già in una riga precedente.
  String? erroreSpecie(int chiave) {
    final indice = catture.indexWhere((c) => c.chiave == chiave);
    if (indice < 0) return null;
    final nome = catture[indice].specieNome;
    if (nome == null) return null;
    final ripetuta = catture.take(indice).any((c) => c.specieNome != null && _stessoNome(c.specieNome!, nome));
    return ripetuta ? 'C\'è già una riga con $nome' : null;
  }

  /// Il conteggio della caratteristica [caratteristica] nella riga [chiave]
  /// supera il totale della riga.
  String? erroreDettaglio(int chiave, Caratteristica caratteristica) {
    for (final c in catture) {
      if (c.chiave != chiave) continue;
      final valore = c.dettagli[caratteristica] ?? 0;
      if (valore > c.totale) return 'Più del totale (${c.totale})';
    }
    return null;
  }

  /// Problemi delle catture memorabili rispetto alle catture contate.
  List<String> get erroriMemorabili {
    final problemi = <String>[];
    _controllaMemorabili(problemi);
    return problemi;
  }

  /// Ogni cattura memorabile è una delle catture contate: la sua specie deve
  /// essere tra le catture, le memorabili di una specie non possono essere
  /// più delle sue catture, e lo stesso per ogni caratteristica; l'esca
  /// deve essere tra quelle della pescata. Servono soprattutto quando si
  /// cambiano le catture dopo aver aggiunto le memorabili.
  void _controllaMemorabili(List<String> problemi) {
    final specieMemorabili = <String>[];
    for (final m in memorabili) {
      if (!specieMemorabili.any((s) => _stessoNome(s, m.specieNome))) specieMemorabili.add(m.specieNome);
    }
    for (final specie in specieMemorabili) {
      final diSpecie = memorabili.where((m) => _stessoNome(m.specieNome, specie)).toList();
      BozzaCattura? riga;
      for (final c in catture) {
        if (c.specieNome != null && _stessoNome(c.specieNome!, specie)) riga = c;
      }
      if (riga == null || riga.totale < 1) {
        problemi.add('Ci sono catture da ricordare di $specie, ma $specie non è più tra le catture: '
            'aggiungila alle catture o togli quelle da ricordare.');
        continue;
      }
      if (diSpecie.length > riga.totale) {
        problemi.add('Le catture da ricordare di $specie (${diSpecie.length}) sono più delle catture '
            'di $specie (${riga.totale}).');
      }
      final nomiCaratteristiche = <String>[];
      for (final m in diSpecie) {
        for (final k in m.caratteristiche) {
          if (!nomiCaratteristiche.any((n) => _stessoNome(n, k.nome))) nomiCaratteristiche.add(k.nome);
        }
      }
      for (final nome in nomiCaratteristiche) {
        final memorabiliConQuesta =
            diSpecie.where((m) => m.caratteristiche.any((k) => _stessoNome(k.nome, nome))).length;
        var contate = 0;
        for (final d in riga.dettagli.entries) {
          if (_stessoNome(d.key.nome, nome)) contate = d.value;
        }
        if (memorabiliConQuesta > contate) {
          problemi.add('"$nome" ($specie): $memorabiliConQuesta '
              '${memorabiliConQuesta == 1 ? 'cattura da ricordare' : 'catture da ricordare'} '
              'ma $contate nelle catture.');
        }
      }
    }
    for (final m in memorabili) {
      final esca = m.esca;
      if (esca != null && !contieneEsca(esca)) {
        problemi.add('L\'esca "${esca.nome}" della cattura da ricordare di ${m.specieNome} '
            'non è più tra le esche della pescata.');
      }
    }
  }

  /// Pescata da salvare. Da chiamare solo se [errori] è vuoto. Le righe
  /// senza catture non diventano riepiloghi: per quella specie la pescata
  /// resta senza catture.
  Pescata inPescata() {
    final noteTrim = note.trim();
    return Pescata(
      id: originale?.id,
      foto: foto,
      cattureMemorabili: memorabili,
      data: data,
      fasciaOraria: fasciaOraria!,
      spotNome: spotNome,
      tempAcqua: _numero(tempAcqua),
      note: noteTrim.isEmpty ? null : noteTrim,
      valoriCondizioni: valori.values.toList(),
      esche: esche,
      specieCercate: specieCercate,
      voto: voto,
      sforzo: sforzo,
      riepiloghiSpecie: [
        for (final c in catture)
          if (c.totale > 0)
            RiepilogoSpecie(
              specieNome: c.specieNome!,
              quantita: c.totale,
              dettagli: [
                for (final d in c.dettagli.entries)
                  if (d.value > 0)
                    RiepilogoCaratteristica(caratteristica: d.key, quantita: d.value),
              ],
            ),
      ],
    );
  }

  static void _controllaTemperatura(
    List<String> problemi,
    String testo,
    String di,
    double minimo,
    double massimo,
  ) {
    if (testo.trim().isEmpty) return;
    final valore = _numero(testo);
    if (valore == null) {
      problemi.add('La temperatura $di non è un numero.');
    } else if (valore < minimo || valore > massimo) {
      problemi.add(
        'La temperatura $di deve essere tra ${minimo.round()} e ${massimo.round()} °C.',
      );
    }
  }

  static String _testo(double? valore) {
    if (valore == null) return '';
    return valore == valore.roundToDouble() ? '${valore.round()}' : '$valore';
  }

  /// Numero scritto dall'utente, con la virgola o con il punto.
  static double? _numero(String testo) {
    final pulito = testo.trim().replaceAll(',', '.');
    return pulito.isEmpty ? null : double.tryParse(pulito);
  }
}

bool _stessoNome(String a, String b) => a.trim().toLowerCase() == b.trim().toLowerCase();

bool _stessaEsca(Esca a, Esca b) => a.id != null && b.id != null
    ? a.id == b.id
    : a.nome.trim().toLowerCase() == b.nome.trim().toLowerCase();

/// Pescata da modificare con l'ambiente del suo spot (`null` se la pescata
/// non ha più uno spot). Il modulo di una pescata nuova si apre con `null`.
typedef AperturaPescata = ({Pescata pescata, String? ambiente});

/// Stato del modulo della pescata: `moduloPescataProvider(null)` per una
/// pescata nuova, `moduloPescataProvider((pescata: p, ambiente: a))` per
/// modificarne una. È `autoDispose`: chiudendo la schermata la bozza viene
/// scartata e la prossima apertura riparte dai dati salvati.
final moduloPescataProvider =
    NotifierProvider.autoDispose.family<ModuloPescataNotifier, BozzaPescata, AperturaPescata?>(
  ModuloPescataNotifier.new,
);

class ModuloPescataNotifier extends Notifier<BozzaPescata> {
  ModuloPescataNotifier(this.apertura);

  final AperturaPescata? apertura;
  int _prossimaChiave = 0;

  /// Firma della bozza all'apertura, per sapere se ci sono modifiche.
  String _firmaIniziale = '';

  /// `true` se l'utente ha scelto le specie cercate a mano: cambiando spot
  /// la proposta del nuovo spot non le sostituisce senza chiedere.
  bool _cercateAMano = false;

  @override
  BozzaPescata build() {
    final daModificare = apertura;
    final BozzaPescata bozza;
    if (daModificare != null) {
      final salvata = BozzaPescata.da(daModificare.pescata, daModificare.ambiente);
      // Le specie cercate senza catture non hanno un riepilogo: tornano
      // come righe vuote, come nella pescata nuova, così si aggiunge solo
      // il totale. Vuote, non contano come modifica.
      final righe = [...salvata.catture];
      var chiave = righe.length;
      for (final s in salvata.specieCercate) {
        if (!righe.any((c) => c.specieNome != null && _stessoNome(c.specieNome!, s))) {
          righe.add(BozzaCattura(chiave: chiave++, specieNome: s));
        }
      }
      bozza = salvata.copyWith(catture: righe);
      _prossimaChiave = chiave;
    } else {
      final oggi = ref.read(orologioProvider)();
      bozza = BozzaPescata(data: DateTime(oggi.year, oggi.month, oggi.day));
    }
    _firmaIniziale = bozza.firma;
    return bozza;
  }

  /// `true` se la bozza è diversa da com'era all'apertura: uscendo senza
  /// salvare le modifiche andrebbero perse.
  bool get modificato => state.firma != _firmaIniziale;

  /// Considera la bozza attuale come punto di partenza: per lo spot già
  /// scelto all'apertura (pescata aperta dalla mappa), che non è una
  /// modifica dell'utente.
  void fissaComeIniziale() => _firmaIniziale = state.firma;

  /// Sceglie lo spot. Se cambia l'ambiente cambiano le condizioni da
  /// compilare, quindi i valori già scelti vengono tolti.
  void impostaSpot(String nome, String ambiente) {
    final stessoAmbiente = state.ambiente?.toLowerCase() == ambiente.toLowerCase();
    state = state.copyWith(
      spotNome: nome,
      ambiente: ambiente,
      valori: stessoAmbiente ? state.valori : const {},
    );
  }

  /// `true` se le specie cercate le ha scelte l'utente (non sono la
  /// proposta dell'app).
  bool get specieCercateAMano => _cercateAMano;

  /// Specie cercate da proporre per lo spot e la data della bozza: quelle
  /// dell'ultima pescata nello spot o, per uno spot dove non si è ancora
  /// pescato, dell'ultima pescata nella sua categoria (vedi
  /// `PescateRepository.getSpecieCercateProposte`). Vuota senza spot.
  Future<List<String>> specieCercateProposte() async {
    final spot = state.spotNome;
    if (spot == null) return const [];
    return ref.read(pescateRepositoryProvider).getSpecieCercateProposte(
          spotNome: spot,
          data: state.data,
          escludiPescataId: state.originale?.id,
        );
  }

  /// Usa [specie] come specie cercate proposte dall'app: non conta come
  /// scelta dell'utente.
  ///
  /// Le catture seguono la proposta: ogni specie cercata ha la sua riga,
  /// da completare solo con il totale (vuoto se non se ne sono prese), e
  /// le righe ancora vuote delle specie non più cercate si tolgono.
  void usaSpecieCercateProposte(List<String> specie) {
    _cercateAMano = false;
    state = state.copyWith(specieCercate: List.unmodifiable(specie));
    _allineaCatture();
  }

  /// Una riga di catture per ogni specie cercata che non ne ha già una.
  /// Si tolgono solo righe vuote con una specie non cercata e senza
  /// catture da ricordare: una riga con catture resta sempre (una specie
  /// presa senza cercarla), e così una riga vuota senza specie, aggiunta a
  /// mano.
  void _allineaCatture() {
    bool cercata(String nome) => state.specieCercate.any((s) => _stessoNome(s, nome));
    bool ricordata(String nome) => state.memorabili.any((m) => _stessoNome(m.specieNome, nome));
    final righe = [
      for (final c in state.catture)
        if (!c.vuota || c.specieNome == null || cercata(c.specieNome!) || ricordata(c.specieNome!)) c,
    ];
    for (final s in state.specieCercate) {
      if (!righe.any((c) => c.specieNome != null && _stessoNome(c.specieNome!, s))) {
        righe.add(BozzaCattura(chiave: _prossimaChiave++, specieNome: s));
      }
    }
    state = state.copyWith(catture: righe);
    _pulisciNuoveSpecie();
  }

  /// Aggiunge o toglie [nome] dalle specie cercate, e con lei la sua riga
  /// delle catture come fa la proposta: aggiungendola compare la riga
  /// (se non c'è già), togliendola sparisce la riga se è ancora vuota e
  /// senza catture da ricordare. Le altre righe non si toccano.
  void alternaSpecieCercata(String nome) {
    _cercateAMano = true;
    final togli = state.cerca(nome);
    bool suaRiga(BozzaCattura c) => c.specieNome != null && _stessoNome(c.specieNome!, nome);
    final ricordata = state.memorabili.any((m) => _stessoNome(m.specieNome, nome));
    state = state.copyWith(
      specieCercate: togli
          ? [for (final s in state.specieCercate) if (!_stessoNome(s, nome)) s]
          : [...state.specieCercate, nome],
      catture: togli
          ? [for (final c in state.catture) if (!suaRiga(c) || !c.vuota || ricordata) c]
          : [
              ...state.catture,
              if (!state.catture.any(suaRiga)) BozzaCattura(chiave: _prossimaChiave++, specieNome: nome),
            ],
    );
    _pulisciNuoveSpecie();
  }

  /// Aggiunge alle specie cercate una specie scritta al momento. Se
  /// corrisponde a una specie del [catalogo] o a una già scritta nel modulo
  /// (senza distinzione di maiuscole e spazi) usa quella; altrimenti la
  /// specie nascerà nel catalogo salvando la pescata. Restituisce il nome
  /// usato.
  String aggiungiSpecieCercataNuova(String nome, List<Specie> catalogo) {
    final pulito = nome.trim();
    var scelto = pulito;
    for (final s in [...catalogo.map((s) => s.nome), ...state.nuoveSpecie, ...state.specieCercate]) {
      if (_stessoNome(s, pulito)) scelto = s;
    }
    if (!state.cerca(scelto)) {
      // Una specie davvero nuova entra tra quelle scritte nel modulo, così
      // la sua riga delle catture la mostra
      if (!catalogo.any((s) => _stessoNome(s.nome, scelto)) && !state.nuoveSpecie.contains(scelto)) {
        state = state.copyWith(nuoveSpecie: [...state.nuoveSpecie, scelto]);
      }
      alternaSpecieCercata(scelto);
    }
    _cercateAMano = true;
    return scelto;
  }

  void impostaData(DateTime data) =>
      state = state.copyWith(data: DateTime(data.year, data.month, data.day));

  void impostaFascia(FasciaOraria fascia) => state = state.copyWith(fasciaOraria: fascia);

  /// Sceglie [valore] per [condizione]; `null` (o lo stesso valore già
  /// scelto) lascia la condizione non compilata.
  void impostaValore(Condizione condizione, ValoreCondizione? valore) {
    final valori = Map<int, ValoreCondizione>.of(state.valori);
    if (valore == null || valori[condizione.id]?.id == valore.id) {
      valori.remove(condizione.id);
    } else {
      valori[condizione.id!] = valore;
    }
    state = state.copyWith(valori: valori);
  }

  /// Seleziona l'esca se non è selezionata, altrimenti la toglie. Un'esca
  /// tolta dalla pescata si toglie anche dalle catture memorabili che la
  /// usavano, che restano senza esca (l'esca di una memorabile è sempre una
  /// di quelle della pescata).
  void alternaEsca(Esca esca) {
    if (!state.contieneEsca(esca)) {
      state = state.copyWith(esche: [...state.esche, esca]);
      return;
    }
    state = state.copyWith(
      esche: state.esche.where((e) => !_stessaEsca(e, esca)).toList(),
      memorabili: [
        for (final m in state.memorabili)
          m.esca != null && _stessaEsca(m.esca!, esca)
              ? CatturaMemorabile(
                  id: m.id,
                  pescataId: m.pescataId,
                  specieNome: m.specieNome,
                  descrizione: m.descrizione,
                  caratteristiche: m.caratteristiche,
                  foto: m.foto,
                )
              : m,
      ],
    );
  }

  /// Aggiunge un'esca scritta dall'utente. Se il nome corrisponde a un'esca
  /// del catalogo ([esistenti], senza distinzione di maiuscole e spazi)
  /// seleziona quella invece di crearne un doppione; altrimenti l'esca nuova
  /// verrà creata al salvataggio. Restituisce l'esca selezionata.
  Esca aggiungiEscaNuova(Esca nuova, List<Esca> esistenti) {
    final cercata = Esca(nome: nuova.nome.trim(), descrizione: nuova.descrizione, foto: nuova.foto);
    final esca = esistenti.firstWhere(
      (e) => _stessaEsca(e, cercata),
      orElse: () => cercata,
    );
    if (!state.contieneEsca(esca)) {
      state = state.copyWith(esche: [...state.esche, esca]);
    }
    return esca;
  }

  void aggiungiCattura() {
    state = state.copyWith(
      catture: [...state.catture, BozzaCattura(chiave: _prossimaChiave++)],
    );
  }

  /// Toglie la riga [chiave]. Le catture memorabili della sua specie, se
  /// nessun'altra riga ha quella specie, si tolgono con lei: sono catture
  /// di quella riga (la schermata chiede conferma prima).
  void rimuoviCattura(int chiave) {
    state = state.copyWith(
      catture: state.catture.where((c) => c.chiave != chiave).toList(),
    );
    _pulisciNuoveSpecie();
    _togliMemorabiliSenzaRiga();
  }

  /// Toglie le catture memorabili la cui specie non è più in nessuna riga.
  void _togliMemorabiliSenzaRiga() {
    final rimaste = [
      for (final m in state.memorabili)
        if (state.catture.any((c) => c.specieNome != null && _stessoNome(c.specieNome!, m.specieNome))) m,
    ];
    if (rimaste.length != state.memorabili.length) state = state.copyWith(memorabili: rimaste);
  }

  /// Specie scritta al momento per la riga [chiave]. Se corrisponde a una
  /// specie del [catalogo] o a una già scritta (senza distinzione di
  /// maiuscole e spazi) sceglie quella; altrimenti la specie è *nuova*:
  /// compare tra le specie del modulo e nasce nel catalogo solo salvando la
  /// pescata. Restituisce il nome scelto.
  String aggiungiSpecieNuova(int chiave, String nome, List<Specie> catalogo) {
    var pulito = nome.trim();
    String? esistente;
    for (final s in [...catalogo.map((s) => s.nome), ...state.nuoveSpecie]) {
      if (s.toLowerCase() == pulito.toLowerCase()) esistente = s;
    }
    // Una specie nuova già scritta tra quelle cercate: stesso nome, così
    // non nascono due specie che differiscono solo per le maiuscole.
    for (final s in state.specieCercate) {
      if (esistente == null && _stessoNome(s, pulito)) pulito = s.trim();
    }
    if (esistente == null) {
      state = state.copyWith(nuoveSpecie: [...state.nuoveSpecie, pulito]);
    }
    impostaSpecie(chiave, esistente ?? pulito);
    return esistente ?? pulito;
  }

  /// Specie nuova (non ancora nel catalogo) che verrebbe scartata togliendo
  /// la riga [chiave] o cambiandone la specie in [altra], perché nessun'altra
  /// riga la usa. `null` se non si scarta nulla: serve a chiedere conferma
  /// prima di farlo.
  String? specieScartata(int chiave, {String? altra}) {
    String? attuale;
    for (final c in state.catture) {
      if (c.chiave == chiave) attuale = c.specieNome;
    }
    if (attuale == null || attuale == altra || !state.nuoveSpecie.contains(attuale)) return null;
    final usataAltrove =
        state.catture.any((c) => c.chiave != chiave && c.specieNome == attuale);
    return usataAltrove ? null : attuale;
  }

  void _pulisciNuoveSpecie() {
    final usate = state.catture.map((c) => c.specieNome).toSet();
    final rimaste = state.nuoveSpecie.where(usate.contains).toList();
    if (rimaste.length != state.nuoveSpecie.length) {
      state = state.copyWith(nuoveSpecie: rimaste);
    }
  }

  /// Cambia la specie di una riga: le caratteristiche sono della specie,
  /// quindi quelle già compilate vengono tolte.
  void impostaSpecie(int chiave, String specieNome) {
    _modificaCattura(
      chiave,
      (c) => c.specieNome == specieNome
          ? c
          : BozzaCattura(chiave: c.chiave, specieNome: specieNome, totale: c.totale),
    );
    _pulisciNuoveSpecie();
    _togliMemorabiliSenzaRiga();
  }

  void impostaTotale(int chiave, int totale) =>
      _modificaCattura(chiave, (c) => c.copyWith(totale: totale));

  /// Quante catture della riga hanno [caratteristica]; 0 la toglie.
  void impostaDettaglio(int chiave, Caratteristica caratteristica, int quantita) =>
      _modificaCattura(chiave, (c) {
        final dettagli = Map<Caratteristica, int>.of(c.dettagli);
        if (quantita <= 0) {
          dettagli.remove(caratteristica);
        } else {
          dettagli[caratteristica] = quantita;
        }
        return c.copyWith(dettagli: dettagli);
      });

  void impostaTempAcqua(String testo) => state = state.copyWith(tempAcqua: testo);


  void impostaNote(String testo) => state = state.copyWith(note: testo);

  /// Come si è pescato; `null` toglie il voto.
  void impostaVoto(VotoPescata? voto) =>
      state = voto == null ? state.copyWith(senzaVoto: true) : state.copyWith(voto: voto);

  /// Quanto si è pescato il tratto; `null` lo toglie.
  void impostaSforzo(SforzoPescata? sforzo) =>
      state = sforzo == null ? state.copyWith(senzaSforzo: true) : state.copyWith(sforzo: sforzo);

  /// Aggiunge in fondo le foto appena scelte o scattate.
  void aggiungiFoto(List<Foto> nuove) => state = state.copyWith(foto: [...state.foto, ...nuove]);

  /// Toglie una foto dalla pescata. Il file resta finché non si salva: se
  /// la foto era già salvata lo cancella il repository dopo il salvataggio,
  /// se era nuova lo cancella la pulizia all'avvio.
  void togliFoto(Foto foto) =>
      state = state.copyWith(foto: [for (final f in state.foto) if (f.percorso != foto.percorso) f]);

  /// Cambia l'ordine delle foto (stesse foto, ordine nuovo).
  void riordinaFoto(List<Foto> foto) => state = state.copyWith(foto: foto);

  /// Aggiunge una cattura memorabile, che si salverà con la pescata.
  void aggiungiMemorabile(CatturaMemorabile cattura) =>
      state = state.copyWith(memorabili: [...state.memorabili, cattura]);

  /// Sostituisce la cattura memorabile in posizione [indice] (modificata
  /// nella sua pagina).
  void sostituisciMemorabile(int indice, CatturaMemorabile cattura) => state = state.copyWith(
        memorabili: [
          for (var i = 0; i < state.memorabili.length; i++) i == indice ? cattura : state.memorabili[i],
        ],
      );

  /// Toglie la cattura memorabile in posizione [indice]. Le sue foto
  /// restano nella cartella fino al salvataggio (che cancella quelle non
  /// più usate di una pescata già salvata) o alla pulizia all'avvio.
  void togliMemorabile(int indice) => state = state.copyWith(
        memorabili: [
          for (var i = 0; i < state.memorabili.length; i++)
            if (i != indice) state.memorabili[i],
        ],
      );

  /// Salva la pescata. Se la bozza non è valida lancia [BozzaNonValida]
  /// con l'elenco dei problemi; gli errori del database arrivano invariati.
  Future<Pescata> salva() async {
    final problemi = state.errori(oggi: ref.read(orologioProvider)());
    if (problemi.isNotEmpty) throw BozzaNonValida(problemi);
    return ref.read(elencoPescateProvider.notifier).salva(state.inPescata());
  }

  /// Come [salva], e in più restituisce gli obiettivi che la pescata ha
  /// fatto raggiungere (vedi [obiettiviAppenaRaggiunti]), per l'avviso.
  /// Gli obiettivi si leggono solo con la bozza valida.
  Future<({Pescata pescata, List<ProgressoObiettivo> obiettiviRaggiunti})> salvaControllandoObiettivi() async {
    final problemi = state.errori(oggi: ref.read(orologioProvider)());
    if (problemi.isNotEmpty) throw BozzaNonValida(problemi);
    final obiettivi = ref.read(obiettiviRepositoryProvider);
    final statistiche = ref.read(statisticheServiceProvider);
    final prima = await obiettiviRaggiunti(obiettivi, statistiche);
    final pescata = await salva();
    return (
      pescata: pescata,
      obiettiviRaggiunti: await obiettiviAppenaRaggiunti(obiettivi, statistiche, prima),
    );
  }

  void _modificaCattura(int chiave, BozzaCattura Function(BozzaCattura) modifica) {
    state = state.copyWith(
      catture: [
        for (final c in state.catture) c.chiave == chiave ? modifica(c) : c,
      ],
    );
  }
}
