import 'package:diario_pesca/models/foto.dart';
import 'package:diario_pesca/ui/widgets/foto_widgets.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

// Percorsi di fantasia: i file non esistono, le anteprime mostrano l'icona
// della foto mancante.
const _foto = [
  Foto(percorso: 'a.jpg', percorsoThumbnail: 'anteprime/a.jpg'),
  Foto(percorso: 'b.jpg', percorsoThumbnail: 'anteprime/b.jpg'),
  Foto(percorso: 'c.jpg', percorsoThumbnail: 'anteprime/c.jpg'),
];

Widget _app(Widget figlio) => ProviderScope(
      child: MaterialApp(home: Scaffold(body: Center(child: figlio))),
    );

void main() {
  group('AnteprimeFoto - Riordino', () {
    testWidgets('tenendo premuta una foto la si sposta dopo le altre', (tester) async {
      List<Foto>? ordinate;
      await tester.pumpWidget(_app(AnteprimeFoto(foto: _foto, onRiordina: (f) => ordinate = f)));
      await tester.pumpAndSettle();

      // Pressione lunga sulla prima foto, poi trascinamento oltre la terza
      final prima = tester.getCenter(find.byType(ImmagineFoto).first);
      final gesto = await tester.startGesture(prima);
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 100));
      for (var i = 0; i < 10; i++) {
        await gesto.moveBy(const Offset(30, 0));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await gesto.up();
      await tester.pumpAndSettle();

      expect(ordinate, isNotNull);
      expect(ordinate!.first.percorso, isNot('a.jpg'));
      expect(ordinate!.map((f) => f.percorso).toSet(), {'a.jpg', 'b.jpg', 'c.jpg'});
    });

    testWidgets('senza onRiordina, o con una foto sola, non si riordina', (tester) async {
      await tester.pumpWidget(_app(const AnteprimeFoto(foto: _foto)));
      expect(find.byType(ReorderableListView), findsNothing);

      await tester.pumpWidget(_app(AnteprimeFoto(foto: const [Foto(percorso: 'a.jpg', percorsoThumbnail: 'anteprime/a.jpg')], onRiordina: (_) {})));
      expect(find.byType(ReorderableListView), findsNothing);
    });

    testWidgets('la sezione del modulo spiega come spostare le foto, se ce n\'è più di una', (tester) async {
      await tester.pumpWidget(_app(SezioneFoto(foto: _foto, onAggiunte: (_) {}, onTogli: (_) {}, onRiordina: (_) {})));
      expect(find.text('Tieni premuta una foto per spostarla.'), findsOneWidget);
      expect(find.byType(ReorderableListView), findsOneWidget);
    });
  });
}
