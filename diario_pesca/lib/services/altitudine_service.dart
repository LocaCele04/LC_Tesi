import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:http/http.dart' as http;

import '../models/territorio/altitudine_spot.dart';
import '../models/territorio/coordinata.dart';
import '../repositories/territorio_repository.dart';

// Altitudine degli spot ([REQ-FUN-23]) dal modello del terreno.
//
// Un torrente scorre in fondo alla valle, spesso stretta: un punto
// disegnato un po' sulla sponda, o una cella del modello che comprende anche
// il versante, darebbero un'altitudine di decine o centinaia di metri più
// alta. Per questo:
//
// * si prendono più punti lungo il tratto ([puntiDaCampionare]), non solo
//   inizio e fine;
// * per ogni punto si guarda anche intorno ([intorno]) e si tiene la quota
//   più bassa, il "fondo valle": l'acqua sta lì;
// * l'altitudine dello spot è la mediana di questi fondi valle, che un punto
//   sbagliato non sposta; minima e massima danno il dislivello.
//
// Fonte principale: EU-DEM a 25 m (Open Topo Data); di riserva il
// Copernicus DEM a 90 m di Open-Meteo. Alle due fonti vanno solo
// coordinate, come per il meteo.

/// Un punto (latitudine, longitudine).
typedef Punto = (double, double);

/// Distanza tra due punti campionati lungo il tratto, in metri.
const passoCampionamentoMetri = 50.0;

/// Punti campionati al massimo per spot: per ognuno si chiedono 5 quote,
/// quindi 20 punti fanno 100 quote, una sola richiesta.
const massimoPuntiCampionati = 20;

/// Distanza dei punti intorno a ogni punto campionato, in metri.
const raggioIntornoMetri = 40.0;

/// Una fonte di quote: per ogni punto l'altitudine in metri, o `null` dove
/// non ne ha (es. fuori dalla sua copertura). Lancia [ErroreAltitudine].
abstract interface class FonteAltitudine {
  String get nome;

  Future<List<double?>> quote(List<Punto> punti);

  void chiudi();
}

class ErroreAltitudine implements Exception {
  final String messaggio;

  /// Senza connessione: inutile provare un'altra fonte.
  final bool rete;

  const ErroreAltitudine(this.messaggio, {this.rete = false});

  @override
  String toString() => 'ErroreAltitudine($messaggio)';
}

