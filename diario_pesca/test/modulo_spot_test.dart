import 'package:diario_pesca/data/database_helper.dart';
import 'package:diario_pesca/models/enums.dart';
import 'package:diario_pesca/models/pescate/pescata.dart';
import 'package:diario_pesca/models/territorio/altitudine_spot.dart';
import 'package:diario_pesca/models/territorio/categoria.dart';
import 'package:diario_pesca/models/territorio/coordinata.dart';
import 'package:diario_pesca/models/territorio/spot.dart';
import 'package:diario_pesca/services/altitudine_service.dart';
import 'package:diario_pesca/ui/state/dipendenze.dart';
import 'package:diario_pesca/ui/state/modulo_spot_state.dart';
import 'package:diario_pesca/ui/state/spot_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'supporto/condizioni_di_prova.dart';

/// Modello del terreno finto: 950 m ovunque; conta le richieste.
class _FonteFinta implements FonteAltitudine {
  var richieste = 0;

  @override
  String get nome => 'finta';

  @override
  Future<List<double?>> quote(List<Punto> punti) async {
    richieste++;
    return [for (final _ in punti) 950.0];
  }

  @override
  void chiudi() {}
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late DatabaseHelper dbHelper;
  late ProviderContainer container;
  late _FonteFinta fonte;

  setUp(() async {
    dbHelper = DatabaseHelper.inMemory();
    await aggiungiCondizioniDiProva(dbHelper);
    fonte = _FonteFinta();
    container = ProviderContainer.test(
      overrides: [
        databaseHelperProvider.overrideWith((ref) => dbHelper),
        altitudineServiceProvider.overrideWith(
          (ref) => AltitudineService(territorio: ref.watch(territorioRepositoryProvider), fonti: [fonte]),
        ),
      ],
      retry: (tentativo, errore) => null,
    );
    final territorio = container.read(territorioRepositoryProvider);
    await territorio.inserisciCategoria(const Categoria(nome: 'Borgo di Cima'));
    await territorio.salvaSpotConCoordinate(
      const Spot(
        nome: 'Valbrina',
        ambiente: 'Torrente',
        categoriaNome: 'Borgo di Cima',
        coordinate: [Coordinata(ordine: 0, latitudine: 44.2612, longitudine: 8.1401)],
      ),
    );
    // L'elenco si apre dopo aver preparato i dati, che sono stati scritti
    // direttamente con il repository e non attraverso i provider.
    container.listen(elencoSpotProvider, (_, _) {});
  });

  tearDown(() async {
    await dbHelper.close();
  });

  /// Apre il modulo (come la schermata) per uno spot nuovo o da modificare.
  ModuloSpotNotifier apri([Spot? spot]) {
    container.listen(moduloSpotProvider(spot), (_, _) {});
    return container.read(moduloSpotProvider(spot).notifier);
  }

  BozzaSpot bozza([Spot? spot]) => container.read(moduloSpotProvider(spot));

  group('Modulo spot - Lettura dei punti', () {
    test('leggiCoordinata riconosce i formati copiati da Google Maps', () {
      (double, double)? lettura(String testo) {
        final c = leggiCoordinata(testo);
        return c == null ? null : (c.latitudine, c.longitudine);
      }

      expect(lettura('44.2612, 8.1401'), (44.2612, 8.1401));
      expect(lettura('  44.2612 8.1401 '), (44.2612, 8.1401));
      expect(lettura('44,2612; 8,1401'), (44.2612, 8.1401));
      expect(lettura('44,2612, 8,1401'), (44.2612, 8.1401));
      expect(
        lettura('https://www.google.com/maps/place/x/@44.1231234,8.7651234,732m/data=!3m1!1e3!4m4!3m3!8m2!3d44.123456!4d8.765432'),
        (44.123456, 8.765432),
      );
      expect(lettura('https://www.google.com/maps/@44.5551234,8.4441234,17z'), (44.5551234, 8.4441234));
      final gms = leggiCoordinata('44°07\'24.4"N 8°45\'55.6"E')!;
      expect(gms.latitudine, closeTo(44.12344, 0.00001));
      expect(gms.longitudine, closeTo(8.76544, 0.00001));

      expect(lettura('ciao'), isNull);
      expect(lettura('44.26'), isNull);
      expect(lettura('95.1, 8.1'), isNull);
      expect(lettura('https://maps.app.goo.gl/AbCdEfGh1234567'), isNull);
    });
  });

