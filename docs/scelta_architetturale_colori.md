# Scelta architetturale: i colori dell'interfaccia

## Il problema

Fino alla versione di dicembre 2026 l'app usava un solo colore, il verde acqua del tema (`colorSchemeSeed: Colors.teal`), per tutto: barre delle classifiche, icone del menu, numeri. Le pagine erano ordinate ma piatte, e le statistiche si assomigliavano tutte: la fascia oraria, la pioggia e le categorie avevano le stesse barre, e per capire cosa si stava guardando bisognava leggere ogni riga.

## La regola

**Il colore c'è solo dove dice qualcosa.** Il resto dell'app resta nel verde acqua del tema. I colori sono tenui, poco saturi: devono alleggerire le pagine, non riempirle.

Tutti i colori con un significato stanno in un solo file, `lib/ui/widgets/colori.dart`: le schermate li prendono da lì e non ognuna per conto suo, così lo stesso significato ha lo stesso colore ovunque.

| Cosa | Colori | Dove si vede |
|---|---|---|
| Fasce orarie (`coloreFascia`) | alba corallo, mattina ocra, pomeriggio azzurro, tramonto rosa antico, sera lavanda, notte blu notte | il pallino accanto alla fascia nell'elenco delle pescate; le barre della fascia oraria in Quando |
| Pioggia | azzurri, dal chiaro (nessuna) allo scuro (molta); i giorni dall'ultima pioggia al contrario (ieri scuro) | Quando |
| Temperatura dell'aria (`scalaTemperatura`) | dal blu (freddo) al terracotta (caldo) | Quando |
| Pressione, vento, valori delle condizioni | verde acqua dal chiaro allo scuro, nell'ordine della scala | Quando, Condizioni |
| Meteo osservato | dall'ocra (sereno) al blu grigio (pioggia) | Quando |
| Categorie | i colori della mappa (`coloriCategorie` in `colori_mappa.dart`, calcolati come lì sulle categorie di tutti gli spot), un po' attenuati | Dove: barre delle categorie e degli spot, targhetta della categoria accanto allo spot; l'etichetta della categoria nella scheda dello spot |
| Sezioni (`StileSezione`) | un'icona in un quadratino colorato | titoli delle sezioni, schede del menu delle statistiche, riquadri dei numeri della Panoramica |
| Anni nell'andamento | verde acqua (l'anno più recente), corallo, lavanda, ocra | Panoramica |
| Catture nell'elenco delle pescate | verde acqua se ce ne sono, grigio se zero | Pescate |
| Obiettivi (`coloreRaggiunto`, `coloreInCorso`) | verde con la spunta se raggiunto, verde acqua pallido se in corso | Obiettivi |

## Perché così

* **Scale ordinate sempre dal chiaro allo scuro.** Pioggia, temperatura e le classi delle condizioni cambiano di luminosità oltre che di tinta, così si leggono anche da chi distingue male i colori (lo stesso criterio della mappa, vedi `colori_mappa.dart`). Rosso e verde non si usano mai per dire "male / bene".
* **Un colore, un significato.** Le fasce orarie hanno lo stesso colore nell'elenco delle pescate e nelle statistiche: diventano un codice che si impara una volta. Le categorie hanno lo stesso colore sulla mappa e in Dove.
* **Le categorie possono essere molte.** I colori ben distinguibili sono pochi (la tavolozza della mappa ne ha 8, poi si ripetono): per questo accanto a ogni spot c'è anche il nome della categoria, nella targhetta, e il colore aiuta senza essere l'unico modo per riconoscerla.
* **Elenco delle pescate tutto bianco.** Sono state provate le giornate alternate (bianco e verde acqua, grigio, sabbia, azzurrino): i riquadri tutti bianchi sullo sfondo del tema separano già le giornate, e lasciano il colore ai pallini delle fasce e alle catture.
* **Niente tema scuro**, per ora.

Le alternative sono state confrontate su una tavola di mockup con dati inventati prima di scrivere il codice.
