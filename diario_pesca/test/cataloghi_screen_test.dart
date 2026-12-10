import 'package:diario_pesca/data/database_helper.dart';
import 'package:diario_pesca/models/catalogo/condizione.dart';
import 'package:diario_pesca/models/catalogo/esca.dart';
import 'package:diario_pesca/models/catalogo/valore_condizione.dart';
import 'package:diario_pesca/models/foto.dart';
import 'package:diario_pesca/models/territorio/ambiente.dart';
import 'package:diario_pesca/repositories/catalogo_repository.dart';
import 'package:diario_pesca/ui/screens/cataloghi/condizioni_screen.dart';
import 'package:diario_pesca/ui/screens/cataloghi/esche_screen.dart';
import 'package:diario_pesca/ui/state/dipendenze.dart';
import 'package:diario_pesca/ui/state/spot_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Catalogo finto in memoria: le schermate si provano senza database.
/// Solo dati di fantasia.
class _CatalogoFinto extends CatalogoRepository {
  _CatalogoFinto() : super(dbHelper: DatabaseHelper.inMemory());

  final esche = <Esca>[
    const Esca(
      id: 1,
      nome: 'Minnow 7cm',
      descrizione: 'Affondante',
      // Percorsi di fantasia: i file non esistono
      foto: [
        Foto(id: 5, escaId: 1, percorso: 'minnow.jpg', percorsoThumbnail: 'anteprime/minnow.jpg'),
      ],
    ),
    const Esca(id: 2, nome: 'Cucchiaino #2'),
  ];

  /// Pescate per esca: il Minnow è usato in 3 pescate.
  final usi = <int, int>{1: 3};

  Condizione livello = const Condizione(
    id: 10,
    nome: 'Livello',
    valori: [
      ValoreCondizione(id: 100, condizioneId: 10, nome: 'Magra', ordine: 0),
      ValoreCondizione(id: 101, condizioneId: 10, nome: 'Piena', ordine: 1),
    ],
  );
  Condizione? salvata;
  List<String>? ambientiSalvati;

  @override
  Future<List<Esca>> getEsche({String? filtroNome, bool soloAttive = false}) async =>
      [...esche.where((e) => !soloAttive || e.attiva)]..sort((a, b) => a.nome.compareTo(b.nome));

  @override
  Future<Map<int, int>> pescatePerEsca() async => usi;

  @override
  Future<void> impostaEscaAttiva(int id, bool attiva) async {
    final i = esche.indexWhere((e) => e.id == id);
    esche[i] = esche[i].copyWith(attiva: attiva);
  }

  @override
  Future<void> eliminaEsca(int id) async => esche.removeWhere((e) => e.id == id);

  @override
  Future<Esca> salvaEsca(Esca esca) async {
    final salvata = esca.copyWith(id: esca.id ?? esche.length + 1);
    esche
      ..removeWhere((e) => e.id == salvata.id)
      ..add(salvata);
    return salvata;
  }

  @override
  Future<List<Condizione>> getCondizioni({String? ambienteNome, bool soloAttive = false}) async => [livello];

  @override
  Future<Map<int, List<String>>> getAmbientiPerCondizione() async => {
        10: ['Torrente'],
      };

  /// "Piena" è registrata in una pescata.
  @override
  Future<Map<int, int>> pescatePerValore() async => {101: 1};

  @override
  Future<Condizione> salvaCondizione(Condizione condizione) async {
    salvata = condizione;
    return condizione.copyWith(id: condizione.id ?? 11);
  }

  @override
  Future<void> impostaAmbientiCondizione(int condizioneId, List<String> ambienti) async {
    ambientiSalvati = ambienti;
  }
}

