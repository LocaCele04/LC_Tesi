import 'package:diario_pesca/models/enums.dart';
import 'package:diario_pesca/models/territorio/spot.dart';
import 'package:diario_pesca/ui/mappa/colori_mappa.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Spot _spot({
  String nome = 'Valbrina',
  String ambiente = 'Torrente',
  String categoria = 'Valle',
  double? voto,
  bool battuto = false,
  Difficolta? difficolta,
}) =>
    Spot(
      nome: nome,
      ambiente: ambiente,
      categoriaNome: categoria,
      voto: voto,
      battuto: battuto,
      difficolta: difficolta,
    );

void main() {
  /// Luminanza relativa (0 nero, 1 bianco).
  double luce(Color c) => c.computeLuminance();

  group('Colori della mappa - Voto e stato', () {
    test('fasce di un punto: meno di 5, 5-5,5, 6-6,5, 7-7,5, 8-8,5, 9 e oltre', () {
      expect(coloreVoto(2), fasceVoto[0].colore);
      expect(coloreVoto(4.5), fasceVoto[0].colore);
      expect(coloreVoto(5), fasceVoto[1].colore);
      expect(coloreVoto(5.5), fasceVoto[1].colore);
      expect(coloreVoto(6), fasceVoto[2].colore);
      expect(coloreVoto(6.5), fasceVoto[2].colore);
      expect(coloreVoto(7.5), fasceVoto[3].colore);
      expect(coloreVoto(8), fasceVoto[4].colore);
      expect(coloreVoto(9), fasceVoto[5].colore);
      expect(coloreVoto(10), fasceVoto[5].colore);
      expect(fasceVoto.map((f) => f.etichetta), ['meno di 5', '5 – 5,5', '6 – 6,5', '7 – 7,5', '8 – 8,5', '9 e oltre']);
      expect(fasceVoto.map((f) => f.colore).toSet(), hasLength(fasceVoto.length));
    });

    test('senza voto e difficoltà non indicata sono bianchi, un colore che le scale non usano', () {
      expect(coloreVoto(null), coloreAssente);
      expect(coloreDifficolta(null), coloreAssente);
      expect(coloreAssente, const Color(0xFFFFFFFF));
      expect(fasceVoto.map((f) => f.colore), isNot(contains(coloreAssente)));
      expect([for (final d in Difficolta.values) coloreDifficolta(d)], isNot(contains(coloreAssente)));
      expect(tavolozzaDistinta, isNot(contains(coloreAssente)));
    });

    test('per i daltonici: il voto si legge anche dalla luminosità, sempre crescente', () {
      for (var i = 1; i < fasceVoto.length; i++) {
        expect(luce(fasceVoto[i].colore), greaterThan(luce(fasceVoto[i - 1].colore)), reason: 'fascia $i');
      }
      // Anche la difficoltà: più scura se più alta
      expect(luce(coloreDifficolta(Difficolta.bassa)), greaterThan(luce(coloreDifficolta(Difficolta.media))));
      expect(luce(coloreDifficolta(Difficolta.media)), greaterThan(luce(coloreDifficolta(Difficolta.alta))));
    });

    test('lo stato distingue gli spot battuti da quelli mai pescati', () {
      expect(coloreSpot(_spot(battuto: true), Colorazione.stato), coloreBattuto);
      expect(coloreSpot(_spot(), Colorazione.stato), coloreNonBattuto);
    });

    test('la legenda del voto va dal migliore e segnala gli spot senza voto solo se ci sono', () {
      final conVoto = legenda(Colorazione.voto, [_spot(voto: 7)]);
      expect(conVoto.first.colore, fasceVoto.last.colore);
      expect(conVoto.map((v) => v.etichetta), isNot(contains('senza voto')));
      expect(legenda(Colorazione.voto, [_spot(voto: 7), _spot()]).last.etichetta, 'senza voto');
    });
  });

  group('Colori della mappa - Ambienti e categorie', () {
    test('gli ambienti di base hanno colori fissi, diversi e della tavolozza per daltonici', () {
      final colori = coloriAmbienti(const []);
      final base = ['Torrente', 'Fiume', 'Lago', 'Mare'].map((a) => coloreAmbiente(a, colori)).toSet();
      expect(base, hasLength(4));
      expect(tavolozzaDistinta, containsAll(base));
      expect(coloreAmbiente(' torrente ', colori), coloreAmbiente('Torrente', colori));
    });

    test('gli ambienti aggiunti hanno colori diversi tra loro e da quelli di base', () {
      final colori = coloriAmbienti(['Torrente', 'Roggia', 'Canale', 'roggia ', 'Bacino', 'Fosso']);
      final aggiunti = ['Bacino', 'Canale', 'Fosso', 'Roggia'].map((a) => coloreAmbiente(a, colori)).toList();
      final base = ['Torrente', 'Fiume', 'Lago', 'Mare'].map((a) => coloreAmbiente(a, colori)).toSet();
      expect(aggiunti.toSet(), hasLength(4));
      expect(aggiunti.toSet().intersection(base), isEmpty);
      expect(aggiunti, isNot(contains(coloreAssente)));
      expect(coloreSpot(_spot(ambiente: 'ROGGIA'), Colorazione.ambiente, ambienti: colori), coloreAmbiente('Roggia', colori));
    });

    test('le prime 8 categorie hanno colori tutti diversi, assegnati in ordine alfabetico', () {
      final nomi = ['Val Torba', 'Val Bruna', 'val bruna', 'Alta Valle', 'Lago Nero', 'Rio Secco', 'Piana', 'Forra', 'Gola'];
      final colori = coloriCategorie(nomi);
      expect(colori, hasLength(8));
      expect(colori.values.toSet(), hasLength(8));
      expect(colori['alta valle'], tavolozzaDistinta.first);
      expect(coloreSpot(_spot(categoria: 'VAL BRUNA '), Colorazione.categoria, categorie: colori), colori['val bruna']);
      // Categoria sconosciuta: bianco (valore mancante)
      expect(coloreSpot(_spot(categoria: 'Altrove'), Colorazione.categoria, categorie: colori), coloreAssente);
    });

    test('la legenda per categoria mostra solo quelle presenti, una volta sola, in ordine alfabetico', () {
      final spot = [
        _spot(categoria: 'Valle Ombrosa'),
        _spot(categoria: 'Fondopiano'),
        _spot(categoria: 'valle ombrosa'),
      ];
      final colori = coloriCategorie(spot.map((s) => s.categoriaNome));
      final voci = legenda(Colorazione.categoria, spot, categorie: colori);
      expect(voci.map((v) => v.etichetta), ['Fondopiano', 'Valle Ombrosa']);
      expect(voci.last.colore, colori['valle ombrosa']);
    });

    test('difficoltà e accessibilità hanno legende fisse', () {
      expect(coloreSpot(_spot(difficolta: Difficolta.alta), Colorazione.difficolta), isNot(coloreAssente));
      expect(coloreSpot(_spot(), Colorazione.difficolta), coloreAssente);
      expect(legenda(Colorazione.difficolta, [_spot()]).last.etichetta, 'non indicata');
      expect(legenda(Colorazione.accessibilita, const []), hasLength(2));
      expect(coloreDivieto, isA<Color>());
    });
  });
}
