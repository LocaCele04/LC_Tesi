import 'package:diario_pesca/models/enums.dart';
import 'package:diario_pesca/models/pescate/pescata.dart';
import 'package:diario_pesca/models/territorio/spot.dart';
import 'package:diario_pesca/ui/screens/elenco_pescate_screen.dart';
import 'package:diario_pesca/ui/state/pescate_state.dart';
import 'package:diario_pesca/ui/state/spot_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Elenco finto: la schermata viene provata senza database.
class _PescateFinte extends ElencoPescateNotifier {
  _PescateFinte(this.pescate);

  final List<Pescata> pescate;

  @override
  Future<List<Pescata>> build() async => pescate;
}

/// Spot finti: con nessuno spot l'elenco vuoto è quello del primo avvio.
class _SpotFinti extends ElencoSpotNotifier {
  _SpotFinti(this.spot);

  final List<Spot> spot;

  @override
  Future<List<Spot>> build() async => spot;
}

Widget _app(
  List<Pescata> pescate, {
  Map<int, int> totali = const {},
  Set<int> senzaMeteo = const {},
  Map<int, List<String>> icone = const {},
  Set<int> conFoto = const {},
  Set<int> conMemorabili = const {},
  List<Spot> spot = const [Spot(nome: 'Valbrina', ambiente: 'Torrente', categoriaNome: 'Valle')],
}) =>
    ProviderScope(
      overrides: [
        elencoPescateProvider.overrideWith(() => _PescateFinte(pescate)),
        elencoSpotProvider.overrideWith(() => _SpotFinti(spot)),
        totaliCattureProvider.overrideWith((ref) async => totali),
        pescateSenzaMeteoProvider.overrideWith((ref) async => senzaMeteo),
        iconeCondizioniProvider.overrideWith((ref) async => icone),
        pescateConFotoProvider.overrideWith((ref) async => conFoto),
        pescateConMemorabiliProvider.overrideWith((ref) async => conMemorabili),
      ],
      retry: (tentativo, errore) => null,
      child: const MaterialApp(home: ElencoPescateScreen()),
    );

