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

## 4. Altri limiti

* **Fattori sovrapposti**: la stagione si sovrappone al meteo (i periodi senza pioggia cadono spesso in piena estate); anno, specie e categoria aiutano a separarli, ma con filtri stretti i dati si riducono.
* **Pochi dati**: con pochi casi una media è instabile; la media pesata (k = 2) attenua i casi estremi ma non crea informazione che non c'è.
* **Meteo per cella**: i dati Open-Meteo sono riferiti a una cella di circa 2 km; in fondo a una valle stretta pioggia e vento possono essere diversi.
* **Finestre lunghe**: oltre due settimane quasi sempre piove qualcosa, quindi la pioggia cumulata si propone solo su 3, 7 e 14 giorni e il lungo periodo è coperto dai giorni dall'ultima pioggia.
* **Caratteristiche sommate**: con più caratteristiche scelte una cattura che le ha tutte conta più volte (spiegato nell'app).

## 5. Possibili sviluppi

* Una vista *dopo la pioggia, quale categoria rende meglio* (categorie incrociate con i giorni dall'ultima pioggia), o la stessa domanda posta all'assistente IA.
* Annotare nelle pescate le uscite rinunciate per il meteo ridurrebbe il problema della scelta, ma costerebbe fatica al pescatore: per ora non previsto.
