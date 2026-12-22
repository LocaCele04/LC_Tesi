import 'dart:async';
import 'dart:io';

import 'package:diario_pesca/models/enums.dart';
import 'package:diario_pesca/models/pescate/pescata.dart';
import 'package:diario_pesca/models/territorio/altitudine_spot.dart';
import 'package:diario_pesca/models/territorio/coordinata.dart';
import 'package:diario_pesca/models/territorio/spot.dart';
import 'package:diario_pesca/ui/screens/scheda_pescata_screen.dart';
import 'package:diario_pesca/ui/mappa/mappa_del_tratto.dart';
import 'package:diario_pesca/ui/screens/cataloghi/territorio_cataloghi_screen.dart';
import 'package:diario_pesca/ui/screens/scheda_spot_screen.dart';
import 'package:diario_pesca/ui/state/mappa_state.dart';
import 'package:diario_pesca/ui/state/pescate_state.dart';
import 'package:diario_pesca/ui/state/scheda_spot_state.dart';
import 'package:diario_pesca/ui/state/spot_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Elenco finto degli spot: niente database.
class _SpotFinti extends ElencoSpotNotifier {
  @override
  Future<List<Spot>> build() async => const [_valbrina];
}

/// Elenco finto delle pescate: niente database.
class _PescateFinte extends ElencoPescateNotifier {
  _PescateFinte(this.pescate);

  final List<Pescata> pescate;

  @override
  Future<List<Pescata>> build() async => pescate;
}

// Dati di fantasia. Ordine del database: data dalla più recente.
final _pescate = [
  Pescata(id: 4, data: DateTime(2026, 11, 14), fasciaOraria: FasciaOraria.sera, spotNome: 'Valbrina'),
  Pescata(id: 3, data: DateTime(2026, 11, 14), fasciaOraria: FasciaOraria.alba, spotNome: 'Valbrina'),
  Pescata(id: 2, data: DateTime(2026, 11, 7), fasciaOraria: FasciaOraria.mattina, spotNome: 'Riva Bassa'),
  Pescata(id: 1, data: DateTime(2026, 10, 3), fasciaOraria: FasciaOraria.mattina, spotNome: 'Valbrina'),
];

const _totali = {4: 2, 3: 5, 2: 9};

const _valbrina = Spot(
  nome: 'Valbrina',
  ambiente: 'Torrente',
  categoriaNome: 'Valle',
  voto: 7.5,
  difficolta: Difficolta.media,
  lunghezzaMetri: 840.4,
  noteOstacoli: 'Salto alto dopo il ponte',
  note: 'Meglio con acqua velata',
  linkParcheggio: 'https://example.org/parcheggio',
  coordinate: [Coordinata(latitudine: 45.1, longitudine: 9.1, ordine: 0)],
);

Widget _app({
  Spot? spot = _valbrina,
  List<Pescata>? pescate,
  Widget? home,
  Future<AltitudineSpot?> Function()? altitudine,
}) =>
    ProviderScope(
      overrides: [
        elencoPescateProvider.overrideWith(() => _PescateFinte(pescate ?? _pescate)),
        totaliCattureProvider.overrideWith((ref) async => _totali),
        dettaglioSpotProvider.overrideWith((ref, nome) async => nome == spot?.nome ? spot : null),
        // La scheda della pescata resta in caricamento: qui interessa solo
        // che si apra.
        dettaglioPescataProvider.overrideWith((ref, id) => Completer<Pescata?>().future),
        // Nessuna tessera scaricata durante i test
        tessereAttiveProvider.overrideWithValue(false),
        elencoSpotProvider.overrideWith(_SpotFinti.new),
        // Niente modello del terreno: un'altitudine già calcolata
        altitudineSpotProvider.overrideWith(
          (ref, nome) => (altitudine ?? () async => const AltitudineSpot(altitudine: 820, minima: 790, massima: 850))(),
        ),
      ],
      retry: (tentativo, errore) => null,
      child: MaterialApp(home: home ?? const SchedaSpotScreen(nome: 'Valbrina')),
    );

/// Lista principale della scheda. Va indicata: anche il link del
/// parcheggio (testo selezionabile) contiene un elemento scorrevole.
final _lista = find.byType(Scrollable).first;