void main() {
  group('ElencoPescateScreen', () {
    testWidgets('mostra le pescate per mese con spot, totale e meteo mancante', (tester) async {
      await tester.pumpWidget(_app(
        [
          Pescata(id: 3, data: DateTime(2026, 11, 14), fasciaOraria: FasciaOraria.alba, spotNome: 'Valbrina'),
          Pescata(id: 2, data: DateTime(2026, 11, 7), fasciaOraria: FasciaOraria.sera, spotNome: 'Riva Bassa'),
          Pescata(id: 1, data: DateTime(2026, 10, 4), fasciaOraria: FasciaOraria.mattina),
        ],
        totali: {3: 7, 1: 1},
        senzaMeteo: {3},
        icone: {
          3: ['sole', 'nome_sconosciuto'],
          2: ['pioggia'],
        },
        conFoto: {2},
        conMemorabili: {2},
      ));
      await tester.pumpAndSettle();

      expect(find.text('Novembre 2026'), findsOneWidget);
      expect(find.text('Ottobre 2026'), findsOneWidget);
      expect(find.text('Sabato 14/11/2026 · 1 tratto · 7 catture'), findsOneWidget);
      expect(find.text('Sabato 7/11/2026 · 1 tratto · 0 catture'), findsOneWidget);
      expect(find.text('Valbrina'), findsOneWidget);
      expect(find.text('Alba'), findsOneWidget);
      expect(find.text('Spot eliminato'), findsOneWidget);
      expect(find.text('7'), findsOneWidget);
      expect(find.text('catture'), findsNWidgets(2)); // 7 e 0
      expect(find.text('cattura'), findsOneWidget);
      // Solo la pescata del 14/11 ha il meteo da scaricare
      expect(find.byTooltip('Meteo da scaricare'), findsOneWidget);
      // Le icone delle condizioni osservate; un nome sconosciuto si ignora.
      expect(find.byIcon(Icons.wb_sunny_outlined), findsOneWidget);
      expect(find.byIcon(Icons.umbrella), findsOneWidget);
      // Solo la pescata del 7/11 ha delle foto
      expect(find.byTooltip('Con foto'), findsOneWidget);
      // ...e anche una cattura memorabile
      expect(find.byTooltip('Con catture da ricordare'), findsOneWidget);
      // In alto l'accesso alla galleria delle catture da ricordare
      expect(find.byTooltip('Catture da ricordare'), findsOneWidget);
    });

    testWidgets('le pescate dello stesso giorno stanno insieme, in ordine di fascia', (tester) async {
      await tester.pumpWidget(_app(
        [
          // Ordine del database: data dalla più recente, poi id.
          Pescata(id: 7, data: DateTime(2026, 3, 14), fasciaOraria: FasciaOraria.sera, spotNome: 'Valbrina'),
          Pescata(id: 6, data: DateTime(2026, 3, 14), fasciaOraria: FasciaOraria.alba, spotNome: 'Lunetta'),
          Pescata(id: 5, data: DateTime(2026, 3, 14), fasciaOraria: FasciaOraria.mattina, spotNome: 'Abetina'),
          Pescata(id: 4, data: DateTime(2026, 3, 8), fasciaOraria: FasciaOraria.mattina, spotNome: 'Valbrina'),
        ],
        totali: {7: 2, 6: 3, 5: 4, 4: 1},
      ));
      await tester.pumpAndSettle();

      expect(find.text('Marzo 2026'), findsOneWidget);
      expect(find.text('Sabato 14/3/2026 · 3 tratti · 9 catture'), findsOneWidget);
      expect(find.text('Domenica 8/3/2026 · 1 tratto · 1 cattura'), findsOneWidget);

      // Nel giorno del 14/3: alba (Lunetta), mattina (Abetina), sera
      // (Valbrina), poi il giorno dell'8/3.
      double alto(Finder f) => tester.getTopLeft(f).dy;
      expect(alto(find.text('Lunetta')), lessThan(alto(find.text('Abetina'))));
      expect(alto(find.text('Abetina')), lessThan(alto(find.text('Valbrina').first)));
      expect(
        alto(find.text('Valbrina').first),
        lessThan(alto(find.text('Domenica 8/3/2026 · 1 tratto · 1 cattura'))),
      );
    });

    test('raggruppa per giorno mantenendo i giorni dal più recente', () {
      final giornate = GiornataDiPesca.raggruppa([
        Pescata(id: 3, data: DateTime(2026, 3, 14), fasciaOraria: FasciaOraria.sera),
        Pescata(id: 2, data: DateTime(2026, 3, 14), fasciaOraria: FasciaOraria.alba),
        Pescata(id: 1, data: DateTime(2026, 3, 8), fasciaOraria: FasciaOraria.mattina),
      ]);

      expect(giornate.map((g) => g.data), [DateTime(2026, 3, 14), DateTime(2026, 3, 8)]);
      expect(giornate.first.pescate.map((p) => p.id), [2, 3]);
      expect(GiornataDiPesca.raggruppa(const []), isEmpty);
    });

    testWidgets('lo sforzo: la clessidra per poco e in parte, niente per tutto o senza', (tester) async {
      await tester.pumpWidget(_app([
        Pescata(
          id: 4,
          data: DateTime(2026, 11, 14),
          fasciaOraria: FasciaOraria.alba,
          spotNome: 'Valbrina',
          sforzo: SforzoPescata.poco,
        ),
        Pescata(
          id: 3,
          data: DateTime(2026, 11, 14),
          fasciaOraria: FasciaOraria.sera,
          spotNome: 'Riva Bassa',
          sforzo: SforzoPescata.parte,
        ),
        Pescata(
          id: 2,
          data: DateTime(2026, 11, 7),
          fasciaOraria: FasciaOraria.sera,
          spotNome: 'Ponte Ruga',
          sforzo: SforzoPescata.tutto,
        ),
        Pescata(id: 1, data: DateTime(2026, 10, 4), fasciaOraria: FasciaOraria.mattina, spotNome: 'Lago Nero'),
      ]));
      await tester.pumpAndSettle();

      // La stessa clessidra per entrambi; il livello lo dice il tooltip
      expect(find.byIcon(Icons.hourglass_bottom), findsNWidgets(2));
      expect(find.byTooltip('Tratto pescato poco'), findsOneWidget);
      expect(find.byTooltip('Tratto pescato in parte'), findsOneWidget);
      // Tutto e senza indicazione: il caso normale, nessuna icona
      expect(find.byTooltip('Tratto pescato tutto'), findsNothing);
    });

    testWidgets('senza pescate invita a registrarne una', (tester) async {
      await tester.pumpWidget(_app(const []));
      await tester.pumpAndSettle();

      expect(find.textContaining('Nessuna pescata registrata.'), findsOneWidget);
      expect(find.text('Nuova pescata'), findsOneWidget);
      expect(find.text('Registra la prima pescata'), findsOneWidget);
      // Ci sono già degli spot: non è il primo avvio
      expect(find.text('Benvenuto nel tuo diario di pesca'), findsNothing);
    });

    testWidgets('al primo avvio, senza spot, spiega da dove partire e propone il backup', (tester) async {
      await tester.pumpWidget(_app(const [], spot: const []));
      await tester.pumpAndSettle();

      expect(find.text('Benvenuto nel tuo diario di pesca'), findsOneWidget);
      expect(find.textContaining('«Disegna»'), findsOneWidget);
      expect(find.text('Registra la prima pescata'), findsOneWidget);
      expect(find.text('Hai un backup? Ripristinalo'), findsOneWidget);
    });
  });
}