  group('Modulo spot - Compilazione', () {
    test('segnala nome mancante o già usato, categoria, ambiente, voto e lunghezza', () async {
      final m = apri();
      final nomi = (await container.read(elencoSpotProvider.future)).map((s) => s.nome);
      expect(bozza().errori(nomi), [
        'Scrivi il nome dello spot.',
        'Scegli la categoria.',
        'Scegli l\'ambiente.',
        'Disegna il tratto o inserisci almeno un punto.',
      ]);

      m.impostaNome(' valbrina ');
      m.impostaCategoria('Borgo di Cima');
      m.impostaAmbiente('Torrente');
      m.impostaVoto('11');
      m.impostaLunghezza('-3');
      expect(bozza().errori(nomi), [
        'Esiste già uno spot chiamato "valbrina".',
        'Disegna il tratto o inserisci almeno un punto.',
        'Il voto deve essere un numero tra 0 e 10.',
        'La lunghezza deve essere un numero di metri maggiore di 0.',
      ]);
      // Gli stessi errori si vedono subito sotto i campi
      expect(bozza().erroreNome(nomi), 'Esiste già uno spot chiamato "valbrina"');
      expect(bozza().erroreVoto, 'Il voto deve essere un numero tra 0 e 10');
      expect(bozza().erroreLunghezza, 'La lunghezza deve essere un numero di metri maggiore di 0');
      await expectLater(m.salva(), throwsA(isA<BozzaNonValida>()));

      m.impostaNome('Valbrina alta');
      m.impostaVoto('7,5');
      m.impostaLunghezza('800');
      // Basta un punto (es. una pozza)
      m.aggiungiPunto('44.2612, 8.1401');
      expect(bozza().errori(nomi), isEmpty);
      expect(bozza().inSpot().voto, 7.5);
      expect(bozza().inSpot().lunghezzaMetri, 800);
    });

    test('i punti si aggiungono, spostano e tolgono; con due punti la lunghezza si calcola', () {
      final m = apri();
      m.impostaLunghezza('500');
      expect(m.aggiungiPunto('non è un punto'), isFalse);
      expect(m.aggiungiPunto('44.2612, 8.1401'), isTrue);
      expect(m.aggiungiPunto('44.2650, 8.1450'), isTrue);
      expect(m.aggiungiPunto('44.2700, 8.1500'), isTrue);

      m.spostaPunto(2, -1);
      expect(bozza().coordinate.map((c) => c.latitudine), [44.2612, 44.2700, 44.2650]);
      m.rimuoviPunto(0);
      expect(bozza().coordinate.map((c) => c.latitudine), [44.2700, 44.2650]);

      // Con due punti conta la lunghezza calcolata, non quella scritta
      expect(bozza().lunghezzaCalcolata, greaterThan(0));
      m.impostaNome('Prova');
      m.impostaCategoria('Borgo di Cima');
      m.impostaAmbiente('Torrente');
      final spot = bozza().inSpot();
      expect(spot.lunghezzaMetri, isNull);
      expect(spot.coordinate.map((c) => c.ordine), [0, 1]);
    });

    test('la difficoltà si sceglie e si toglie toccandola di nuovo', () {
      final m = apri();
      m.impostaDifficolta(Difficolta.alta);
      expect(bozza().difficolta, Difficolta.alta);
      m.impostaDifficolta(Difficolta.alta);
      expect(bozza().difficolta, isNull);
    });
  });

  group('Modulo spot - Modifiche non salvate', () {
    test('appena aperto non è modificato; un testo scritto e poi tolto non conta', () {
      final m = apri();
      expect(m.modificato, isFalse);
      m.impostaNote('acqua bassa');
      expect(m.modificato, isTrue);
      m.impostaNote('');
      expect(m.modificato, isFalse);
    });

    test('modificando uno spot esistente conta anche il tratto', () async {
      final spot = (await container.read(elencoSpotProvider.future)).single;
      final m = apri(spot);
      expect(m.modificato, isFalse);

      m.impostaPunti([
        ...bozza(spot).coordinate,
        const Coordinata(ordine: 1, latitudine: 44.2620, longitudine: 8.1410),
      ]);
      expect(m.modificato, isTrue);
      m.rimuoviPunto(bozza(spot).coordinate.length - 1);
      expect(m.modificato, isFalse);

      m.impostaDifficolta(Difficolta.alta);
      expect(m.modificato, isTrue);
    });
  });

