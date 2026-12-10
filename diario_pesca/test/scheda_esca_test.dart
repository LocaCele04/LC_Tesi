import 'dart:async';

import 'package:diario_pesca/models/catalogo/esca.dart';
import 'package:diario_pesca/models/enums.dart';
import 'package:diario_pesca/models/foto.dart';
import 'package:diario_pesca/models/pescate/pescata.dart';
import 'package:diario_pesca/ui/screens/cataloghi/esche_screen.dart';
import 'package:diario_pesca/ui/screens/cataloghi/scheda_esca_screen.dart';
import 'package:diario_pesca/ui/screens/scheda_pescata_screen.dart';
import 'package:diario_pesca/ui/state/catalogo_state.dart';
import 'package:diario_pesca/ui/state/cataloghi_state.dart';
import 'package:diario_pesca/ui/state/pescate_state.dart';
import 'package:diario_pesca/ui/state/scheda_spot_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

// Dati di fantasia.
const _minnow = Esca(
  id: 1,
  nome: 'Minnow 7cm',
  descrizione: 'Affondante, livrea trota',
  foto: [Foto(id: 5, escaId: 1, percorso: 'minnow.jpg', percorsoThumbnail: 'anteprime/minnow.jpg')],
);
const _cucchiaino = Esca(id: 2, nome: 'Cucchiaino #2', attiva: false);

final _pescateMinnow = [
  Pescata(id: 4, data: DateTime(2026, 11, 14), fasciaOraria: FasciaOraria.sera, spotNome: 'Valbrina'),
  Pescata(id: 3, data: DateTime(2026, 11, 14), fasciaOraria: FasciaOraria.alba, spotNome: 'Riva Bassa'),
  Pescata(id: 1, data: DateTime(2026, 10, 3), fasciaOraria: FasciaOraria.mattina),
];

Widget _app(Widget home) => ProviderScope(
      overrides: [
        escheProvider.overrideWith((ref) async => const [_cucchiaino, _minnow]),
        pescatePerEscaProvider.overrideWith((ref) async => const {1: 3}),
        pescateConEscaProvider.overrideWith((ref, id) async => id == 1 ? _pescateMinnow : const <Pescata>[]),
        // La scheda della pescata resta in caricamento: qui interessa solo
        // che si apra.
        dettaglioPescataProvider.overrideWith((ref, id) => Completer<Pescata?>().future),
      ],
      retry: (tentativo, errore) => null,
      child: MaterialApp(home: home),
    );

void main() {
  group('SchedaEscaScreen', () {
    testWidgets('mostra foto, descrizione e pescate dell\'esca, senza campi da compilare', (tester) async {
      await tester.pumpWidget(_app(const SchedaEscaScreen(id: 1)));
      await tester.pumpAndSettle();

      expect(find.text('Minnow 7cm'), findsOneWidget);
      expect(find.byTooltip('Togli la foto'), findsNothing); // anteprime senza ✕
      expect(find.text('3 in 2 giornate'), findsOneWidget);
      expect(find.text('Ultima giornata'), findsOneWidget);
      expect(find.text('Sabato 14/11/2026'), findsNWidgets(3));
      expect(find.text('Affondante, livrea trota'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(find.byTooltip('Modifica'), findsOneWidget);

      await tester.scrollUntilVisible(find.text('Sabato 3/10/2026'), 200, scrollable: find.byType(Scrollable).first);
      expect(find.text('Valbrina · Sera'), findsOneWidget);
      expect(find.text('Spot eliminato · Mattina'), findsOneWidget);
    });

    testWidgets('toccando una pescata si apre la sua scheda', (tester) async {
      await tester.pumpWidget(_app(const SchedaEscaScreen(id: 1)));
      await tester.pumpAndSettle();

      final riga = find.text('Riva Bassa · Alba');
      await tester.scrollUntilVisible(riga, 200, scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(riga);
      await tester.pumpAndSettle();
      await tester.tap(riga);
      // La scheda della pescata resta in caricamento (indicatore animato):
      // pumpAndSettle non finirebbe mai, si lascia solo finire il passaggio.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(SchedaPescataScreen), findsOneWidget);
    });

    testWidgets('esca nascosta e mai usata', (tester) async {
      await tester.pumpWidget(_app(const SchedaEscaScreen(id: 2)));
      await tester.pumpAndSettle();

      expect(find.text('Nascosta: non compare nei moduli'), findsOneWidget);
      expect(find.text('Non l\'hai ancora usata in nessuna pescata.'), findsOneWidget);
      expect(find.text('Elenco delle pescate'), findsNothing);
    });

    testWidgets('un\'esca che non esiste più lo dice', (tester) async {
      await tester.pumpWidget(_app(const SchedaEscaScreen(id: 99)));
      await tester.pumpAndSettle();

      expect(find.text('L\'esca non esiste più.'), findsOneWidget);
      expect(find.byTooltip('Modifica'), findsNothing);
    });

    testWidgets('dal catalogo delle esche, toccando una riga si apre la scheda', (tester) async {
      await tester.pumpWidget(_app(const EscheScreen()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Minnow 7cm'));
      await tester.pumpAndSettle();
      expect(find.byType(SchedaEscaScreen), findsOneWidget);
      expect(find.text('Le tue pescate con questa esca'), findsOneWidget);
    });
  });
}
