import 'package:diario_pesca/data/database_helper.dart';
import 'package:diario_pesca/models/assistente/richiesta_salvata.dart';
import 'package:diario_pesca/models/assistente/risposta_assistente.dart';
import 'package:diario_pesca/services/assistente/assistente_service.dart';
import 'package:diario_pesca/services/assistente/cliente_ai.dart';
import 'package:diario_pesca/services/assistente/custode_chiave.dart';
import 'package:diario_pesca/ui/screens/assistente_screen.dart';
import 'package:diario_pesca/ui/state/assistente_state.dart';
import 'package:diario_pesca/ui/state/dipendenze.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

// La schermata si prova senza database e senza rete: il servizio è finto
// (query e AI sono provate in assistente_service_test.dart). Dati di
// fantasia.

const _classifica = PianoRisposta(
  sql: 'SELECT spot, catture FROM finta',
  tipo: TipoRisposta.classifica,
  frase: 'Lo spot migliore è {spot}, con {catture} catture.',
  spiegazione: 'Ho sommato le catture spot per spot.',
  colonne: {'spot': 'Spot', 'catture': 'Catture'},
);

class _ServizioFinto extends AssistenteService {
  _ServizioFinto({this.errore}) : super(dbHelper: DatabaseHelper.inMemory());

  final Object? errore;
  final salvate = <RichiestaSalvata>[];
  final domande = <String>[];

  RisultatoAssistente _risultato(String domanda, PianoRisposta piano) => RisultatoAssistente(
        domanda: domanda,
        piano: piano,
        righe: const [
          {'spot': 'Ponte Ruga', 'catture': 12},
          {'spot': 'Lago Nero', 'catture': 4},
        ],
      );

  @override
  Future<RisultatoAssistente> chiedi(
    String domanda, {
    required ClienteAi ai,
    required List<String> modelli,
    required DateTime oggi,
  }) async {
    domande.add(domanda);
    if (errore != null) throw errore!;
    return _risultato(domanda, _classifica);
  }

  @override
  Future<RisultatoAssistente> esegui(String domanda, PianoRisposta piano) async => _risultato(domanda, piano);

  @override
  Future<List<RichiestaSalvata>> getRichieste() async => List.of(salvate.reversed);

  @override
  Future<RichiestaSalvata> salvaRichiesta(String domanda, PianoRisposta piano, {required DateTime adesso}) async {
    final r = RichiestaSalvata(id: salvate.length + 1, domanda: domanda, piano: piano, creata: adesso);
    salvate.add(r);
    return r;
  }

  @override
  Future<void> eliminaRichiesta(int id) async => salvate.removeWhere((r) => r.id == id);
}

class _AiFinta implements ClienteAi {
  @override
  Future<String> genera({required String modello, required String istruzioni, required List<MessaggioAi> messaggi}) =>
      throw UnimplementedError();

  @override
  Future<List<ModelloAi>> modelli() async => const [];

  @override
  void chiudi() {}
}

Widget _app(_ServizioFinto servizio, {String? chiave}) => ProviderScope(
      overrides: [
        assistenteServiceProvider.overrideWithValue(servizio),
        custodeChiaveProvider.overrideWithValue(CustodeChiaveInRam(chiave)),
        clienteAiProvider.overrideWithValue((_) => _AiFinta()),
        orologioProvider.overrideWith((ref) => () => DateTime(2026, 12, 21, 12)),
      ],
      retry: (tentativo, errore) => null,
      child: const MaterialApp(home: AssistenteScreen()),
    );

void main() {
  group('AssistenteScreen', () {
    testWidgets('senza chiave spiega come averla e porta alle impostazioni', (tester) async {
      // Schermo alto: la pagina delle impostazioni è costruita tutta
      await tester.binding.setSurfaceSize(const Size(800, 3000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(_app(_ServizioFinto()));
      await tester.pumpAndSettle();

      expect(find.text('Serve una chiave di Gemini'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      // Le richieste salvate ci sono comunque
      expect(find.text('Richieste salvate'), findsOneWidget);

      await tester.tap(find.text('Imposta la chiave'));
      await tester.pumpAndSettle();
      expect(find.text('Chiave di Gemini'), findsOneWidget);
      expect(find.text('Principale: $modelloPrincipaleIniziale'), findsOneWidget);
      expect(find.text('Di riserva: $modelloRiservaIniziale'), findsOneWidget);
    });

    testWidgets('una domanda d\'esempio: frase, barre e query; salvata si rilancia dall\'elenco', (tester) async {
      final servizio = _ServizioFinto();
      await tester.binding.setSurfaceSize(const Size(800, 3000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(_app(servizio, chiave: 'chiave-finta'));
      await tester.pumpAndSettle();

      expect(find.text('Chiedi al tuo diario…'), findsOneWidget);
      await tester.tap(find.widgetWithText(ActionChip, domandeEsempioAssistente.first));
      await tester.pumpAndSettle();

      expect(servizio.domande, [domandeEsempioAssistente.first]);
      expect(find.text('Lo spot migliore è Ponte Ruga, con 12 catture.'), findsOneWidget);
      // Le barre della classifica e la query, nascosta finché non si apre
      expect(find.byType(LinearProgressIndicator), findsNWidgets(2));
      expect(find.text('Come l\'ho calcolato'), findsOneWidget);
      expect(find.text(_classifica.spiegazione), findsNothing);
      await tester.tap(find.text('Come l\'ho calcolato'));
      await tester.pumpAndSettle();
      // Prima la spiegazione a parole; la query solo a richiesta
      expect(find.text(_classifica.spiegazione), findsOneWidget);
      expect(find.text(_classifica.sql), findsNothing);
      await tester.tap(find.text('Mostra la query SQL'));
      await tester.pumpAndSettle();
      expect(find.text(_classifica.sql), findsOneWidget);
      // Gli esempi spariscono quando c'è una risposta
      expect(find.byType(ActionChip), findsNothing);

      await tester.tap(find.text('Salva richiesta'));
      await tester.pumpAndSettle();
      expect(find.text('Salvata'), findsOneWidget);
      expect(find.widgetWithText(ListTile, domandeEsempioAssistente.first), findsOneWidget);

      // Toccandola si rilancia, senza AI
      await tester.tap(find.widgetWithText(ListTile, domandeEsempioAssistente.first));
      await tester.pumpAndSettle();
      expect(servizio.domande, hasLength(1));
      expect(find.text('Lo spot migliore è Ponte Ruga, con 12 catture.'), findsOneWidget);
    });

    testWidgets('un errore si spiega a parole', (tester) async {
      await tester.pumpWidget(_app(_ServizioFinto(errore: const ErroreAi(TipoErroreAi.limite)), chiave: 'k'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Quante trote?');
      await tester.pump();
      await tester.tap(find.text('Chiedi'));
      await tester.pumpAndSettle();
      expect(find.textContaining('limite di richieste'), findsOneWidget);
    });
  });
}
