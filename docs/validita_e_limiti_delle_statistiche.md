# Validità e limiti delle statistiche

Nota di lavoro per la tesi (capitolo sulle statistiche, REQ-FUN-20). Raccoglie cosa misurano davvero le statistiche del diario, come si possono usare e quali conclusioni **non** se ne possono trarre.

> I dati dello storico sono personali: qui non compaiono numeri reali, solo la forma dei risultati e degli esempi.

## 1. Dati osservazionali, non sperimentali

Le pescate vengono da un diario, non da un esperimento: nessuno ha scelto a caso quando e dove pescare. Il pescatore decide **quando** uscire e **dove** andare guardando proprio le condizioni che poi le statistiche mettono in relazione con le catture (pioggia, livello dell'acqua, stagione).

Di conseguenza l'effetto del meteo e quello delle scelte del pescatore si **confondono**: una classe meteo con una media alta può dipendere dal meteo, dalle scelte fatte in quel meteo, o da entrambi.

**Esempio.** Nella classifica *Giorni dall'ultima pioggia* la classe *Ieri* ha una media alta. Ma dopo piogge forti il pescatore evita i corsi d'acqua grandi e va nei laterali, che si schiariscono prima, e dopo un temporale spesso non esce affatto. In *Ieri* finiscono quindi soprattutto le piogge moderate e gli spot scelti apposta: la media non dice "dopo la pioggia si pesca meglio", ma "dopo la pioggia, con queste scelte, è andata bene".

## 2. Cosa misurano allora

Le statistiche descrivono **l'esito delle scelte del pescatore nelle varie condizioni**. Per lo scopo dell'app non è un difetto: il diario serve a decidere la prossima uscita, e per decidere serve proprio sapere come sono andate le proprie scelte. Il limite riguarda solo chi volesse ricavarne leggi generali sul comportamento dei pesci.

Le statistiche vanno quindi lette come uno strumento per il pescatore, non come uno studio sui pesci.

## 3. Come si usano

Le statistiche non sostituiscono l'esperienza del pescatore: la **mettono alla prova** sui suoi dati. L'app non pretende di "capire i pesci", ma aiuta a verificare le proprie regole. Gli usi sono tre, ognuno con una sua cautela.

### 3.1 Valutare la propria strategia (l'uso più solido)

Il confronto è affidabile quando si **tiene ferma la condizione e si cambia solo la scelta**. Esempio: "è piovuto ieri, conviene il torrente grande o il laterale?". Con il filtro per categoria si guarda la stessa classe *Ieri* nei due casi; se nei laterali va molto meglio, la regola seguita trova conferma.

Limite: si possono valutare **solo le scelte fatte**. Se dopo piogge forti il torrente grande non è mai stato provato, i dati non dicono com'era (magari andava bene anche lì). Una classe con poche uscite indica **dove mancano dati**, non che lì si pesca male.

### 3.2 Trarre conclusioni sui fattori che incidono (come indizi)

Un andamento come quello dei giorni dall'ultima pioggia (bene il giorno dopo, male dopo 2–3 giorni, di nuovo bene dopo una settimana, male con la siccità) è un indizio forte, perché ha anche una spiegazione fisica (piena e torbidità, poi acqua che si schiarisce, poi acqua bassa e limpida). Per fidarsi di più di un indizio:

* deve **ripetersi con i filtri** (per anno, per categoria, per specie): se regge in sottogruppi diversi è difficile che sia un caso o un effetto della stagione;
* deve avere una **spiegazione plausibile**;
* la **differenza tra le classi deve essere netta**: una media più che doppia è un segnale, due medie che differiscono di pochi decimi no.

Non si arriva a dire che un fattore *causa* le catture, ma si può dire che "nelle mie condizioni questo fattore conta".

### 3.3 Imparare cose che non si sapevano

È il pregio vero di anni di diario. L'esperienza dà al pescatore delle convinzioni, e i dati possono confermarle o smentirle: scoprire che una fascia oraria preferita rende poco, o che la pressione in calo conta meno di quanto si pensava, è un'informazione che a memoria non si avrebbe.

## 4. Il voto su come si è pescato e la stima corretta

*Funzionalità progettata, da realizzare. I numeri degli esempi sono di fantasia.*

### 4.1 Il problema: la forma del pescatore

Le catture di un'uscita dipendono dalle condizioni (meteo, acqua, stagione) ma anche da **come si è pescato**: in una giornata con condizioni cattive, pescando bene si può prendere più che in una giornata ottima pescando male. Finché il diario registra solo le catture, la forma del giorno è **rumore** che si mescola all'effetto delle condizioni.

Con molte uscite il rumore in parte si compensa, perché le giornate storte e quelle ispirate si distribuiscono più o meno a caso tra le classi. Ma la compensazione è lenta, e con i filtri (una specie, una categoria, un anno) le uscite si riducono.

### 4.2 Il voto

Per ogni pescata il pescatore può indicare, facoltativamente, **come ha pescato**: *male*, *normale* o *bene*.

Il criterio è uno solo e va tenuto costante: il voto esprime la **distanza tra le catture fatte e quelle che il pescatore immagina avrebbe potuto fare quel giorno senza commettere errori** (pesci persi o slamati, punti saltati o battuti male, esca o tecnica sbagliata). Non misura quindi le catture in assoluto, ma il rapporto tra il risultato e il potenziale della giornata:

* un cappotto in una giornata in cui non c'era niente da prendere, senza errori, è un *bene*;
* dieci pesci in una giornata in cui, senza errori, se ne sarebbero presi venti sono un *male*;
* *normale* è la giornata in cui si è preso più o meno quello che la giornata offriva.

È questo che dà senso alla correzione: *male* significa letteralmente "potevo prenderne di più", e correggere le catture verso l'alto traduce in numeri il giudizio del pescatore. Il giudizio personale entra così **direttamente** nel numero delle catture usato dalla stima, ed è per questo che deve seguire sempre lo stesso criterio.

Le pescate già nello storico non hanno voto (a posteriori non si ricorda) e restano senza: il dato si accumula dalle stagioni successive.

### 4.3 Correzione, non peso

Il voto non cambia quanto una pescata *conta* nella media (un peso), ma **quanto vale** (una correzione): le catture si riportano a quelle di una giornata pescata "normalmente".

* molti pesci pescando male: la giornata valeva ancora di più, le catture si correggono verso l'alto;
* molti pesci pescando bene: una parte del merito è del pescatore, si correggono verso il basso.

### 4.4 Il calcolo

Media generale di tutte le uscite: 3 catture. Uscite votate: *bene* 20 uscite e 100 catture, *normale* 20 e 60, *male* 20 e 30.

1. **Media di ogni voto, pesata verso la media generale** (la stessa formula della stima, con k = 10 uscite "tipiche"):
   * bene: (100 + 10 × 3) / (20 + 10) = 4,33
   * normale: (60 + 30) / 30 = 3
   * male: (30 + 30) / 30 = 2
2. **Fattore** = media generale / media del voto: bene 0,69, normale 1, male 1,5.
3. **Catture equivalenti** = catture × fattore: 6 pesci pescando bene valgono 4,1; pescando male 9; senza voto restano 6 (fattore 1).
4. **Stima delle classifiche** (spot, categorie, fasce, meteo): la stessa media pesata di sempre (k = 2), calcolata sulle catture equivalenti.

**Perché k = 10.** Con una sola giornata *bene* da 12 pesci, la media semplice darebbe un fattore 3 / 12 = 0,25: ogni futura giornata *bene* ridotta a un quarto per colpa di un solo giorno. Con k = 10 la media diventa (12 + 30) / 11 = 3,8 e il fattore 0,79. All'inizio i fattori restano vicini a 1 e quasi non correggono; man mano che i voti aumentano le uscite "tipiche" pesano sempre meno e i fattori si avvicinano a quelli reali. Così la correzione è attiva da subito, senza soglie né interruttori. Il k è più alto di quello delle classifiche (2) perché un fattore sbagliato sposta **tutte** le pescate con quel voto, non una sola classe.

Si usa la media pesata due volte con lo stesso significato: con pochi dati, fidarsi della media generale; con molti, dei dati.

### 4.5 Dove si vede

* **Solo nella stima.** La stima, che decide l'ordine delle classifiche, è calcolata sulle catture equivalenti; la riga sotto mostra sempre i **dati reali** (catture, uscite, media). Una grande differenza tra stima e media reale è essa stessa un'informazione: in quella classe si è pescato particolarmente bene o male.
* **Nella classifica "Come ho pescato"**, che mostra la media per voto e quindi i fattori in uso: dice quanto conta la forma del pescatore rispetto alle condizioni.
* Una riga sotto le classifiche indica su quante uscite votate si basa la correzione.

### 4.6 Fattori fissi o calcolati, e su quali pescate

**Calcolati, non fissi.** Fattori scelti a mano (es. *male* × 1,3) funzionerebbero da subito e sarebbero semplici, ma sarebbero un'ipotesi del pescatore presentata come risultato: se sbagliati, sposterebbero tutte le classifiche senza che nessuno se ne accorga, e la domanda "quanto conta come pesco?" non avrebbe più risposta. I fattori calcolati invece la **misurano**.

**Su tutto lo storico, non sul filtro.** I fattori si ricalcolano a ogni nuova pescata votata, ma sempre su tutte le pescate votate, qualunque filtro sia scelto:

* con i filtri le pescate votate di ogni gruppo sarebbero poche e i fattori instabili;
* la forma è una caratteristica del pescatore più che dello spot o della specie (ipotesi ragionevole, da dichiarare);
* la stessa pescata vale le stesse catture equivalenti in ogni vista, quindi le classifiche restano confrontabili.

### 4.7 Valore e limiti

Con il voto la stima acquista molto significato: non è più solo "media prudente", ma una stima di come sarebbe andata **a parità di modo di pescare**, cioè più vicina all'effetto delle condizioni, che è quello che il pescatore vuole sapere. Restano dei limiti:

* il voto è **soggettivo**: il potenziale della giornata è immaginato dal pescatore, e lo immagina **dopo** aver visto il risultato, quindi tende a farsi influenzare (dopo un cappotto viene da pensare di aver pescato male, dopo una gran giornata di aver pescato bene); il voto vale quanto è onesto e costante il giudizio;
* tre livelli sono una scala **grossolana**;
* la correzione presume che la forma agisca in proporzione (pescare bene vale la stessa percentuale in più ovunque);
* le prime pescate votate saranno tutte della stessa stagione, quindi all'inizio i fattori possono riflettere la stagione più che la forma (la media pesata attenua l'effetto);
* la correzione **non risolve la scelta** di dove e quando uscire (sezione 1): riduce il rumore della forma, non gli errori sistematici.