/// EU-DEM a 25 m dal servizio pubblico di Open Topo Data: al massimo 100
/// punti per richiesta e una richiesta al secondo.
class FonteOpenTopoData implements FonteAltitudine {
  FonteOpenTopoData({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  @override
  String get nome => 'EU-DEM 25 m (Open Topo Data)';

  @override
  Future<List<double?>> quote(List<Punto> punti) async {
    final corpo = await _leggi(
      _client,
      Uri.https('api.opentopodata.org', '/v1/eudem25m', {
        'locations': [for (final (lat, lng) in punti) '${_c(lat)},${_c(lng)}'].join('|'),
      }),
    );
    final risultati = corpo['results'];
    if (risultati is! List || risultati.length != punti.length) {
      throw const ErroreAltitudine('risposta inattesa da Open Topo Data');
    }
    return [for (final r in risultati) (r is Map && r['elevation'] is num) ? (r['elevation'] as num).toDouble() : null];
  }

  @override
  void chiudi() => _client.close();
}

/// Copernicus DEM a 90 m dal servizio di Open-Meteo: fino a 100 punti per
/// richiesta.
class FonteOpenMeteo implements FonteAltitudine {
  FonteOpenMeteo({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  @override
  String get nome => 'Copernicus DEM 90 m (Open-Meteo)';

  @override
  Future<List<double?>> quote(List<Punto> punti) async {
    final corpo = await _leggi(
      _client,
      Uri.https('api.open-meteo.com', '/v1/elevation', {
        'latitude': [for (final (lat, _) in punti) _c(lat)].join(','),
        'longitude': [for (final (_, lng) in punti) _c(lng)].join(','),
      }),
    );
    final quote = corpo['elevation'];
    if (quote is! List || quote.length != punti.length) {
      throw const ErroreAltitudine('risposta inattesa da Open-Meteo');
    }
    // Open-Meteo usa NaN (in JSON: null) dove non ha dati
    return [for (final q in quote) q is num && q.isFinite ? q.toDouble() : null];
  }

  @override
  void chiudi() => _client.close();
}

String _c(double v) => v.toStringAsFixed(6);

Future<Map<String, Object?>> _leggi(http.Client client, Uri uri) async {
  final http.Response risposta;
  try {
    risposta = await client.get(uri).timeout(const Duration(seconds: 20));
  } on SocketException {
    throw const ErroreAltitudine('nessuna connessione', rete: true);
  } on TimeoutException {
    throw const ErroreAltitudine('il servizio non risponde');
  } on http.ClientException catch (e) {
    throw ErroreAltitudine(e.message, rete: true);
  }
  if (risposta.statusCode != 200) throw ErroreAltitudine('errore ${risposta.statusCode}');
  final corpo = jsonDecode(utf8.decode(risposta.bodyBytes));
  if (corpo is! Map<String, Object?>) throw const ErroreAltitudine('risposta non valida');
  return corpo;
}

class AltitudineService {
  AltitudineService({required TerritorioRepository territorio, required List<FonteAltitudine> fonti})
      : _territorio = territorio,
        _fonti = fonti;

  final TerritorioRepository _territorio;

  /// In ordine: la prima che risponde con delle quote vince.
  final List<FonteAltitudine> _fonti;

  /// L'altitudine salvata dello spot; se manca e lo spot ha dei punti la
  /// calcola e la salva. `null` se lo spot non ha punti. Lancia
  /// [ErroreAltitudine] se nessuna fonte risponde.
  Future<AltitudineSpot?> altitudineDi(String nomeSpot) async {
    final salvata = await _territorio.getAltitudine(nomeSpot);
    if (salvata != null) return salvata;
    final spot = await _territorio.getSpotConCoordinate(nomeSpot);
    if (spot == null || spot.coordinate.isEmpty) return null;
    final calcolata = await calcola(spot.coordinate);
    if (calcolata != null) await _territorio.salvaAltitudine(nomeSpot, calcolata);
    return calcolata;
  }

  /// Calcola l'altitudine dei [punti] di uno spot (vedi l'inizio del file).
  /// `null` se le fonti non hanno quote per quei punti.
  Future<AltitudineSpot?> calcola(List<Coordinata> punti) async {
    final campioni = puntiDaCampionare(punti);
    if (campioni.isEmpty) return null;
    final richiesta = [for (final p in campioni) ...intorno(p)];
    ErroreAltitudine? ultimo;
    for (final fonte in _fonti) {
      try {
        final quote = await fonte.quote(richiesta);
        final fondi = fondiValle(quote, perPunto: 5);
        if (fondi.isNotEmpty) return riassumi(fondi);
      } on ErroreAltitudine catch (e) {
        if (e.rete) rethrow;
        ultimo = e;
      }
    }
    if (ultimo != null) throw ultimo;
    return null;
  }

  void chiudi() {
    for (final f in _fonti) {
      f.chiudi();
    }
  }
}

/// I punti lungo il tratto in cui chiedere la quota: inizio, fine e uno
/// ogni [passoCampionamentoMetri] circa, al massimo
/// [massimoPuntiCampionati] (su un tratto lungo il passo si allarga). Con
/// un punto solo, quel punto.
List<Punto> puntiDaCampionare(List<Coordinata> punti) {
  if (punti.isEmpty) return const [];
  final vertici = [for (final c in punti) (c.latitudine, c.longitudine)];
  if (vertici.length == 1) return vertici;
  final lunghezze = [for (var i = 0; i < vertici.length - 1; i++) distanzaMetri(vertici[i], vertici[i + 1])];
  final totale = lunghezze.fold(0.0, (a, b) => a + b);
  if (totale <= 0) return [vertici.first];
  final intervalli = min(massimoPuntiCampionati - 1, max(1, (totale / passoCampionamentoMetri).round()));
  final risultato = <Punto>[];
  for (var k = 0; k <= intervalli; k++) {
    var resto = totale * k / intervalli;
    var i = 0;
    while (i < lunghezze.length - 1 && resto > lunghezze[i]) {
      resto -= lunghezze[i];
      i++;
    }
    final t = lunghezze[i] == 0 ? 0.0 : (resto / lunghezze[i]).clamp(0.0, 1.0);
    final (lat1, lng1) = vertici[i];
    final (lat2, lng2) = vertici[i + 1];
    risultato.add((lat1 + (lat2 - lat1) * t, lng1 + (lng2 - lng1) * t));
  }
  return risultato;
}

/// Il punto e quattro punti a [raggioIntornoMetri] verso nord, sud, est e
/// ovest: tra le loro quote si terrà la più bassa.
List<Punto> intorno(Punto p) {
  final (lat, lng) = p;
  const metriPerGrado = 111320.0;
  final dLat = raggioIntornoMetri / metriPerGrado;
  final dLng = raggioIntornoMetri / (metriPerGrado * cos(lat * pi / 180));
  return [(lat, lng), (lat + dLat, lng), (lat - dLat, lng), (lat, lng + dLng), (lat, lng - dLng)];
}

/// Per ogni gruppo di [perPunto] quote (un punto e il suo intorno) la più
/// bassa; un gruppo senza quote si salta.
List<double> fondiValle(List<double?> quote, {required int perPunto}) => [
      for (var i = 0; i + perPunto <= quote.length; i += perPunto)
        if (quote.sublist(i, i + perPunto).whereType<double>().isNotEmpty)
          quote.sublist(i, i + perPunto).whereType<double>().reduce(min),
    ];

/// Mediana, minima e massima dei fondi valle, arrotondate al metro.
AltitudineSpot riassumi(List<double> fondi) {
  final ordinati = [...fondi]..sort();
  final n = ordinati.length;
  final mediana = n.isOdd ? ordinati[n ~/ 2] : (ordinati[n ~/ 2 - 1] + ordinati[n ~/ 2]) / 2;
  return AltitudineSpot(altitudine: mediana.round(), minima: ordinati.first.round(), massima: ordinati.last.round());
}

/// Distanza in metri tra due punti (formula dell'emisenoverso, come la
/// lunghezza degli spot).
double distanzaMetri(Punto a, Punto b) {
  const raggio = 6371000.0;
  final (lat1, lng1) = a;
  final (lat2, lng2) = b;
  final dLat = (lat2 - lat1) * pi / 180;
  final dLng = (lng2 - lng1) * pi / 180;
  final h = sin(dLat / 2) * sin(dLat / 2) + cos(lat1 * pi / 180) * cos(lat2 * pi / 180) * sin(dLng / 2) * sin(dLng / 2);
  return 2 * raggio * atan2(sqrt(h), sqrt(1 - h));
}
