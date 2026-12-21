import 'package:diario_pesca/data/database_helper.dart';
import 'package:diario_pesca/models/catalogo/caratteristica.dart';
import 'package:diario_pesca/models/catalogo/esca.dart';
import 'package:diario_pesca/models/catalogo/specie.dart';
import 'package:diario_pesca/models/enums.dart';
import 'package:diario_pesca/models/foto.dart';
import 'package:diario_pesca/models/pescate/cattura_memorabile.dart';
import 'package:diario_pesca/models/pescate/pescata.dart';
import 'package:diario_pesca/models/territorio/categoria.dart';
import 'package:diario_pesca/models/territorio/spot.dart';
import 'package:diario_pesca/ui/state/catalogo_state.dart';
import 'package:diario_pesca/ui/state/dipendenze.dart';
import 'package:diario_pesca/ui/state/modulo_pescata_state.dart';
import 'package:diario_pesca/ui/state/pescate_state.dart';
import 'package:diario_pesca/ui/state/spot_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'supporto/condizioni_di_prova.dart';

/// "Oggi" per tutti i test.
final oggi = DateTime(2026, 2, 20, 12);

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late DatabaseHelper dbHelper;
  late ProviderContainer container;
  late Caratteristica over30;

  setUp(() async {
    dbHelper = DatabaseHelper.inMemory();
    await aggiungiCondizioniDiProva(dbHelper);
    container = ProviderContainer.test(
      overrides: [
        databaseHelperProvider.overrideWith((ref) => dbHelper),
        orologioProvider.overrideWith((ref) => () => oggi),
      ],
      retry: (tentativo, errore) => null,
    );
    // Il modulo resta aperto per tutto il test (come la schermata).
    container.listen(moduloPescataProvider(null), (_, _) {});

    final territorio = container.read(territorioRepositoryProvider);
    await territorio.inserisciCategoria(const Categoria(nome: 'Valle'));
    await territorio.salvaSpotConCoordinate(
      const Spot(nome: 'Valbrina', ambiente: 'Torrente', categoriaNome: 'Valle'),
    );
    await territorio.salvaSpotConCoordinate(
      const Spot(nome: 'Riva Bassa', ambiente: 'Torrente', categoriaNome: 'Valle'),
    );
    await territorio.salvaSpotConCoordinate(
      const Spot(nome: 'Lago Smeraldo', ambiente: 'Lago', categoriaNome: 'Valle'),
    );
    final catalogo = container.read(catalogoRepositoryProvider);
    await catalogo.inserisciSpecie(const Specie(nome: 'Trota'));
    await catalogo.inserisciSpecie(const Specie(nome: 'Temolo'));
    over30 = await catalogo.salvaCaratteristica(
      const Caratteristica(specieNome: 'Trota', nome: 'Over 30'),
    );
    await catalogo.salvaEsca(const Esca(nome: 'Gomma verde 7 cm'));
  });

  tearDown(() async {
    await dbHelper.close();
  });

  BozzaPescata bozza() => container.read(moduloPescataProvider(null));
  ModuloPescataNotifier modulo() => container.read(moduloPescataProvider(null).notifier);

  group('Modulo pescata - Controlli', () {
    test('la bozza parte da oggi; senza spot e fascia oraria non si salva', () async {
      expect(bozza().data, DateTime(2026, 2, 20));
      expect(bozza().errori(oggi: oggi), [
        'Scegli lo spot.',
        'Scegli la fascia oraria.',
        'Indica almeno una specie cercata.',
      ]);

      await expectLater(modulo().salva(), throwsA(isA<BozzaNonValida>()));
      expect(await container.read(elencoPescateProvider.future), isEmpty);
    });

    test('segnala data futura, temperature non valide e catture incomplete', () {
      final m = modulo();
      m.impostaSpot('Valbrina', 'Torrente');
      m.impostaFascia(FasciaOraria.alba);
      m.alternaSpecieCercata('Trota');
      // Qui le righe si aggiungono a mano: la riga della trota cercata non serve
      m.rimuoviCattura(bozza().catture.single.chiave);
      m.impostaData(DateTime(2026, 2, 21));
      m.impostaTempAcqua('40');
      m.aggiungiCattura(); // senza specie e senza totale
      m.aggiungiCattura();
      m.aggiungiCattura();
      final righe = bozza().catture;
      m.impostaSpecie(righe[1].chiave, 'Trota');
      m.impostaTotale(righe[1].chiave, 2);
      m.impostaDettaglio(righe[1].chiave, over30, 3);
      m.impostaSpecie(righe[2].chiave, 'trota');
      m.impostaTotale(righe[2].chiave, 1);

      expect(bozza().errori(oggi: oggi), [
        'La data non può essere nel futuro.',
        'La temperatura dell\'acqua deve essere tra 0 e 35 °C.',
        '"Over 30" (Trota): 3 è più del totale (2).',
        'trota compare due volte nelle catture.',
      ]);

      // Corretti i dati la bozza è valida; la virgola decimale è accettata
      m.impostaData(DateTime(2026, 2, 19));
      m.impostaTempAcqua('8,5');
      m.rimuoviCattura(righe[0].chiave);
      m.rimuoviCattura(righe[2].chiave);
      m.impostaTotale(righe[1].chiave, 7);
      expect(bozza().errori(oggi: oggi), isEmpty);
      expect(bozza().totaleCatture, 7);
      expect(bozza().inPescata().tempAcqua, 8.5);
    });
  });

  group('Modulo pescata - Compilazione', () {
    test('le condizioni dipendono dall\'ambiente: cambiandolo i valori scelti si tolgono', () async {
      final m = modulo();
      m.impostaSpot('Valbrina', 'Torrente');
      final condizioni = await container.read(condizioniPerFormProvider((ambiente: 'Torrente', pescataId: null)).future);
      expect(condizioni.map((c) => c.nome), containsAll(['Livello', 'Trasparenza', 'Fondo', 'Meteo']));
      final livello = condizioni.firstWhere((c) => c.nome == 'Livello');
      final morbida = livello.valori.firstWhere((v) => v.nome == 'Morbida');

      m.impostaValore(livello, morbida);
      expect(bozza().valori[livello.id]?.nome, 'Morbida');
      // Toccare di nuovo lo stesso valore lo toglie
      m.impostaValore(livello, morbida);
      expect(bozza().valori, isEmpty);

      m.impostaValore(livello, morbida);
      m.impostaSpot('Riva Bassa', 'Torrente');
      expect(bozza().valori, hasLength(1));
      m.impostaSpot('Lago Smeraldo', 'Lago');
      expect(bozza().valori, isEmpty);
      final delLago = await container.read(condizioniPerFormProvider((ambiente: 'Lago', pescataId: null)).future);
      expect(delLago.map((c) => c.nome), ['Meteo']);
    });

    test('esche: una nuova esca con il nome di una esistente seleziona quella', () async {
      final m = modulo();
      final catalogo = await container.read(escheProvider.future);

      final esistente = m.aggiungiEscaNuova(const Esca(nome: '  gomma VERDE 7 cm '), catalogo);
      expect(esistente.id, isNotNull);
      final nuova = m.aggiungiEscaNuova(const Esca(nome: 'Streamer nero'), catalogo);
      expect(nuova.isNuovo, isTrue);
      // La stessa esca nuova scritta due volte non si duplica
      m.aggiungiEscaNuova(const Esca(nome: 'streamer nero'), catalogo);
      expect(bozza().esche.map((e) => e.nome), ['Gomma verde 7 cm', 'Streamer nero']);

      m.alternaEsca(esistente);
      expect(bozza().esche.map((e) => e.nome), ['Streamer nero']);
    });

    test('cambiando la specie di una riga le sue caratteristiche si tolgono', () {
      final m = modulo();
      m.aggiungiCattura();
      final chiave = bozza().catture.single.chiave;
      m.impostaSpecie(chiave, 'Trota');
      m.impostaTotale(chiave, 4);
      m.impostaDettaglio(chiave, over30, 2);
      expect(bozza().catture.single.dettagli, {over30: 2});

      m.impostaSpecie(chiave, 'Temolo');
      expect(bozza().catture.single.dettagli, isEmpty);
      expect(bozza().catture.single.totale, 4);
    });

    test('specie scritte al momento: esistenti, nuove e scartate solo con conferma', () async {
      final m = modulo();
      final catalogo = await container.read(specieProvider.future);
      m.aggiungiCattura();
      m.aggiungiCattura();
      final prima = bozza().catture[0].chiave;
      final seconda = bozza().catture[1].chiave;

      // Corrisponde a una del catalogo: nessuna specie nuova
      expect(m.aggiungiSpecieNuova(prima, ' TROTA ', catalogo), 'Trota');
      expect(bozza().nuoveSpecie, isEmpty);

      // Una nuova, poi riscritta in un'altra riga: non si duplica
      expect(m.aggiungiSpecieNuova(prima, 'Salmerino', catalogo), 'Salmerino');
      expect(m.aggiungiSpecieNuova(seconda, ' salmerino', catalogo), 'Salmerino');
      expect(bozza().nuoveSpecie, ['Salmerino']);
      // Usata da due righe: cambiarne una non la scarta
      expect(m.specieScartata(prima, altra: 'Trota'), isNull);
      m.impostaSpecie(prima, 'Trota');
      expect(bozza().nuoveSpecie, ['Salmerino']);

      // Ora la usa solo una riga: cambiarla o toglierla la scarterebbe
      expect(m.specieScartata(seconda, altra: 'Temolo'), 'Salmerino');
      expect(m.specieScartata(seconda), 'Salmerino');
      expect(m.specieScartata(seconda, altra: 'Salmerino'), isNull);
      expect(m.specieScartata(prima), isNull);
      m.rimuoviCattura(seconda);
      expect(bozza().nuoveSpecie, isEmpty);

      // Nulla è entrato nel catalogo: la specie nasce solo salvando
      expect(
        (await container.read(catalogoRepositoryProvider).getSpecie()).map((s) => s.nome),
        containsAll(['Trota', 'Temolo']),
      );
      expect(await container.read(catalogoRepositoryProvider).getSpecie(), hasLength(2));
    });
  });

  group('Modulo pescata - Modifiche non salvate', () {
    test('appena aperta non è modificata; una riga di cattura vuota non conta', () {
      final m = modulo();
      expect(m.modificato, isFalse);

      m.aggiungiCattura();
      expect(m.modificato, isFalse);
      final chiave = bozza().catture.single.chiave;
      m.impostaTotale(chiave, 3);
      expect(m.modificato, isTrue);
      m.impostaTotale(chiave, 0);
      expect(m.modificato, isFalse);
      // Anche con la specie, senza catture la riga non si salva: non conta
      m.impostaSpecie(chiave, 'Trota');
      expect(m.modificato, isFalse);

      m.impostaFascia(FasciaOraria.alba);
      expect(m.modificato, isTrue);
    });

    test('il voto è facoltativo: si sceglie, si cambia, si toglie e si salva con la pescata', () {
      final m = modulo();
      expect(bozza().voto, isNull);
      m.impostaVoto(VotoPescata.bene);
      expect(bozza().voto, VotoPescata.bene);
      expect(m.modificato, isTrue);
      m.impostaVoto(VotoPescata.male);
      expect(bozza().voto, VotoPescata.male);
      // Toccando di nuovo il voto scelto lo si toglie: non è più una modifica
      m.impostaVoto(null);
      expect(bozza().voto, isNull);
      expect(m.modificato, isFalse);

      m
        ..impostaFascia(FasciaOraria.alba)
        ..impostaVoto(VotoPescata.normale);
      expect(bozza().inPescata().voto, VotoPescata.normale);
    });

    test('lo sforzo è facoltativo: si sceglie, si toglie e si salva con la pescata', () {
      final m = modulo();
      expect(bozza().sforzo, isNull);
      m.impostaSforzo(SforzoPescata.parte);
      expect(bozza().sforzo, SforzoPescata.parte);
      expect(m.modificato, isTrue);
      m.impostaSforzo(null);
      expect(bozza().sforzo, isNull);
      expect(m.modificato, isFalse);

      m
        ..impostaFascia(FasciaOraria.alba)
        ..impostaSforzo(SforzoPescata.poco);
      expect(bozza().inPescata().sforzo, SforzoPescata.poco);
    });

    test('lo spot scelto all\'apertura non è una modifica', () {
      final m = modulo()
        ..impostaSpot('Valbrina', 'Torrente')
        ..fissaComeIniziale();
      expect(m.modificato, isFalse);
      m.impostaSpot('Riva Bassa', 'Torrente');
      expect(m.modificato, isTrue);
    });
  });

  group('Modulo pescata - Foto', () {
    const prima = Foto(percorso: 'a.jpg', percorsoThumbnail: 'anteprime/a.jpg');
    const seconda = Foto(percorso: 'b.jpg', percorsoThumbnail: 'anteprime/b.jpg');

    test('aggiungere e togliere foto modifica il modulo', () {
      final m = modulo();
      m.aggiungiFoto(const [prima, seconda]);
      expect(bozza().foto, [prima, seconda]);
      expect(m.modificato, isTrue);

      m.togliFoto(prima);
      expect(bozza().foto, [seconda]);
      m.togliFoto(seconda);
      expect(bozza().foto, isEmpty);
      expect(m.modificato, isFalse);
    });

    test('l\'ordine delle foto si cambia, conta come modifica e si conserva salvando', () async {
      final m = modulo();
      m.impostaSpot('Valbrina', 'Torrente');
      m.impostaData(DateTime(2026, 2, 18));
      m.impostaFascia(FasciaOraria.alba);
      m.alternaSpecieCercata('Trota');
      m.aggiungiFoto(const [prima, seconda]);
      final firma = bozza().firma;

      m.riordinaFoto(const [seconda, prima]);
      expect(bozza().foto, [seconda, prima]);
      expect(bozza().firma, isNot(firma));

      final salvata = await m.salva();
      final completa = await container.read(pescateRepositoryProvider).getPescataCompleta(salvata.id!);
      expect(completa!.foto.map((f) => f.percorso), ['b.jpg', 'a.jpg']);
    });

    test('le foto si salvano con la pescata e si ritrovano riaprendola', () async {
      final m = modulo();
      m.impostaSpot('Valbrina', 'Torrente');
      m.impostaData(DateTime(2026, 2, 18));
      m.impostaFascia(FasciaOraria.alba);
      m.alternaSpecieCercata('Trota');
      m.aggiungiFoto(const [prima, seconda]);

      final salvata = await m.salva();
      final completa = await container.read(pescateRepositoryProvider).getPescataCompleta(salvata.id!);
      expect(completa!.foto.map((f) => f.percorso), ['a.jpg', 'b.jpg']);
      expect(completa.foto.map((f) => f.percorsoThumbnail), ['anteprime/a.jpg', 'anteprime/b.jpg']);

      // Riaprendo la pescata le foto sono nella bozza, e il modulo non è
      // modificato finché non se ne toglie una.
      final apertura = (pescata: completa, ambiente: 'Torrente');
      container.listen(moduloPescataProvider(apertura), (_, _) {});
      final riaperto = container.read(moduloPescataProvider(apertura).notifier);
      final fotoRiaperte = container.read(moduloPescataProvider(apertura)).foto;
      expect(fotoRiaperte, hasLength(2));
      expect(riaperto.modificato, isFalse);
      riaperto.togliFoto(fotoRiaperte.first);
      expect(container.read(moduloPescataProvider(apertura)).foto.map((f) => f.percorso), ['b.jpg']);
      expect(riaperto.modificato, isTrue);
    });
  });

  group('Modulo pescata - Catture da ricordare', () {
    test('si scelgono tra le specie catturate; aggiungerle e toglierle modifica il modulo', () {
      final m = modulo();
      expect(bozza().specieDisponibili(), isEmpty);
      m.aggiungiCattura();
      final riga = bozza().catture.single.chiave;
      m.impostaSpecie(riga, 'Trota');
      // Senza catture contate la specie non si può ancora scegliere
      expect(bozza().specieDisponibili(), isEmpty);
      m.impostaTotale(riga, 3);
      m.impostaDettaglio(riga, over30, 1);
      expect(bozza().specieDisponibili().single.nome, 'Trota');
      expect(bozza().specieDisponibili().single.caratteristiche.single.nome, 'Over 30');

      final firmaPrima = bozza().firma;
      m.aggiungiMemorabile(const CatturaMemorabile(specieNome: 'Trota'));
      expect(bozza().memorabili, hasLength(1));
      expect(bozza().firma, isNot(firmaPrima));

      m.sostituisciMemorabile(0, const CatturaMemorabile(specieNome: 'Trota', descrizione: 'In corrente'));
      expect(bozza().memorabili.single.descrizione, 'In corrente');
      m.togliMemorabile(0);
      expect(bozza().memorabili, isEmpty);
      expect(bozza().firma, firmaPrima);
    });

    test('si salvano con la pescata, anche con specie ed esca nuove, e si ritrovano riaprendola', () async {
      final m = modulo();
      m.impostaSpot('Valbrina', 'Torrente');
      m.impostaData(DateTime(2026, 2, 18));
      m.impostaFascia(FasciaOraria.alba);
      m.alternaSpecieCercata('Trota');
      final catalogoEsche = await container.read(escheProvider.future);
      final streamer = m.aggiungiEscaNuova(const Esca(nome: 'Streamer nero'), catalogoEsche);
      m.aggiungiCattura();
      m.aggiungiCattura();
      final righe = bozza().catture;
      m.impostaSpecie(righe[0].chiave, 'Trota');
      m.impostaTotale(righe[0].chiave, 4);
      m.impostaDettaglio(righe[0].chiave, over30, 1);
      // Specie scritta al momento: nasce salvando la pescata
      final salmerino = m.aggiungiSpecieNuova(righe[1].chiave, 'Salmerino', const []);
      m.impostaTotale(righe[1].chiave, 1);

      m.aggiungiMemorabile(CatturaMemorabile(
        specieNome: 'Trota',
        esca: streamer,
        caratteristiche: [over30],
        descrizione: 'Sotto il ponte',
        foto: const [Foto(percorso: 'trota.jpg', percorsoThumbnail: 'anteprime/trota.jpg')],
      ));
      m.aggiungiMemorabile(CatturaMemorabile(specieNome: salmerino));

      final salvata = await m.salva();
      final completa = await container.read(pescateRepositoryProvider).getPescataCompleta(salvata.id!);
      // Le catture contate restano 4 trote e 1 salmerino
      expect(completa!.riepiloghiSpecie.firstWhere((r) => r.specieNome == 'Trota').quantita, 4);
      final memorabili = completa.cattureMemorabili;
      expect(memorabili, hasLength(2));
      final trota = memorabili.firstWhere((c) => c.specieNome == 'Trota');
      expect(trota.descrizione, 'Sotto il ponte');
      expect(trota.caratteristiche.single.nome, 'Over 30');
      expect(trota.foto.single.percorso, 'trota.jpg');
      // L'esca è proprio quella nata con la pescata, non un doppione
      expect(trota.esca!.id, completa.esche.single.id);
      expect(memorabili.firstWhere((c) => c.specieNome != 'Trota').specieNome, 'Salmerino');

      // Riaprendo la pescata le catture memorabili sono nella bozza
      final apertura = (pescata: completa, ambiente: 'Torrente');
      container.listen(moduloPescataProvider(apertura), (_, _) {});
      final riaperto = container.read(moduloPescataProvider(apertura).notifier);
      expect(container.read(moduloPescataProvider(apertura)).memorabili, hasLength(2));
      expect(riaperto.modificato, isFalse);

      // Togliendone una e salvando, sparisce
      final memorabiliRiaperte = container.read(moduloPescataProvider(apertura)).memorabili;
      riaperto.togliMemorabile(memorabiliRiaperte.indexWhere((c) => c.specieNome == 'Salmerino'));
      expect(riaperto.modificato, isTrue);
      await riaperto.salva();
      final dopo = await container.read(pescateRepositoryProvider).getPescataCompleta(salvata.id!);
      expect(dopo!.cattureMemorabili.map((c) => c.specieNome), ['Trota']);
    });
  });

  group('Modulo pescata - Controlli delle catture da ricordare', () {
    /// Bozza con 2 trote (1 "Over 30") e l'esca del catalogo selezionata.
    Future<({int riga, Esca esca})> preparaTrote() async {
      final m = modulo();
      m.impostaSpot('Valbrina', 'Torrente');
      m.impostaFascia(FasciaOraria.alba);
      m.alternaSpecieCercata('Trota');
      final esca = (await container.read(escheProvider.future)).single;
      m.alternaEsca(esca);
      // La riga della trota c'è già: è comparsa scegliendola tra le cercate
      final riga = bozza().catture.single.chiave;
      m.impostaSpecie(riga, 'Trota');
      m.impostaTotale(riga, 2);
      m.impostaDettaglio(riga, over30, 1);
      return (riga: riga, esca: esca);
    }

    test('specie e caratteristiche già usate da altre memorabili non si propongono più', () async {
      await preparaTrote();
      final m = modulo();
      m.aggiungiMemorabile(CatturaMemorabile(specieNome: 'Trota', caratteristiche: [over30]));
      // Resta una trota, ma senza "Over 30" (contata una volta, già usata)
      expect(bozza().specieDisponibili().single.caratteristiche, isEmpty);
      // Modificando quella memorabile, la sua caratteristica resta disponibile
      expect(bozza().specieDisponibili(escludi: 0).single.caratteristiche.single.nome, 'Over 30');

      m.aggiungiMemorabile(const CatturaMemorabile(specieNome: 'Trota'));
      // 2 trote e 2 memorabili: non se ne aggiungono altre
      expect(bozza().specieDisponibili(), isEmpty);
      expect(bozza().specieDisponibili(escludi: 1).single.nome, 'Trota');
      expect(bozza().errori(oggi: oggi), isEmpty);
    });

    test('cambiando le catture dopo le memorabili, il salvataggio dice cosa sistemare', () async {
      final preparata = await preparaTrote();
      final m = modulo();
      m.aggiungiMemorabile(CatturaMemorabile(specieNome: 'Trota', esca: preparata.esca, caratteristiche: [over30]));
      m.aggiungiMemorabile(const CatturaMemorabile(specieNome: 'Trota'));
      expect(bozza().errori(oggi: oggi), isEmpty);

      m.impostaTotale(preparata.riga, 1);
      m.impostaDettaglio(preparata.riga, over30, 0);
      expect(bozza().errori(oggi: oggi), [
        'Le catture da ricordare di Trota (2) sono più delle catture di Trota (1).',
        '"Over 30" (Trota): 1 cattura da ricordare ma 0 nelle catture.',
      ]);
      await expectLater(m.salva(), throwsA(isA<BozzaNonValida>()));

      // Gli stessi problemi si vedono subito nella sezione delle memorabili
      expect(bozza().erroriMemorabili, hasLength(2));
      expect(bozza().erroreDettaglio(preparata.riga, over30), isNull);
    });

    test('togliendo la riga o cambiandone la specie, le memorabili di quella specie si tolgono', () async {
      final preparata = await preparaTrote();
      final m = modulo();
      m.aggiungiMemorabile(const CatturaMemorabile(specieNome: 'Trota'));
      expect(bozza().memorabiliSenzaRiga(preparata.riga), 1);

      // Con un'altra riga di trote la memorabile non resterebbe senza riga
      m.aggiungiCattura();
      final seconda = bozza().catture.last.chiave;
      m.impostaSpecie(seconda, 'Trota');
      expect(bozza().memorabiliSenzaRiga(preparata.riga), 0);
      expect(bozza().erroreSpecie(seconda), 'C\'è già una riga con Trota');
      m.rimuoviCattura(seconda);

      // Cambiando specie la memorabile di trota si toglie
      m.impostaSpecie(preparata.riga, 'Temolo');
      expect(bozza().memorabili, isEmpty);

      // E togliendo la riga lo stesso
      m.impostaSpecie(preparata.riga, 'Trota');
      m.impostaTotale(preparata.riga, 2);
      m.aggiungiMemorabile(const CatturaMemorabile(specieNome: 'Trota'));
      m.rimuoviCattura(preparata.riga);
      expect(bozza().memorabili, isEmpty);
      expect(bozza().errori(oggi: oggi), isEmpty);
    });

    test('errori da mostrare subito sotto i campi', () async {
      final preparata = await preparaTrote();
      final m = modulo();
      expect(bozza().erroreTempAcqua, isNull);
      m.impostaTempAcqua('50');
      expect(bozza().erroreTempAcqua, 'La temperatura dell\'acqua deve essere tra 0 e 35 °C.');
      m.impostaTempAcqua('');
      expect(bozza().erroreTempAcqua, isNull);

      m.impostaDettaglio(preparata.riga, over30, 3);
      expect(bozza().erroreDettaglio(preparata.riga, over30), 'Più del totale (2)');
      expect(bozza().errori(oggi: oggi), ['"Over 30" (Trota): 3 è più del totale (2).']);
    });
  });

  group('Modulo pescata - Esca delle catture da ricordare', () {
    test('togliendo un\'esca dalla pescata si toglie anche dalle memorabili che la usavano', () async {
      final m = modulo();
      final catalogo = await container.read(escheProvider.future);
      final nuova = m.aggiungiEscaNuova(const Esca(nome: 'Streamer nero'), catalogo);
      m.aggiungiCattura();
      final riga = bozza().catture.single.chiave;
      m.impostaSpecie(riga, 'Trota');
      m.impostaTotale(riga, 2);
      m.aggiungiMemorabile(CatturaMemorabile(specieNome: 'Trota', esca: nuova, descrizione: 'Al tramonto'));
      m.aggiungiMemorabile(const CatturaMemorabile(specieNome: 'Trota'));
      expect(bozza().memorabiliConEsca(nuova), 1);

      // Scartata l'esca nuova, la memorabile resta, senza esca
      m.alternaEsca(nuova);
      expect(bozza().esche, isEmpty);
      expect(bozza().memorabili.map((c) => c.esca), [null, null]);
      expect(bozza().memorabili.first.descrizione, 'Al tramonto');
      expect(bozza().memorabiliConEsca(nuova), 0);
    });
  });

  group('Modulo pescata - Specie cercate', () {
    /// Storico di fantasia, tutto nella categoria "Valle":
    ///   Valbrina   2026-02-10  cercata Trota
    ///   Riva Bassa 2026-02-12  cercate Trota e Temolo
    ///   Valbrina   2026-02-15  cercato Temolo
    /// e uno spot "Scoglio" in un'altra categoria, mai pescato.
    Future<void> preparaStorico() async {
      final territorio = container.read(territorioRepositoryProvider);
      await territorio.inserisciCategoria(const Categoria(nome: 'Costa'));
      await territorio.salvaSpotConCoordinate(const Spot(nome: 'Scoglio', ambiente: 'Mare', categoriaNome: 'Costa'));
      final pescate = container.read(pescateRepositoryProvider);
      for (final (spot, giorno, cercate) in [
        ('Valbrina', 10, ['Trota']),
        ('Riva Bassa', 12, ['Trota', 'Temolo']),
        ('Valbrina', 15, ['Temolo']),
      ]) {
        await pescate.salvaPescata(Pescata(
          data: DateTime(2026, 2, giorno),
          fasciaOraria: FasciaOraria.alba,
          spotNome: spot,
          specieCercate: cercate,
        ));
      }
    }

    test('la proposta viene dall\'ultima pescata nello spot, poi nella categoria, fino alla data', () async {
      await preparaStorico();
      final m = modulo();
      expect(await m.specieCercateProposte(), isEmpty, reason: 'senza spot nessuna proposta');

      m.impostaSpot('Valbrina', 'Torrente');
      expect(await m.specieCercateProposte(), ['Temolo']);
      // Registrando una pescata vecchia conta l'ultima fino a quel giorno
      m.impostaData(DateTime(2026, 2, 12));
      expect(await m.specieCercateProposte(), ['Trota']);

      // Spot mai pescato: l'ultima pescata della stessa categoria
      m.impostaSpot('Lago Smeraldo', 'Lago');
      expect(await m.specieCercateProposte(), ['Temolo', 'Trota']);
      m.impostaData(DateTime(2026, 2, 20));
      expect(await m.specieCercateProposte(), ['Temolo']);

      // Spot mai pescato in una categoria senza pescate: nessuna proposta
      m.impostaSpot('Scoglio', 'Mare');
      expect(await m.specieCercateProposte(), isEmpty);
    });

    test('la proposta mette una riga per ogni specie cercata; le righe senza catture non si salvano', () async {
      final m = modulo();
      m.impostaSpot('Valbrina', 'Torrente');
      m.impostaData(DateTime(2026, 2, 18));
      m.impostaFascia(FasciaOraria.alba);
      m.usaSpecieCercateProposte(const ['Trota', 'Temolo']);
      expect(bozza().catture.map((c) => c.specieNome), ['Trota', 'Temolo']);
      expect(bozza().catture.every((c) => c.vuota), isTrue);

      // Un'altra proposta: la riga vuota del temolo se ne va...
      m.impostaTotale(bozza().catture.first.chiave, 2);
      m.usaSpecieCercateProposte(const ['Trota']);
      expect(bozza().catture.map((c) => c.specieNome), ['Trota']);
      // ...mentre la trota, con le sue catture, resta anche se non è più cercata
      m.usaSpecieCercateProposte(const ['Temolo']);
      expect(bozza().catture.map((c) => (c.specieNome, c.totale)), [('Trota', 2), ('Temolo', 0)]);

      // Il temolo senza totale non blocca il salvataggio: niente temoli presi
      expect(bozza().errori(oggi: oggi), isEmpty);
      final salvata = await m.salva();
      final completa = await container.read(pescateRepositoryProvider).getPescataCompleta(salvata.id!);
      expect(completa!.riepiloghiSpecie.map((r) => r.specieNome), ['Trota']);
      expect(completa.specieCercate, ['Temolo']);

      // Riaprendola il temolo cercato torna come riga vuota, senza contare come modifica
      final apertura = (pescata: completa, ambiente: 'Torrente');
      container.listen(moduloPescataProvider(apertura), (_, _) {});
      final riaperto = container.read(moduloPescataProvider(apertura).notifier);
      expect(
        container.read(moduloPescataProvider(apertura)).catture.map((c) => (c.specieNome, c.totale)),
        [('Trota', 2), ('Temolo', 0)],
      );
      expect(riaperto.modificato, isFalse);
    });

    test('scelte a mano o proposte; almeno una per salvare; specie nuove come nelle catture', () async {
      final m = modulo();
      m.impostaSpot('Valbrina', 'Torrente');
      m.impostaFascia(FasciaOraria.alba);
      expect(bozza().errori(oggi: oggi), ['Indica almeno una specie cercata.']);

      m.usaSpecieCercateProposte(const ['Trota']);
      expect(m.specieCercateAMano, isFalse);
      expect(bozza().errori(oggi: oggi), isEmpty);

      m.alternaSpecieCercata('Temolo');
      expect(m.specieCercateAMano, isTrue);
      expect(bozza().specieCercate, ['Trota', 'Temolo']);
      // Togliere non dipende da maiuscole e spazi
      m.alternaSpecieCercata(' trota');
      expect(bozza().specieCercate, ['Temolo']);

      // Una specie scritta al momento: una del catalogo si riconosce, una
      // nuova nasce salvando la pescata
      final catalogo = await container.read(specieProvider.future);
      expect(m.aggiungiSpecieCercataNuova(' TEMOLO ', catalogo), 'Temolo');
      expect(bozza().specieCercate, ['Temolo']);
      expect(m.aggiungiSpecieCercataNuova(' Salmerino ', catalogo), 'Salmerino');
      expect(bozza().specieCercate, ['Temolo', 'Salmerino']);
      // Ogni specie cercata ha la sua riga; la trota, tolta e ancora vuota, non più
      expect(bozza().catture.map((c) => c.specieNome), ['Temolo', 'Salmerino']);
      expect(bozza().nuoveSpecie, ['Salmerino']);
      // Riscritta nella sua riga con un'altra grafia, resta la stessa specie
      final salmerino = bozza().catture.last.chiave;
      expect(m.aggiungiSpecieNuova(salmerino, 'salmerino', catalogo), 'Salmerino');
      m.impostaTotale(salmerino, 1);

      final salvata = await m.salva();
      final completa = await container.read(pescateRepositoryProvider).getPescataCompleta(salvata.id!);
      expect(completa!.specieCercate, ['Salmerino', 'Temolo']);
      expect((await container.read(catalogoRepositoryProvider).getSpecie()).map((s) => s.nome), contains('Salmerino'));
      // Una specie solo cercata conta come usata: nel catalogo si nasconde, non si elimina
      expect((await container.read(catalogoRepositoryProvider).pescatePerSpecie())['Temolo'], 1);
    });

    test('riaprendo una pescata le specie cercate ci sono e la proposta non viene da lei stessa', () async {
      await preparaStorico();
      final pescate = container.read(pescateRepositoryProvider);
      final ultima = (await pescate.getPescate(spotNome: 'Valbrina')).first;
      final completa = (await pescate.getPescataCompleta(ultima.id!))!;
      expect(completa.specieCercate, ['Temolo']);

      final apertura = (pescata: completa, ambiente: 'Torrente');
      container.listen(moduloPescataProvider(apertura), (_, _) {});
      final riaperto = container.read(moduloPescataProvider(apertura).notifier);
      expect(container.read(moduloPescataProvider(apertura)).specieCercate, ['Temolo']);
      expect(riaperto.modificato, isFalse);
      expect(await riaperto.specieCercateProposte(), ['Trota']);

      riaperto.alternaSpecieCercata('Trota');
      expect(riaperto.modificato, isTrue);
      await riaperto.salva();
      expect((await pescate.getPescataCompleta(ultima.id!))!.specieCercate, ['Temolo', 'Trota']);
    });
  });

  group('Modulo pescata - Salvataggio', () {
    test('salva la pescata completa e aggiorna spot, pescate ed esche', () async {
      container.listen(elencoSpotProvider, (_, _) {});
      container.listen(elencoPescateProvider, (_, _) {});
      expect((await container.read(elencoSpotProvider.future)).every((s) => !s.battuto), isTrue);

      final m = modulo();
      m.impostaSpot('Valbrina', 'Torrente');
      m.impostaData(DateTime(2026, 2, 18));
      m.impostaFascia(FasciaOraria.mattina);
      m.alternaSpecieCercata('Trota');
      m.alternaSpecieCercata('Temolo');
      final livello = (await container.read(condizioniPerFormProvider((ambiente: 'Torrente', pescataId: null)).future))
          .firstWhere((c) => c.nome == 'Livello');
      m.impostaValore(livello, livello.valori.firstWhere((v) => v.nome == 'Normale'));
      m.impostaTempAcqua('7');
      final catalogo = await container.read(escheProvider.future);
      m.aggiungiEscaNuova(const Esca(nome: 'Gomma verde 7 cm'), catalogo);
      // Esca nuova scritta con il modulo completo: descrizione compresa
      m.aggiungiEscaNuova(const Esca(nome: 'Streamer nero', descrizione: 'Coda di marabù'), catalogo);
      m.aggiungiCattura();
      m.aggiungiCattura();
      final righe = bozza().catture;
      m.impostaSpecie(righe[0].chiave, 'Trota');
      m.impostaTotale(righe[0].chiave, 7);
      m.impostaDettaglio(righe[0].chiave, over30, 5);
      m.impostaSpecie(righe[1].chiave, 'Temolo');
      m.impostaTotale(righe[1].chiave, 2);
      m.impostaNote('  Acqua bella dopo la pioggia  ');

      final salvata = await m.salva();
      expect(salvata.id, isNotNull);

      final completa = await container.read(pescateRepositoryProvider).getPescataCompleta(salvata.id!);
      expect(completa!.spotNome, 'Valbrina');
      expect(completa.data, DateTime(2026, 2, 18));
      expect(completa.fasciaOraria, FasciaOraria.mattina);
      expect(completa.tempAcqua, 7);
      expect(completa.note, 'Acqua bella dopo la pioggia');
      expect(completa.valoriCondizioni.single.nome, 'Normale');
      expect(completa.esche.map((e) => e.nome), containsAll(['Gomma verde 7 cm', 'Streamer nero']));
      // L'esca nuova entra nel catalogo con la sua descrizione
      expect(completa.esche.singleWhere((e) => e.nome == 'Streamer nero').descrizione, 'Coda di marabù');
      final trota = completa.riepiloghiSpecie.firstWhere((r) => r.specieNome == 'Trota');
      expect(trota.quantita, 7);
      expect(trota.dettagli.single.quantita, 5);
      expect(completa.riepiloghiSpecie.firstWhere((r) => r.specieNome == 'Temolo').dettagli, isEmpty);
      expect(completa.specieCercate, ['Temolo', 'Trota']);

      // Gli altri dati dell'app sono già aggiornati
      expect(container.read(elencoPescateProvider).requireValue, hasLength(1));
      final spot = await container.read(elencoSpotProvider.future);
      expect(spot.firstWhere((s) => s.nome == 'Valbrina').battuto, isTrue);
      expect(
        (await container.read(escheProvider.future)).map((e) => e.nome),
        ['Gomma verde 7 cm', 'Streamer nero'],
      );
    });

    test('una specie nuova entra nel catalogo solo salvando la pescata', () async {
      container.listen(specieProvider, (_, _) {});
      final m = modulo();
      m.impostaSpot('Valbrina', 'Torrente');
      m.impostaData(DateTime(2026, 2, 18));
      m.impostaFascia(FasciaOraria.alba);
      m.alternaSpecieCercata('Trota');
      m.aggiungiCattura();
      final chiave = bozza().catture.last.chiave;
      m.aggiungiSpecieNuova(chiave, '  Salmerino ', await container.read(specieProvider.future));
      m.impostaTotale(chiave, 1);
      expect(await container.read(catalogoRepositoryProvider).getSpecie(), hasLength(2));

      final salvata = await m.salva();
      final completa = await container.read(pescateRepositoryProvider).getPescataCompleta(salvata.id!);
      expect(completa!.riepiloghiSpecie.single.specieNome, 'Salmerino');
      // Il provider delle specie è già aggiornato
      expect(
        (await container.read(specieProvider.future)).map((s) => s.nome),
        containsAll(['Trota', 'Temolo', 'Salmerino']),
      );
    });
  });
}
