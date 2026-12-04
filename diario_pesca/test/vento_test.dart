import 'package:diario_pesca/models/enums.dart';
import 'package:diario_pesca/models/meteo/meteo_ora.dart';
import 'package:diario_pesca/services/vento.dart';
import 'package:flutter_test/flutter_test.dart';

/// Coordinate di fantasia.
const _lat = 44.2;
const _lon = 8.1;

/// Minuti dalla mezzanotte UTC: i test non dipendono dal fuso del computer.
int _minutiUtc(DateTime t) => t.toUtc().hour * 60 + t.toUtc().minute;

void main() {
  group('Vento - Nomi', () {
    test('8 settori di 45° centrati sulle direzioni', () {
      expect(nomeVento(0), 'Tramontana');
      expect(nomeVento(350), 'Tramontana');
      expect(nomeVento(22), 'Tramontana');
      expect(nomeVento(23), 'Grecale');
      expect(nomeVento(90), 'Levante');
      expect(nomeVento(135), 'Scirocco');
      expect(nomeVento(180), 'Mezzogiorno');
      expect(nomeVento(225), 'Libeccio');
      expect(nomeVento(270), 'Ponente');
      expect(nomeVento(315), 'Maestrale');
      expect(nomeVento(360), 'Tramontana');
    });
  });

  group('Vento - Sole e fasce orarie', () {
    test('alba e tramonto ai solstizi (entro pochi minuti dai valori attesi)', () {
      final estate = orariDelSole(DateTime(2026, 6, 21), _lat, _lon)!;
      expect(_minutiUtc(estate.alba), closeTo(3 * 60 + 43, 5)); // 5:43 ora legale
      expect(_minutiUtc(estate.tramonto), closeTo(19 * 60 + 14, 5)); // 21:14 ora legale

      final inverno = orariDelSole(DateTime(2026, 12, 21), _lat, _lon)!;
      expect(_minutiUtc(inverno.alba), closeTo(6 * 60 + 59, 5)); // 7:59 ora solare
      expect(_minutiUtc(inverno.tramonto), closeTo(15 * 60 + 52, 5)); // 16:52 ora solare
    });

    test('vicino al polo in inverno il sole non sorge', () {
      expect(orariDelSole(DateTime(2026, 12, 21), 80, 15), isNull);
    });

    test('le fasce seguono il sole e coprono la giornata senza buchi', () {
      final giorno = DateTime(2026, 6, 21);
      final sole = orariDelSole(giorno, _lat, _lon)!;
      final fasce = [
        for (final f in [
          FasciaOraria.notte,
          FasciaOraria.alba,
          FasciaOraria.mattina,
          FasciaOraria.pomeriggio,
          FasciaOraria.tramonto,
          FasciaOraria.sera,
        ])
          periodoDellaFascia(f, giorno, _lat, _lon),
      ];

      final alba = fasce[1];
      expect(alba.inizio, sole.alba.subtract(const Duration(hours: 1)));
      expect(alba.fine, sole.alba.add(const Duration(hours: 2)));
      final tramonto = fasce[4];
      expect(tramonto.inizio, sole.tramonto.subtract(const Duration(hours: 2)));
      expect(tramonto.fine, sole.tramonto.add(const Duration(hours: 1)));

      expect(fasce.first.inizio, DateTime(2026, 6, 21));
      expect(fasce.last.fine, DateTime(2026, 6, 22));
      for (var i = 1; i < fasce.length; i++) {
        expect(fasce[i].inizio, fasce[i - 1].fine, reason: 'fascia $i');
      }
    });
  });

  group('Vento - Media di un periodo', () {
    final inizio = DateTime.utc(2026, 3, 14, 5);
    MeteoOra ora(int h, double? vento, int? direzione) =>
        MeteoOra(dataOra: inizio.add(Duration(hours: h)), vento: vento, direzioneVento: direzione);

    test('media delle sole ore del periodo, inizio incluso e fine esclusa', () {
      final ore = [ora(-1, 50, 90), ora(0, 4, 0), ora(1, 8, 0), ora(2, 12, 0), ora(3, 50, 90)];

      final vento = ventoNelPeriodo(ore, inizio, inizio.add(const Duration(hours: 3)))!;

      expect(vento.velocita, 8);
      expect(vento.direzione, 0);
    });

    test('la direzione è la media dei vettori: tra 350° e 10° viene nord', () {
      final vento = ventoNelPeriodo(
        [ora(0, 10, 350), ora(1, 10, 10)],
        inizio,
        inizio.add(const Duration(hours: 2)),
      )!;
      expect(vento.direzione, 0);
    });

    test('il vento più forte pesa di più nella direzione', () {
      final vento = ventoNelPeriodo(
        [ora(0, 2, 90), ora(1, 20, 180)],
        inizio,
        inizio.add(const Duration(hours: 2)),
      )!;
      expect(vento.velocita, 11);
      expect(vento.direzione, inInclusiveRange(170, 180));
    });

    test('calma piatta: velocità 0 e nessuna direzione; nessun dato: null', () {
      final calma = ventoNelPeriodo([ora(0, 0, 200)], inizio, inizio.add(const Duration(hours: 1)))!;
      expect(calma.velocita, 0);
      expect(calma.direzione, isNull);

      expect(ventoNelPeriodo([ora(0, null, null)], inizio, inizio.add(const Duration(hours: 1))), isNull);
      expect(ventoNelPeriodo(const [], inizio, inizio.add(const Duration(hours: 1))), isNull);
    });
  });

  group('Tempo - Codice più frequente nel periodo', () {
    final inizio = DateTime.utc(2026, 3, 14, 5);
    MeteoOra ora(int h, int? codice) => MeteoOra(dataOra: inizio.add(Duration(hours: h)), codiceMeteo: codice);
    final fine = inizio.add(const Duration(hours: 4));

    test('vince il codice più frequente, non il più intenso', () {
      // Tre ore serene e una di temporale: è sereno.
      expect(codiceNelPeriodo([ora(0, 0), ora(1, 0), ora(2, 95), ora(3, 0)], inizio, fine), 0);
    });

    test('a parità vince il più intenso; contano solo le ore del periodo', () {
      expect(codiceNelPeriodo([ora(0, 3), ora(1, 61), ora(4, 61), ora(-1, 61)], inizio, fine), 61);
    });

    test('senza codici: null', () {
      expect(codiceNelPeriodo([ora(0, null)], inizio, fine), isNull);
    });
  });

  group('Pressione - Valore e andamento', () {
    final inizio = DateTime.utc(2026, 3, 14, 5);
    MeteoOra ora(int h, double? hPa) => MeteoOra(dataOra: inizio.add(Duration(hours: h)), pressione: hPa);
    final fine = inizio.add(const Duration(hours: 2));

    test('media nelle ore della pescata e variazione rispetto alle stesse ore del giorno prima', () {
      final p = pressioneNelPeriodo(
        [ora(-24, 1020), ora(-23, 1022), ora(0, 1014), ora(1, 1016), ora(2, 990)],
        inizio,
        fine,
      )!;
      expect(p.valore, 1015);
      expect(p.variazione, -6);
      expect(andamentoPressione(p.variazione!), 'in calo');
    });

    test('senza le ore del giorno prima non c\'è variazione; senza dati null', () {
      expect(pressioneNelPeriodo([ora(0, 1013)], inizio, fine)!.variazione, isNull);
      expect(pressioneNelPeriodo([ora(0, null)], inizio, fine), isNull);
    });

    test('stabile sotto i 3 hPa di variazione', () {
      expect(andamentoPressione(-2.9), 'stabile');
      expect(andamentoPressione(2.9), 'stabile');
      expect(andamentoPressione(3), 'in aumento');
      expect(andamentoPressione(-3), 'in calo');
    });
  });
}