void main() {
  group('Scheda spot - Riepilogo', () {
    test('conta pescate, giornate diverse, ultima giornata e catture', () {
      final valbrina = _pescate.where((p) => p.spotNome == 'Valbrina').toList();
      final r = RiepilogoPescate.da(valbrina, _totali);
      expect(r.pescate, 3);
      expect(r.giornate, 2); // alba e sera del 14/11 sono la stessa giornata
      expect(r.ultima, DateTime(2026, 11, 14));
      expect(r.catture, 7); // la pescata del 3/10 non ha catture
      expect(testoPescate(r), '3 in 2 giornate');
    });

    test('al singolare e senza pescate', () {
      final una = RiepilogoPescate.da([_pescate[3]], const {1: 1});
      expect(testoPescate(una), '1');
      expect(una.catture, 1);

      final nessuna = RiepilogoPescate.da(const [], const {});
      expect(nessuna.ultima, isNull);
      expect(nessuna.catture, 0);
    });

    test('le pescate dello spot vengono dall\'elenco, nello stesso ordine', () async {
      final container = ProviderContainer.test(
        overrides: [elencoPescateProvider.overrideWith(() => _PescateFinte(_pescate))],
        retry: (tentativo, errore) => null,
      );
      // Provider autoDispose: un ascoltatore lo tiene vivo durante la lettura.
      container.listen(pescateDelloSpotProvider('Valbrina'), (_, _) {});
      container.listen(pescateDelloSpotProvider('Lago Smeraldo'), (_, _) {});
      final pescate = await container.read(pescateDelloSpotProvider('Valbrina').future);
      expect(pescate.map((p) => p.id), [4, 3, 1]);
      expect(await container.read(pescateDelloSpotProvider('Lago Smeraldo').future), isEmpty);
    });
  });

  group('Spot da mostrare sulla mappa', () {
    test('la richiesta resta finché la mappa non la esegue', () {
      final container = ProviderContainer.test();
      expect(container.read(spotDaMostrareProvider), isNull);
      container.read(spotDaMostrareProvider.notifier).mostra('Valbrina');
      expect(container.read(spotDaMostrareProvider), 'Valbrina');
      container.read(spotDaMostrareProvider.notifier).fatto();
      expect(container.read(spotDaMostrareProvider), isNull);
    });
  });

  group('SchedaSpotScreen', () {
    testWidgets('mostra i dati dello spot e le sue pescate, senza modificarle', (tester) async {
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();

      expect(find.text('Valbrina'), findsOneWidget);
      // Categoria e ambiente in due etichette
      expect(find.text('Valle'), findsOneWidget);
      expect(find.text('Torrente'), findsOneWidget);
      expect(find.byTooltip('Modifica'), findsOneWidget);
      expect(find.text('Registra pescata qui'), findsOneWidget);

      // Il riepilogo sta in cima, prima della mappa e delle informazioni,
      // in riquadri separati ognuno con la sua etichetta
      expect(
        tester.getTopLeft(find.text('Le tue pescate qui')).dy,
        lessThan(tester.getTopLeft(find.byType(MappaDelTratto)).dy),
      );
      expect(find.text('3 in 2 giornate'), findsOneWidget);
      expect(find.text('Ultima giornata'), findsOneWidget);
      expect(find.text('Catture in tutto'), findsOneWidget);
      expect(find.text('7'), findsOneWidget);

      // Le informazioni, sotto la mappa: si scorre fino alle note
      await tester.scrollUntilVisible(find.text('Meglio con acqua velata'), 200, scrollable: _lista);
      expect(find.text('7,5'), findsOneWidget);
      expect(find.text('Media'), findsOneWidget);
      expect(find.text('Accessibile'), findsOneWidget);
      expect(find.text('840 m'), findsOneWidget);
      expect(find.text('circa 820 m (da 790 a 850)'), findsOneWidget);
      expect(find.text('Salto alto dopo il ponte'), findsOneWidget);
      // Nessun campo da compilare: è in sola lettura
      expect(find.byType(TextField), findsNothing);

      // L'elenco delle pescate sta in fondo: solo quelle dello spot
      await tester.scrollUntilVisible(find.text('Sabato 3/10/2026'), 200, scrollable: _lista);
      expect(find.text('Elenco delle pescate'), findsOneWidget);
      expect(find.widgetWithText(ListTile, 'Sabato 14/11/2026'), findsNWidgets(2));
      expect(find.text('Riva Bassa'), findsNothing);
      expect(find.text('0 catture'), findsOneWidget);
    });

    testWidgets('toccando una pescata si apre la sua scheda', (tester) async {
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.text('Sabato 3/10/2026'), 200, scrollable: _lista);
      // scrollUntilVisible si ferma appena la riga è costruita, anche se è
      // ancora appena sotto il bordo dello schermo: la si porta dentro.
      await tester.ensureVisible(find.text('Sabato 3/10/2026'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sabato 3/10/2026'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(SchedaPescataScreen), findsOneWidget);
    });

    testWidgets('spot mai pescato, senza punti né voto', (tester) async {
      await tester.pumpWidget(_app(
        spot: const Spot(nome: 'Valbrina', ambiente: 'Lago', categoriaNome: 'Valle'),
        pescate: const [],
      ));
      await tester.pumpAndSettle();

      expect(find.text('Senza voto'), findsOneWidget);
      expect(find.text('Non indicata'), findsOneWidget);
      expect(find.text('Nessun punto: meteo non disponibile'), findsOneWidget);
      // Senza punti non c'è altitudine da calcolare
      expect(find.text('Altitudine'), findsNothing);
      expect(find.text('Non ci hai ancora pescato.'), findsOneWidget);
      expect(find.text('Elenco delle pescate'), findsNothing);
      // Senza punti non c'è niente da mostrare sulla mappa
      expect(find.byType(MappaDelTratto), findsNothing);
    });

    testWidgets('altitudine non calcolata senza internet: si può riprovare', (tester) async {
      var tentativi = 0;
      await tester.pumpWidget(_app(
        altitudine: () async {
          tentativi++;
          if (tentativi == 1) throw const SocketException('offline');
          return const AltitudineSpot(altitudine: 610, minima: 610, massima: 610);
        },
      ));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.text('Non calcolata: serve internet'), 200, scrollable: _lista);
      // Il pulsante si preme direttamente: a fine scorrimento la riga può
      // finire sotto il pulsante "Registra pescata qui", che prenderebbe il tocco.
      tester.widget<TextButton>(find.widgetWithText(TextButton, 'Riprova')).onPressed!();
      await tester.pumpAndSettle();
      expect(tentativi, 2);
      expect(find.text('circa 610 m'), findsOneWidget);
    });

    testWidgets('toccando la piccola mappa si torna alla schermata principale e si chiede la mappa', (tester) async {
      // Schermata principale finta, da cui si apre la scheda
      await tester.pumpWidget(_app(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const SchedaSpotScreen(nome: 'Valbrina')),
              ),
              child: const Text('Apri la scheda'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('Apri la scheda'));
      await tester.pumpAndSettle();
      expect(find.byType(MappaDelTratto), findsOneWidget);
      expect(find.text('Apri sulla mappa'), findsOneWidget);

      await tester.tap(find.byType(MappaDelTratto));
      await tester.pumpAndSettle();

      expect(find.byType(SchedaSpotScreen), findsNothing);
      final container = ProviderScope.containerOf(tester.element(find.text('Apri la scheda')));
      expect(container.read(spotDaMostrareProvider), 'Valbrina');
    });

    testWidgets('dagli spot filtrati dei Cataloghi si apre la scheda, non la modifica', (tester) async {
      await tester.pumpWidget(_app(
        home: SpotFiltratiScreen(titolo: 'Valle', filtro: (s) => s.categoriaNome == 'Valle'),
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Valbrina'));
      await tester.pumpAndSettle();
      expect(find.byType(SchedaSpotScreen), findsOneWidget);
      expect(find.text('Le tue pescate qui'), findsOneWidget);
    });

    testWidgets('uno spot che non esiste più lo dice', (tester) async {
      await tester.pumpWidget(_app(spot: null));
      await tester.pumpAndSettle();

      expect(find.text('Lo spot non esiste più.'), findsOneWidget);
      expect(find.byTooltip('Modifica'), findsNothing);
      expect(find.text('Registra pescata qui'), findsNothing);
    });
  });
}
