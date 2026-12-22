import 'package:diario_pesca/ui/screens/home_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HomeScreen - Sezione all\'avvio', () {
    test('riparte dalla sezione salvata per nome', () {
      expect(sezioneDaMemoria('mappa'), Sezione.mappa);
      expect(sezioneDaMemoria('pescate'), Sezione.pescate);
      expect(sezioneDaMemoria('statistiche'), Sezione.statistiche);
    });

    test('capisce la posizione salvata dalla versione con la sezione Spot', () {
      expect(sezioneDaMemoria(2), Sezione.mappa); // era la Mappa
      expect(sezioneDaMemoria(1), Sezione.pescate); // era Spot, che non c'è più
      expect(sezioneDaMemoria(0), Sezione.pescate);
    });

    test('senza nulla di salvato, o con un valore sconosciuto, parte dalle Pescate', () {
      expect(sezioneDaMemoria(null), Sezione.pescate);
      expect(sezioneDaMemoria('spot'), Sezione.pescate);
      expect(sezioneDaMemoria(7), Sezione.pescate);
    });
  });
}
