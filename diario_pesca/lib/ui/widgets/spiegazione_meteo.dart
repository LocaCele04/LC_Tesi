import 'package:flutter/material.dart';

/// Voci della spiegazione: (titolo, testo).
const _voci = <(String, String)>[
  (
    'Da dove vengono questi dati',
    'Sono stimati da Open-Meteo per una zona di circa 2 km attorno al primo punto dello spot, '
        'alla quota indicata sotto i dati. Non sono misure fatte sul posto: in una valle stretta '
        'il vento e la temperatura reali possono essere diversi. Servono soprattutto a confrontare '
        'una giornata con l\'altra.\n'
        'Le condizioni che scegli tu nella pescata (per esempio "Meteo: Sereno") sono invece '
        'quello che hai visto, e possono non coincidere.',
  ),
  (
    'Tempo prevalente del giorno',
    'Il tempo che ha caratterizzato la giornata secondo il modello meteorologico: sereno, coperto, '
        'pioggia, temporale… È il fenomeno più significativo del giorno, quindi una giornata '
        'serena con un breve temporale risulta "Temporale".',
  ),
  (
    'Temperatura dell\'aria',
    'La temperatura più bassa e quella più alta del giorno, a 2 metri dal suolo. Non è la '
        'temperatura dell\'acqua, che cambia molto più lentamente e si annota a parte nella pescata.',
  ),
  (
    'Pioggia',
    'I millimetri di pioggia (o di neve sciolta) caduti: 1 mm equivale a 1 litro d\'acqua su un '
        'metro quadro. Qualche millimetro è una pioggia leggera, oltre 20–30 mm in un giorno è una '
        'pioggia forte.\n'
        'La pioggia dei giorni prima (3, 7 e 14 giorni, escluso il giorno della pescata) aiuta a '
        'capire com\'era l\'acqua: dopo molta pioggia un torrente è di solito più alto e più torbido, '
        'dopo settimane senza pioggia è basso e limpido.',
  ),
  (
    'Vento',
    'La velocità del vento a 10 metri dal suolo, in km/h. Per ogni ora Open-Meteo dà il vento '
        'medio di quell\'ora, cioè il vento "costante", senza i colpi improvvisi.\n'
        '• Vento durante la pescata: la media delle ore della fascia oraria della pescata. Le fasce '
        'seguono il sole del giorno: l\'alba va da un\'ora prima a due ore dopo il sorgere del sole, '
        'il tramonto da due ore prima a un\'ora dopo il calare del sole; la mattina e il pomeriggio '
        'sono le ore in mezzo, divise a mezzogiorno; sera e notte arrivano fino a mezzanotte.\n'
        '• Vento più forte del giorno: il vento costante dell\'ora più ventosa della giornata di '
        'pesca (da mezzanotte a mezzanotte), con la sua direzione e l\'ora.\n'
        'Per orientarsi: sotto 5 km/h è quasi calma, fino a 20 km/h una brezza, oltre 40 km/h un '
        'vento forte.',
  ),
  (
    'Direzione del vento',
    'Indica da dove viene il vento, non dove va: "da N" vuol dire che soffia da nord verso sud. '
        'Accanto c\'è il nome del vento della rosa dei venti: Tramontana (da nord), Grecale '
        '(nord-est), Levante (est), Scirocco (sud-est), Mezzogiorno (sud), Libeccio (sud-ovest), '
        'Ponente (ovest), Maestrale (nord-ovest).\n'
        'Nelle valli il vento segue spesso la valle: di giorno tende a risalirla, di notte a '
        'scendere, anche quando in quota soffia da un\'altra direzione.',
  ),
  (
    'Pressione atmosferica',
    'Il peso dell\'aria sopra di noi, in hPa (ettopascal), media del giorno. È riportata al '
        'livello del mare, così si confrontano anche spot a quote diverse.\n'
        'Il valore normale è intorno a 1013 hPa. Sotto 1005 circa c\'è bassa pressione, di solito '
        'con tempo instabile o brutto; sopra 1020 circa alta pressione, con tempo stabile e '
        'spesso sereno.\n'
        'Conta anche il cambiamento: un calo rapido spesso annuncia un peggioramento. Molti pescatori '
        'collegano la pressione all\'attività dei pesci; con abbastanza pescate le statistiche '
        'dell\'app potranno dire se vale anche per te.',
  ),
];

/// Mostra in un pannello dal basso la spiegazione dei dati meteo della
/// scheda della pescata.
Future<void> mostraSpiegazioneMeteo(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) {
      final testo = Theme.of(context).textTheme;
      return DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        minChildSize: 0.4,
        maxChildSize: 0.95,
        builder: (context, scorrimento) => ListView(
          controller: scorrimento,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
          children: [
            Text('Cosa significano i dati meteo', style: testo.titleLarge),
            for (final (titolo, spiegazione) in _voci) ...[
              const SizedBox(height: 16),
              Text(titolo, style: testo.titleSmall),
              const SizedBox(height: 4),
              Text(spiegazione),
            ],
          ],
        ),
      );
    },
  );
}
