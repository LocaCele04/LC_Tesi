import 'package:flutter/material.dart';

import '../../models/enums.dart';

// Colori con un significato, uguali in tutta l'app (vedi
// `docs/scelta_architetturale_colori.md`).
//
// La regola: il colore c'è solo dove dice qualcosa. Il resto dell'app resta
// nel verde acqua del tema; qui stanno i colori che distinguono le fasce
// orarie, le scale ordinate (pioggia, temperatura...), le sezioni delle
// schermate e gli obiettivi raggiunti. Sono toni tenui, poco saturi: devono
// alleggerire le pagine, non riempirle.
//
// Le scale ordinate cambiano sempre di luminosità (dal chiaro allo scuro),
// così si leggono anche da chi distingue male i colori.

/// Colore di una fascia oraria: alba corallo, mattina ocra, pomeriggio
/// azzurro, tramonto rosa antico, sera lavanda, notte blu notte. Lo stesso
/// nell'elenco delle pescate (il pallino accanto alla fascia) e nelle
/// statistiche (le barre della fascia oraria).
Color coloreFascia(FasciaOraria fascia) => switch (fascia) {
      FasciaOraria.alba => const Color(0xFFE39A7B),
      FasciaOraria.mattina => const Color(0xFFD9B04A),
      FasciaOraria.pomeriggio => const Color(0xFF6AA6C8),
      FasciaOraria.tramonto => const Color(0xFFCF8A9C),
      FasciaOraria.sera => const Color(0xFF8E7CC3),
      FasciaOraria.notte => const Color(0xFF4A5A8A),
    };

/// [n] colori da [chiaro] a [scuro], a passi uguali.
List<Color> scalaColori(Color chiaro, Color scuro, int n) {
  if (n <= 0) return const [];
  if (n == 1) return [scuro];
  return [for (var i = 0; i < n; i++) Color.lerp(chiaro, scuro, i / (n - 1))!];
}

/// Pioggia: azzurri, chiaro = poca, scuro = molta.
const pioggiaChiara = Color(0xFFBCD6EA);
const pioggiaScura = Color(0xFF245A85);

/// Temperatura dell'aria, dalla classe più fredda alla più calda: dal blu
/// al terracotta passando per un verde salvia e un ocra.
const scalaTemperatura = <Color>[
  Color(0xFF6F9CC6),
  Color(0xFF93BCD4),
  Color(0xFFA9C9A4),
  Color(0xFFE0BB62),
  Color(0xFFE0996B),
  Color(0xFFCF6F4E),
];

/// Classi senza un colore loro (pressione, vento, valori delle condizioni):
/// verde acqua, dal chiaro allo scuro nell'ordine della scala.
const neutroChiaro = Color(0xFFA9D3CB);
const neutroScuro = Color(0xFF2F6F66);

/// Meteo osservato, dal più bello al più brutto: da ocra (sole) a blu
/// grigio (pioggia).
const meteoBello = Color(0xFFE0BB62);
const meteoBrutto = Color(0xFF5F7FA3);

/// Obiettivo raggiunto: verde, con la spunta. Quelli in corso restano
/// verde acqua pallido, così risaltano solo i raggiunti.
const coloreRaggiunto = Color(0xFF4F9A62);
const coloreInCorso = Color(0xFFA9D3CB);

/// Versione più tenue di un colore della mappa, per le barre: i colori della
/// mappa sono pieni, pensati per un tratto sottile su una cartina.
Color attenuato(Color colore) => Color.lerp(colore, Colors.white, 0.25)!;

/// Colore attenuato della categoria [nome] tra i [colori] della mappa
/// (`coloriCategorie`); `null` se la categoria non ha colore.
Color? coloreDiCategoria(String? nome, Map<String, Color> colori) {
  final c = nome == null ? null : colori[nome.trim().toLowerCase()];
  return c == null ? null : attenuato(c);
}

/// Fondo chiarissimo di un colore, per le etichette (es. la categoria).
Color fondoDi(Color colore) => Color.lerp(colore, Colors.white, 0.82)!;

/// Testo leggibile sul fondo di [fondoDi]: lo stesso colore, più scuro.
Color testoDi(Color colore) => Color.lerp(colore, Colors.black, 0.45)!;

/// Icona e colori del titolo di una sezione: l'icona sta in un quadratino
/// colorato, e lo stesso stile si usa nelle schede del menu delle
/// statistiche e nei riquadri dei numeri.
class StileSezione {
  const StileSezione(this.icona, this.colore, this.fondo);

  final IconData icona;
  final Color colore;
  final Color fondo;

  static const verdeAcqua = (Color(0xFF00695C), Color(0xFFD7EFE9));
  static const verde = (Color(0xFF3F7D4E), Color(0xFFDCEFDF));
  static const azzurro = (Color(0xFF2F6E9E), Color(0xFFDCEAF4));
  static const acqua = (Color(0xFF2B7A8C), Color(0xFFD8EDF1));
  static const lavanda = (Color(0xFF6B5AA8), Color(0xFFE9E4F5));
  static const ocra = (Color(0xFF8A6412), Color(0xFFF4EAD3));
  static const corallo = (Color(0xFFA6583A), Color(0xFFF7E3DA));

  /// Stile con [icona] e una coppia (colore, fondo) qui sopra.
  factory StileSezione.di(IconData icona, (Color, Color) tinta) => StileSezione(icona, tinta.$1, tinta.$2);
}

/// L'icona di una sezione nel suo quadratino colorato.
class IconaSezione extends StatelessWidget {
  const IconaSezione(this.stile, {super.key, this.lato = 28, this.raggio = 8});

  final StileSezione stile;
  final double lato;
  final double raggio;

  @override
  Widget build(BuildContext context) => Container(
        width: lato,
        height: lato,
        decoration: BoxDecoration(color: stile.fondo, borderRadius: BorderRadius.circular(raggio)),
        child: Icon(stile.icona, size: lato * 0.6, color: stile.colore),
      );
}

/// Titolo di una sezione: icona colorata e testo. Uguale in tutte le
/// schermate (statistiche, scheda dello spot...).
class TitoloSezione extends StatelessWidget {
  const TitoloSezione(this.testo, this.stile, {super.key, this.primo = false});

  final String testo;
  final StileSezione stile;

  /// Il primo titolo della pagina: meno spazio sopra.
  final bool primo;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(top: primo ? 16 : 32, bottom: 12),
        child: Row(
          children: [
            IconaSezione(stile),
            const SizedBox(width: 10),
            Expanded(child: Text(testo, style: Theme.of(context).textTheme.titleMedium)),
          ],
        ),
      );
}
