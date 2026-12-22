import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:diario_pesca/data/database_helper.dart';
import 'package:diario_pesca/models/territorio/altitudine_spot.dart';
import 'package:diario_pesca/models/territorio/categoria.dart';
import 'package:diario_pesca/models/territorio/coordinata.dart';
import 'package:diario_pesca/models/territorio/spot.dart';
import 'package:diario_pesca/repositories/territorio_repository.dart';
import 'package:diario_pesca/services/altitudine_service.dart';
import 'package:diario_pesca/ui/widgets/etichette.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Fonte finta: la quota di un punto la decide [quota]; conta le richieste.
class FonteFinta implements FonteAltitudine {
  FonteFinta(this.quota, {this.errore});

  final double? Function(Punto) quota;
  final ErroreAltitudine? errore;
  var richieste = 0;
  var ultimiPunti = <Punto>[];

  @override
  String get nome => 'finta';

  @override
  Future<List<double?>> quote(List<Punto> punti) async {
    richieste++;
    ultimiPunti = punti;
    if (errore != null) throw errore!;
    return [for (final p in punti) quota(p)];
  }

  @override
  void chiudi() {}
}

// Coordinate inventate.
const _lat = 45.5;
const _lng = 9.5;

Coordinata _punto(int ordine, double lat, double lng) =>
    Coordinata(ordine: ordine, latitudine: lat, longitudine: lng);

