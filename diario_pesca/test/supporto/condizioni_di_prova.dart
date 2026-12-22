import 'package:diario_pesca/data/database_helper.dart';

/// Condizioni di prova per i test che lavorano con condizioni e valori:
/// Livello, Trasparenza e Fondo (proposte per torrente e fiume) prima del
/// Meteo, come le creava l'app alla prima apertura fino alla versione 9
/// dello schema. Dalla versione 10 un database nuovo ha solo il Meteo: le
/// altre condizioni le aggiunge l'utente.
Future<void> aggiungiCondizioniDiProva(DatabaseHelper dbHelper) async {
  final db = await dbHelper.database;
  await db.update('Condizione', {'ordine': 3}, where: "nome = 'Meteo'");
  const condizioni = {
    'Livello': ['Secca', 'Magra', 'Normale', 'Morbida', 'Piena'],
    'Trasparenza': ['Sporca', 'Velata', 'Chiara'],
    'Fondo': ['Scuro', 'Normale', 'Pulito'],
  };
  var ordine = 0;
  for (final MapEntry(key: nome, value: valori) in condizioni.entries) {
    final id = await db.insert('Condizione', {'nome': nome, 'ordine': ordine++});
    for (var i = 0; i < valori.length; i++) {
      await db.insert('ValoreCondizione', {'condizione_id': id, 'nome': valori[i], 'ordine': i});
    }
    for (final ambiente in ['Torrente', 'Fiume']) {
      await db.insert('Ambiente_Condizione', {'ambiente_nome': ambiente, 'condizione_id': id});
    }
  }
}
