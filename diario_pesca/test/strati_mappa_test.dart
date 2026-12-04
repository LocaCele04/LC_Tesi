import 'package:diario_pesca/ui/mappa/strati_mappa.dart';
import 'package:diario_pesca/ui/state/mappa_state.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Strati della mappa - Tessere', () {
    test('entrambi gli sfondi tengono in memoria più tessere fuori dallo schermo', () {
      for (final sfondo in Sfondo.values) {
        final strato = stratoSfondo(sfondo) as TileLayer;
        expect(strato.keepBuffer, tessereTenute, reason: sfondo.name);
        expect(strato.keepBuffer, greaterThan(2), reason: 'flutter_map ne tiene 2');
      }
    });

    test('le tessere salvate si usano per 30 giorni', () {
      expect(durataTessere, const Duration(days: 30));
    });
  });
}