  group('Modulo spot - Salvataggio', () {
    test('uno spot nuovo con una categoria nuova si salva con i suoi punti', () async {
      container.listen(categorieProvider, (_, _) {});
      final catalogo = await container.read(categorieProvider.future);

      final m = apri();
      m.impostaNome('Abetina');
      final categoria = m.aggiungiCategoriaNuova('  Val Sorbina ', catalogo);
      expect(categoria, 'Val Sorbina');
      expect(bozza().categoriaNome, 'Val Sorbina');
      expect(bozza().nuovaCategoria, 'Val Sorbina');
      // La categoria nasce solo salvando lo spot
      expect(
        (await container.read(territorioRepositoryProvider).getCategorie()).map((c) => c.nome),
        ['Borgo di Cima'],
      );
      m.impostaAmbiente('Torrente');
      m.impostaAccessibile(false);
      m.impostaNote('  Bella pozza sotto il ponte ');
      m.aggiungiPunto('44.5551, 8.4441');
      m.aggiungiPunto('44.5562, 8.4452');
      final salvato = await m.salva();
      expect(salvato.nome, 'Abetina');

      expect(
        (await container.read(elencoSpotProvider.future)).map((s) => s.nome),
        ['Abetina', 'Valbrina'],
      );
      final dettaglio = await container.read(dettaglioSpotProvider('Abetina').future);
      expect(dettaglio!.coordinate, hasLength(2));
      expect(dettaglio.lunghezzaMetri, greaterThan(0));
      expect(dettaglio.accessibilita, Accessibilita.inaccessibile);
      expect(dettaglio.note, 'Bella pozza sotto il ponte');
      expect(dettaglio.categoriaNome, 'Val Sorbina');
      // Dopo il salvataggio la categoria è nel catalogo (e nel provider)
      expect(
        (await container.read(categorieProvider.future)).map((c) => c.nome),
        containsAll(['Borgo di Cima', 'Val Sorbina']),
      );
    });

    test('una categoria scritta al momento: esistente, scartata o abbandonata', () async {
      final catalogo = await container.read(territorioRepositoryProvider).getCategorie();
      final m = apri();

      // Corrisponde a una esistente (maiuscole e spazi non contano): nessuna nuova
      expect(m.aggiungiCategoriaNuova(' borgo DI cima', catalogo), 'Borgo di Cima');
      expect(bozza().nuovaCategoria, isNull);
      expect(m.categoriaScartata('Borgo di Cima'), isNull);

      // Una nuova: sceglierne un'altra la scarterebbe, quindi va confermato
      m.aggiungiCategoriaNuova('Val Sorbina', catalogo);
      expect(m.categoriaScartata('Val Sorbina'), isNull);
      expect(m.categoriaScartata('Borgo di Cima'), 'Val Sorbina');
      m.impostaCategoria('Borgo di Cima');
      expect(bozza().nuovaCategoria, isNull);
      expect(bozza().categoriaNome, 'Borgo di Cima');

      // Un modulo abbandonato non lascia nulla nel catalogo
      m.aggiungiCategoriaNuova('Val Torba', catalogo);
      container.invalidate(moduloSpotProvider(null));
      expect(
        (await container.read(territorioRepositoryProvider).getCategorie()).map((c) => c.nome),
        ['Borgo di Cima'],
      );
    });

    test('rinominare e cambiare ambiente: le condizioni usate si possono collegare', () async {
      // Una pescata a Valbrina con Livello = Morbida
      final catalogo = container.read(catalogoRepositoryProvider);
      final livello = (await catalogo.getCondizioni(ambienteNome: 'Torrente'))
          .firstWhere((c) => c.nome == 'Livello');
      await container.read(pescateRepositoryProvider).salvaPescata(
            Pescata(
              data: DateTime(2026, 3, 1),
              fasciaOraria: FasciaOraria.alba,
              spotNome: 'Valbrina',
              valoriCondizioni: [livello.valori.firstWhere((v) => v.nome == 'Morbida')],
            ),
          );

      final spot = await container.read(dettaglioSpotProvider('Valbrina').future);
      final m = apri(spot);
      expect(bozza(spot).nome, 'Valbrina');
      expect(await m.condizioniDaCollegare(), isEmpty);

      m.impostaNome('Valbrina alta');
      m.impostaAmbiente('Lago');
      final daCollegare = await m.condizioniDaCollegare();
      // Il meteo è già previsto per il lago: manca solo il livello
      expect(daCollegare.map((c) => c.nome), ['Livello']);

      await m.salva(collega: daCollegare);

      final delLago = await catalogo.getCondizioni(ambienteNome: 'Lago');
      expect(delLago.map((c) => c.nome), containsAll(['Livello', 'Meteo']));
      final pescate = await container.read(pescateRepositoryProvider).getPescate();
      expect(pescate.single.spotNome, 'Valbrina alta');
      final rinominato = await container.read(dettaglioSpotProvider('Valbrina alta').future);
      expect(rinominato!.ambiente, 'Lago');
      expect(rinominato.coordinate.single.latitudine, 44.2612);
      expect(rinominato.battuto, isTrue);
    });

    test('eliminare uno spot lo toglie dall\'elenco e lascia le pescate senza spot', () async {
      await container.read(pescateRepositoryProvider).salvaPescata(
            Pescata(data: DateTime(2026, 3, 1), fasciaOraria: FasciaOraria.alba, spotNome: 'Valbrina'),
          );
      final spot = await container.read(dettaglioSpotProvider('Valbrina').future);
      await apri(spot).elimina();

      expect(await container.read(elencoSpotProvider.future), isEmpty);
      final pescate = await container.read(pescateRepositoryProvider).getPescate();
      expect(pescate.single.spotNome, isNull);
    });
  });