/// Tratto dritto verso nord lungo circa [metri].
List<Coordinata> _tratto(double metri) => [_punto(0, _lat, _lng), _punto(1, _lat + metri / 111195, _lng)];

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Altitudine - Campionamento', () {
    test('un punto solo: si campiona quel punto', () {
      expect(puntiDaCampionare([_punto(0, _lat, _lng)]), [(_lat, _lng)]);
    });

    test('tratto di 200 m: un punto ogni 50 m, inizio e fine compresi', () {
      final punti = puntiDaCampionare(_tratto(200));
      expect(punti, hasLength(5));
      expect(punti.first, (_lat, _lng));
      expect(distanzaMetri(punti.first, punti.last), closeTo(200, 1));
      for (var i = 0; i < punti.length - 1; i++) {
        expect(distanzaMetri(punti[i], punti[i + 1]), closeTo(50, 1));
      }
    });

    test('tratto lungo: al massimo 20 punti, cioè 100 quote per richiesta', () {
      final punti = puntiDaCampionare(_tratto(5000));
      expect(punti, hasLength(massimoPuntiCampionati));
      expect(punti.expand(intorno), hasLength(100));
    });

    test('la spezzata si segue anche quando gira', () {
      // 100 m verso nord, poi 100 m verso est
      const dLat = 100 / 111195;
      final dLng = dLat / cos((_lat + dLat) * pi / 180);
      final punti = puntiDaCampionare([
        _punto(0, _lat, _lng),
        _punto(1, _lat + dLat, _lng),
        _punto(2, _lat + dLat, _lng + dLng),
      ]);
      // 200 m in tutto: 5 punti, il terzo sulla curva
      expect(punti, hasLength(5));
      expect(punti[2].$1, closeTo(_lat + dLat, 1e-5));
      expect(punti[2].$2, closeTo(_lng, 1e-5));
      expect(punti.last.$2, closeTo(_lng + dLng, 1e-6));
    });

    test('l\'intorno sta a circa 40 m dal punto, nelle quattro direzioni', () {
      final vicini = intorno((_lat, _lng));
      expect(vicini.first, (_lat, _lng));
      for (final v in vicini.skip(1)) {
        expect(distanzaMetri((_lat, _lng), v), closeTo(raggioIntornoMetri, 0.5));
      }
    });
  });

  group('Altitudine - Calcolo', () {
    test('per ogni punto si tiene il fondo valle, poi mediana, minima e massima', () {
      expect(fondiValle([900, 850, 870, 880, 860, 700, null, 720, 690, 710], perPunto: 5), [850, 690]);
      expect(riassumi([800, 830, 790, 850, 820]), const AltitudineSpot(altitudine: 820, minima: 790, massima: 850));
      expect(riassumi([800, 810]).altitudine, 805);
    });

    test('un punto sbagliato non sposta la mediana', () {
      expect(riassumi([800, 802, 805, 1200, 807]).altitudine, 805);
    });

    test('valle stretta: il punto sulla sponda prende la quota del torrente', () async {
      // Il torrente corre lungo la longitudine _lng; 40 m più a est o a ovest
      // si sale di 60 m.
      final fonte = FonteFinta((p) => (p.$2 - _lng).abs() < 1e-7 ? 600.0 : 660.0);
      final servizio = AltitudineService(territorio: TerritorioRepository(), fonti: [fonte]);
      // Il punto è disegnato 40 m a est del torrente: da solo direbbe 660.
      final dLng = raggioIntornoMetri / (111320 * 0.7009);
      final risultato = await servizio.calcola([_punto(0, _lat, _lng + dLng)]);
      expect(fonte.richieste, 1);
      expect(fonte.ultimiPunti, hasLength(5));
      expect(risultato, isNotNull);
      expect(risultato!.altitudine, lessThan(660));
    });

    test('se la prima fonte non risponde si usa la riserva', () async {
      final guasta = FonteFinta((_) => 0, errore: const ErroreAltitudine('errore 500'));
      final riserva = FonteFinta((_) => 750);
      final servizio = AltitudineService(territorio: TerritorioRepository(), fonti: [guasta, riserva]);
      final risultato = await servizio.calcola(_tratto(100));
      expect(risultato, const AltitudineSpot(altitudine: 750, minima: 750, massima: 750));
      expect(riserva.richieste, 1);
    });

    test('senza connessione non si prova la riserva e l\'errore arriva alla scheda', () async {
      final offline = FonteFinta((_) => 0, errore: const ErroreAltitudine('nessuna connessione', rete: true));
      final riserva = FonteFinta((_) => 750);
      final servizio = AltitudineService(territorio: TerritorioRepository(), fonti: [offline, riserva]);
      await expectLater(servizio.calcola(_tratto(100)), throwsA(isA<ErroreAltitudine>()));
      expect(riserva.richieste, 0);
    });

    test('fuori copertura (nessuna quota) si passa alla fonte dopo', () async {
      final vuota = FonteFinta((_) => null);
      final riserva = FonteFinta((_) => 400);
      final servizio = AltitudineService(territorio: TerritorioRepository(), fonti: [vuota, riserva]);
      expect((await servizio.calcola(_tratto(100)))!.altitudine, 400);
    });
  });

  group('Altitudine - Fonti', () {
    test('Open Topo Data: punti separati da |, quote nell\'ordine', () async {
      late Uri chiesta;
      final fonte = FonteOpenTopoData(
        client: MockClient((r) async {
          chiesta = r.url;
          return http.Response(
            jsonEncode({
              'status': 'OK',
              'results': [
                {'elevation': 812.4},
                {'elevation': null},
              ],
            }),
            200,
          );
        }),
      );
      expect(await fonte.quote([(45.5, 9.5), (45.6, 9.6)]), [812.4, null]);
      expect(chiesta.host, 'api.opentopodata.org');
      expect(chiesta.path, '/v1/eudem25m');
      expect(chiesta.queryParameters['locations'], '45.500000,9.500000|45.600000,9.600000');
    });

    test('Open-Meteo: latitudini e longitudini in due liste', () async {
      late Uri chiesta;
      final fonte = FonteOpenMeteo(
        client: MockClient((r) async {
          chiesta = r.url;
          return http.Response(jsonEncode({'elevation': [812.0, 790.0]}), 200);
        }),
      );
      expect(await fonte.quote([(45.5, 9.5), (45.6, 9.6)]), [812.0, 790.0]);
      expect(chiesta.queryParameters['latitude'], '45.500000,45.600000');
      expect(chiesta.queryParameters['longitude'], '9.500000,9.600000');
    });

    test('errore del servizio e assenza di rete', () async {
      final guasto = FonteOpenTopoData(client: MockClient((_) async => http.Response('', 429)));
      await expectLater(guasto.quote([(45.5, 9.5)]), throwsA(isA<ErroreAltitudine>().having((e) => e.rete, 'rete', false)));
      final offline = FonteOpenTopoData(client: MockClient((_) async => throw const SocketException('offline')));
      await expectLater(offline.quote([(45.5, 9.5)]), throwsA(isA<ErroreAltitudine>().having((e) => e.rete, 'rete', true)));
    });
  });

  group('Altitudine - Salvataggio', () {
    late DatabaseHelper dbHelper;
    late TerritorioRepository territorio;

    setUp(() async {
      dbHelper = DatabaseHelper.inMemory();
      territorio = TerritorioRepository(dbHelper: dbHelper);
      await territorio.inserisciCategoria(const Categoria(nome: 'Valle'));
      await territorio.salvaSpotConCoordinate(
        Spot(nome: 'Rio Prova', ambiente: 'Torrente', categoriaNome: 'Valle', coordinate: _tratto(100)),
      );
      await territorio.salvaSpotConCoordinate(
        const Spot(nome: 'Senza punti', ambiente: 'Torrente', categoriaNome: 'Valle'),
      );
    });

    tearDown(() => dbHelper.close());

    test('si calcola una volta sola, poi si legge dal database', () async {
      final fonte = FonteFinta((_) => 820);
      final servizio = AltitudineService(territorio: territorio, fonti: [fonte]);
      expect(await territorio.getAltitudine('Rio Prova'), isNull);
      expect((await servizio.altitudineDi('Rio Prova'))!.altitudine, 820);
      expect((await servizio.altitudineDi('Rio Prova'))!.altitudine, 820);
      expect(fonte.richieste, 1);
      expect(await territorio.getAltitudine('Rio Prova'), const AltitudineSpot(altitudine: 820, minima: 820, massima: 820));
    });

    test('spot senza punti: niente altitudine e nessuna richiesta', () async {
      final fonte = FonteFinta((_) => 820);
      final servizio = AltitudineService(territorio: territorio, fonti: [fonte]);
      expect(await servizio.altitudineDi('Senza punti'), isNull);
      expect(fonte.richieste, 0);
    });

    test('cambiando i punti l\'altitudine si svuota, cambiando altro resta', () async {
      const salvata = AltitudineSpot(altitudine: 820, minima: 800, massima: 840);
      await territorio.salvaAltitudine('Rio Prova', salvata);
      final spot = (await territorio.getSpotConCoordinate('Rio Prova'))!;

      await territorio.salvaSpotConCoordinate(spot.copyWith(note: 'Acqua limpida'), nomeOriginale: 'Rio Prova');
      expect(await territorio.getAltitudine('Rio Prova'), salvata);

      await territorio.salvaSpotConCoordinate(spot.copyWith(nome: 'Rio Nuovo'), nomeOriginale: 'Rio Prova');
      expect(await territorio.getAltitudine('Rio Nuovo'), salvata);

      final spostato = spot.copyWith(nome: 'Rio Nuovo', coordinate: _tratto(300));
      await territorio.salvaSpotConCoordinate(spostato, nomeOriginale: 'Rio Nuovo');
      expect(await territorio.getAltitudine('Rio Nuovo'), isNull);
    });

    test('il database rifiuta altitudini assurde', () async {
      await expectLater(
        territorio.salvaAltitudine('Rio Prova', const AltitudineSpot(altitudine: 12000, minima: 0, massima: 0)),
        throwsA(isA<DatabaseException>()),
      );
    });
  });

  test('Altitudine - Testo nella scheda', () {
    expect(testoAltitudine(820, 790, 850), 'circa 820 m (da 790 a 850)');
    expect(testoAltitudine(820, 820, 820), 'circa 820 m');
  });
}