## 5. Altri limiti

* **Fattori sovrapposti**: la stagione si sovrappone al meteo (i periodi senza pioggia cadono spesso in piena estate); anno, specie e categoria aiutano a separarli, ma con filtri stretti i dati si riducono.
* **Pochi dati**: con pochi casi una media è instabile; la media pesata (k = 2) attenua i casi estremi ma non crea informazione che non c'è.
* **Meteo per cella**: i dati Open-Meteo sono riferiti a una cella di circa 2 km; in fondo a una valle stretta pioggia e vento possono essere diversi.
* **Finestre lunghe**: oltre due settimane quasi sempre piove qualcosa, quindi la pioggia cumulata si propone solo su 3, 7 e 14 giorni e il lungo periodo è coperto dai giorni dall'ultima pioggia.
* **Caratteristiche sommate**: con più caratteristiche scelte una cattura che le ha tutte conta più volte (spiegato nell'app).

## 6. Possibili sviluppi

* Una vista *dopo la pioggia, quale categoria rende meglio* (categorie incrociate con i giorni dall'ultima pioggia), o la stessa domanda posta all'assistente IA.
* Annotare nelle pescate le uscite rinunciate per il meteo ridurrebbe il problema della scelta, ma costerebbe fatica al pescatore: per ora non previsto.
