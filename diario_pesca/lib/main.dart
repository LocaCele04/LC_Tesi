import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'ui/mappa/strati_mappa.dart';
import 'ui/screens/home_screen.dart';
import 'ui/state/dipendenze.dart';
import 'ui/state/memoria_ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (defaultTargetPlatform == TargetPlatform.windows ||
      defaultTargetPlatform == TargetPlatform.macOS ||
      defaultTargetPlatform == TargetPlatform.linux) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  // Sezione aperta e vista della mappa dell'ultimo utilizzo.
  final memoria = await MemoriaUiSulTelefono.carica();
  // Prima di qualsiasi mappa: le tessere salvate durano 30 giorni.
  configuraCacheTessere();
  // Cartella delle foto, nei documenti dell'app (REQ-DES-03): il database
  // registra i percorsi relativi a questa cartella.
  final documenti = await getApplicationDocumentsDirectory();
  final cartellaFoto = Directory(p.join(documenti.path, 'foto'));

  runApp(
    ProviderScope(
      overrides: [
        memoriaUiProvider.overrideWithValue(memoria),
        cartellaFotoProvider.overrideWithValue(cartellaFoto),
      ],
      // Nessun nuovo tentativo automatico dopo un errore: un errore del
      // database non si risolve riprovando, il meteo gestisce già i propri
      // errori e l'utente ha il pulsante "Riprova" (vedi
      // docs/scelta_architetturale_gestione_dello_stato.md).
      retry: (tentativo, errore) => null,
      child: const DiarioPescaApp(),
    ),
  );
}

class DiarioPescaApp extends StatelessWidget {
  const DiarioPescaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Diario di Pesca',
      debugShowCheckedModeBanner: false,
      // Interfaccia in italiano, anche per i componenti di Flutter
      // (calendario, pulsanti dei dialoghi, menu).
      locale: const Locale('it'),
      supportedLocales: const [Locale('it')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData(
        colorSchemeSeed: Colors.teal,
        useMaterial3: true,
      ),
      home: const HomeScreen(),
    );
  }
}