  group('Modulo spot - Altitudine', () {
    test('si calcola appena ci sono i punti e si salva con lo spot nuovo', () async {
      final modulo = apri();
      modulo
        ..impostaNome('Rio Alto')
        ..impostaCategoria('Borgo di Cima')
        ..impostaAmbiente('Torrente')
        ..impostaPunti(const [
          Coordinata(ordine: 0, latitudine: 44.30, longitudine: 8.20),
          Coordinata(ordine: 1, latitudine: 44.301, longitudine: 8.20),
        ]);
      final provider = altitudineTrattoProvider(bozza().chiavePunti);
      container.listen(provider, (_, _) {});
      expect(await container.read(provider.future), const AltitudineSpot(altitudine: 950, minima: 950, massima: 950));
      expect(modulo.puntiInvariati, isFalse);

      await modulo.salva();
      final territorio = container.read(territorioRepositoryProvider);
      expect((await territorio.getAltitudine('Rio Alto'))!.altitudine, 950);
      // Già salvata: aprendo la scheda non si chiede più niente
      await container.read(altitudineServiceProvider).altitudineDi('Rio Alto');
      expect(fonte.richieste, 1);
    });

    test('modificando uno spot senza cambiarne i punti si tiene quella salvata', () async {
      final territorio = container.read(territorioRepositoryProvider);
      const salvata = AltitudineSpot(altitudine: 400, minima: 380, massima: 420);
      await territorio.salvaAltitudine('Valbrina', salvata);
      final spot = (await territorio.getSpotConCoordinate('Valbrina'))!;
      final modulo = apri(spot);
      modulo.impostaNote('Acqua bassa');
      expect(modulo.puntiInvariati, isTrue);
      await modulo.salva();
      expect(await territorio.getAltitudine('Valbrina'), salvata);
      expect(fonte.richieste, 0);
    });

    test('cambiando i punti di uno spot vale l\'altitudine dei punti nuovi', () async {
      final territorio = container.read(territorioRepositoryProvider);
      await territorio.salvaAltitudine('Valbrina', const AltitudineSpot(altitudine: 400, minima: 400, massima: 400));
      final modulo = apri((await territorio.getSpotConCoordinate('Valbrina'))!);
      modulo.aggiungiPunto('44.2620, 8.1401');
      expect(modulo.puntiInvariati, isFalse);
      final provider = altitudineTrattoProvider(bozza(modulo.spotIniziale).chiavePunti);
      container.listen(provider, (_, _) {});
      await container.read(provider.future);
      await modulo.salva();
      expect((await territorio.getAltitudine('Valbrina'))!.altitudine, 950);
    });
  });
}