void main() {
  late _CatalogoFinto catalogo;

  /// Apre [schermata] sopra una pagina iniziale, come dal menu: così un
  /// modulo che si chiude dopo il salvataggio torna indietro.
  Future<void> apri(WidgetTester tester, Widget schermata) async {
    tester.view
      ..physicalSize = const Size(900, 1800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    catalogo = _CatalogoFinto();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        catalogoRepositoryProvider.overrideWithValue(catalogo),
        ambientiProvider.overrideWith(
          (ref) async => const [Ambiente(nome: 'Torrente'), Ambiente(nome: 'Lago')],
        ),
      ],
      retry: (tentativo, errore) => null,
      child: MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => schermata)),
                child: const Text('Apri'),
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('Apri'));
    await tester.pumpAndSettle();
  }

  Future<void> scegliDalMenu(WidgetTester tester, String esca, String voce) async {
    await tester.tap(find.descendant(
      of: find.widgetWithText(ListTile, esca),
      matching: find.byTooltip('Azioni'),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text(voce));
    await tester.pumpAndSettle();
  }

  group('EscheScreen', () {
    testWidgets('mostra quante pescate usano ogni esca; un\'esca usata non si elimina', (tester) async {
      await apri(tester, const EscheScreen());

      expect(find.textContaining('Usata in 3 pescate'), findsOneWidget);
      expect(find.textContaining('Mai usata'), findsOneWidget);

      await tester.tap(find.descendant(
        of: find.widgetWithText(ListTile, 'Minnow 7cm'),
        matching: find.byTooltip('Azioni'),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Nascondi'), findsOneWidget);
      expect(find.text('Elimina'), findsNothing);
    });

    testWidgets('un\'esca nascosta passa tra le "Nascoste" e si può mostrare di nuovo', (tester) async {
      await apri(tester, const EscheScreen());

      await scegliDalMenu(tester, 'Minnow 7cm', 'Nascondi');

      expect(catalogo.esche.first.attiva, isFalse);
      expect(find.text('Nascoste'), findsOneWidget);
      expect(find.textContaining('Nascosta: non compare nei moduli'), findsOneWidget);

      await scegliDalMenu(tester, 'Minnow 7cm', 'Mostra nei moduli');
      expect(catalogo.esche.first.attiva, isTrue);
      expect(find.text('Nascoste'), findsNothing);
    });

    testWidgets('un\'esca mai usata si elimina dopo la conferma', (tester) async {
      await apri(tester, const EscheScreen());

      await scegliDalMenu(tester, 'Cucchiaino #2', 'Elimina');
      expect(find.text('Eliminare "Cucchiaino #2"?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Elimina'));
      await tester.pumpAndSettle();

      expect(catalogo.esche.map((e) => e.nome), ['Minnow 7cm']);
      expect(find.text('Cucchiaino #2'), findsNothing);
    });

    testWidgets('una nuova esca con un nome già usato non viene creata', (tester) async {
      await apri(tester, const EscheScreen());

      await tester.tap(find.text('Nuova esca'));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextField, 'Nome'), ' minnow 7CM ');
      await tester.tap(find.text('Salva'));
      await tester.pumpAndSettle();

      expect(find.text('Esiste già "minnow 7CM".'), findsOneWidget);
      expect(catalogo.esche, hasLength(2));
    });

    testWidgets('la riga mostra la miniatura della prima foto, o un\'icona senza foto', (tester) async {
      await apri(tester, const EscheScreen());

      expect(find.byTooltip('Foto di Minnow 7cm'), findsOneWidget);
      expect(find.byTooltip('Foto di Cucchiaino #2'), findsNothing);
      expect(find.byIcon(Icons.phishing_outlined), findsOneWidget);
    });

    testWidgets('nel modulo si cambiano descrizione e foto, e si salva', (tester) async {
      await apri(tester, const EscheScreen());

      await scegliDalMenu(tester, 'Minnow 7cm', 'Modifica');
      expect(find.text('Modifica esca'), findsOneWidget);
      expect(find.text('Dalla galleria'), findsOneWidget);
      expect(find.text('Scatta'), findsOneWidget);

      await tester.enterText(find.widgetWithText(TextField, 'Descrizione (facoltativa)'), 'Sospeso');
      await tester.tap(find.byTooltip('Togli la foto'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Salva'));
      await tester.pumpAndSettle();

      final minnow = catalogo.esche.singleWhere((e) => e.id == 1);
      expect(minnow.descrizione, 'Sospeso');
      expect(minnow.foto, isEmpty);
      expect(minnow.attiva, isTrue);
      // Tornati al catalogo, la riga non ha più la miniatura
      expect(find.text('Esche'), findsOneWidget);
      expect(find.byTooltip('Foto di Minnow 7cm'), findsNothing);
    });

    testWidgets('uscendo dal modulo con modifiche si chiede conferma', (tester) async {
      await apri(tester, const EscheScreen());

      await scegliDalMenu(tester, 'Cucchiaino #2', 'Modifica');
      await tester.enterText(find.widgetWithText(TextField, 'Nome'), 'Cucchiaino #3');
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Uscire senza salvare?'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, 'Esci'));
      await tester.pumpAndSettle();
      expect(find.text('Esche'), findsOneWidget);
      expect(catalogo.esche.map((e) => e.nome), contains('Cucchiaino #2'));
    });
  });

  group('ModuloCondizioneScreen', () {
    testWidgets('un valore usato si può solo disattivare; si aggiunge un valore e si salva', (tester) async {
      await apri(tester, ModuloCondizioneScreen(condizione: _CatalogoFinto().livello));

      // "Magra" mai usata: si toglie; "Piena" usata: ha l'interruttore.
      expect(find.byTooltip('Togli il valore'), findsOneWidget);
      // Un interruttore per "Attiva" e uno per "Piena".
      expect(find.byType(Switch), findsNWidgets(2));
      expect(find.text('Usato in 1 pescata'), findsOneWidget);
      // Solo il Meteo ha le icone.
      expect(find.byTooltip('Icona'), findsNothing);

      await tester.tap(find.text('Aggiungi valore'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).last, 'Morbida');
      await tester.tap(find.widgetWithText(FilterChip, 'Lago'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Salva'));
      await tester.pumpAndSettle();

      final salvata = catalogo.salvata!;
      expect(salvata.valori.map((v) => v.nome), ['Magra', 'Piena', 'Morbida']);
      expect(salvata.valori.last.isNuovo, isTrue);
      expect(catalogo.ambientiSalvati, unorderedEquals(['Torrente', 'Lago']));
      // Il modulo si è chiuso.
      expect(find.text('Apri'), findsOneWidget);
    });

    testWidgets('il Meteo non si rinomina né si elimina; i suoi valori hanno l\'icona', (tester) async {
      const meteo = Condizione(
        id: 20,
        nome: 'Meteo',
        valori: [ValoreCondizione(id: 200, condizioneId: 20, nome: 'Sereno', icona: 'sole')],
      );
      await apri(tester, const ModuloCondizioneScreen(condizione: meteo));

      expect(find.text('Il Meteo non si può rinominare né eliminare.'), findsOneWidget);
      final nome = tester.widget<TextField>(find.widgetWithText(TextField, 'Nome'));
      expect(nome.readOnly, isTrue);
      expect(find.byTooltip('Elimina la condizione'), findsNothing);

      // Sereno ha il sole; si cambia con la nuvola.
      expect(find.byIcon(Icons.wb_sunny_outlined), findsOneWidget);
      await tester.tap(find.byTooltip('Icona'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('coperto'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Salva'));
      await tester.pumpAndSettle();

      expect(catalogo.salvata!.nome, 'Meteo');
      expect(catalogo.salvata!.valori.single.icona, 'coperto');
    });

    testWidgets('un valore senza nome blocca il salvataggio', (tester) async {
      await apri(tester, const ModuloCondizioneScreen(condizione: null));

      await tester.enterText(find.widgetWithText(TextField, 'Nome'), 'Vento');
      await tester.tap(find.text('Aggiungi valore'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Salva'));
      await tester.pumpAndSettle();

      expect(find.text('Controlla i dati'), findsOneWidget);
      expect(find.textContaining('Ogni valore deve avere un nome.'), findsOneWidget);
      expect(catalogo.salvata, isNull);
    });
  });
}
