# Specifica dei Requisiti Software (SRS)

**Progetto:** Diario di pesca
**Studente:** Celeste Locatelli  
**Matricola:** 1092641  
**Email:** c.locatelli60@studenti.unibg.it 

---

## 1. Introduzione

### 1.1 Obiettivo
* Stesura di un documento contenente tutti i requisiti funzionali, non funzionali e di sistema. Sono previste anche modifiche durante il ciclo di vita del progetto man mano che la comprensione del sistema aumenta.
Documento rivolto a tutti gli utenti interessati alla futura implementazione dell'app e che desiderano proporre idee per dare forma migliore al progetto.
Documento utile anche ai relatori di tesi per comprendere quale potrebbe essere il risultato finale.

### 1.2 Scopo del Sistema
* Realizzazione di un'applicazione per dispositivi mobili, strumento indirizzato a pescatori dilettanti per tenere traccia della propria carriera alieutica attraverso il salvataggio di informazioni rilevanti, con particolare attenzione ai luoghi di pesca (spot e tratti percorsi).

### 1.3 Definizioni, Acronimi e Abbreviazioni
* **SRS**: Software Requirements Specification (Specifica dei Requisiti Software).
* **Categoria**: raggruppamento di spot scelto dall'utente, simile a una cartella (es. la valle di appartenenza come *Val Torba*, oppure una zona come *Fondopiano*). Ogni spot appartiene a una sola categoria.
* **Ambiente**: tipologia del corso o specchio d'acqua di uno spot (es. torrente, fiume, lago, mare), definibile dall'utente.
* **Condizione**: aspetto della pescata che il pescatore vuole registrare, scelto da un elenco di valori (es. *Livello*: secca, magra, normale, morbida, piena; *Meteo*; per il mare *Stato del mare*). Condizioni e valori sono definiti dall'utente; ogni condizione è collegata agli ambienti per cui ha senso.
* **Valore di condizione**: uno dei valori ammessi di una condizione, con una posizione nella scala della condizione (es. *Morbida* viene dopo *Normale* nel Livello).
* **Spot**: luogo di pesca identificato da un nome, appartenente a una categoria, caratterizzato da un ambiente e da un tracciato geografico (tratto) che ne delimita l'estensione lungo il corso d'acqua.
* **Tratto**: sequenza ordinata di coordinate geografiche (polilinea) che rappresenta il percorso fisico di uno spot (o di un divieto) lungo il torrente, analoga ai tracciati salvati in Google Earth.
* **Divieto**: tratto di corso d'acqua in cui la pesca è vietata (es. a valle di un incubatoio), con un nome ed eventuali note. Non è uno spot: si vede solo sulla mappa, come riferimento durante la scelta e il disegno degli spot.
* **Pescata**: attività di pesca svolta in un singolo spot in una certa data e fascia oraria, con le condizioni registrate (es. meteo, livello dell'acqua), la temperatura dell'acqua, il riepilogo delle catture, le esche utilizzate, le foto ed eventuali note. Un'uscita in cui si visitano più spot si registra come più pescate, una per spot.
* **Riepilogo specie**: numero di esemplari di una specie catturati in una pescata, eventualmente suddiviso per caratteristica (es. 12 trote, di cui 3 "over 30"). L'app non registra i singoli pesci catturati ma solo questi totali.
* **Caratteristica**: aspetto che il pescatore vuole evidenziare per una specie, definito da lui nelle impostazioni (es. un colore, una misura come "over 35", un peso). Ogni caratteristica appartiene a una sola specie.
* **Cattura memorabile**: singola cattura che il pescatore vuole ricordare, associata a una pescata, con specie, una o più foto, esca usata e caratteristiche soddisfatte. È già conteggiata nel riepilogo specie della pescata.
* **Esca**: esca o artificiale presente nel catalogo personale del pescatore, selezionabile nelle pescate e nelle catture memorabili.
* **Obiettivo**: quantità di catture da raggiungere nell'anno solare per una specie, eventualmente limitata a una sua caratteristica.
* **Pianificazione**: pescata futura prevista in uno spot, in una data e fascia oraria.
* **MoSCoW**: tecnica di prioritizzazione dei requisiti (Must have, Should have, Could have, Won't have) utilizzata in questo documento per classificare ogni requisito.

### 1.4 Riferimenti
* Foglio di calcolo Google attualmente in uso dall'utente per il tracciamento di pescate, catture e pianificazione. (non disponibile pubblicamente, dati personali)

### 1.5 Panoramica del Documento
* Il documento è strutturato in tre parti principali: la sezione 2 fornisce una descrizione generale del prodotto, del contesto d'uso e dei vincoli generali; la sezione 3 elenca in dettaglio i requisiti di sistema, funzionali, di progettazione e gli attributi di qualità, ciascuno classificato secondo il metodo MoSCoW per orientare le priorità di sviluppo nelle fasi successive del progetto.

---

## 2. Descrizione Generale

### 2.1 Prospettiva del Prodotto
* Il sistema è un'applicazione mobile autonoma (standalone), priva di un back-end proprio: tutti i dati dell'utente (spot, pescate, catture memorabili, foto, pianificazione) sono persistiti localmente sul dispositivo tramite un database embedded. Le uniche interazioni con servizi esterni di terze parti sono: la lettura di previsioni e dati meteo storici da un servizio meteo pubblico tramite API REST (Open-Meteo), la lettura dell'altitudine dei punti degli spot da un modello del terreno pubblico (Open Topo Data, di riserva Open-Meteo) e la lettura delle tessere della mappa. Il backup è un archivio ZIP (copia del database e foto) che l'utente salva, solo su sua richiesta esplicita, dove sceglie: nella memoria del telefono o, tramite la finestra di sistema per il salvataggio dei file, sul proprio Google Drive; l'app non comunica direttamente con Google Drive. In futuro si potrebbe aggiungere un assistente AI per effettuare ricerche sui dati.

### 2.2 Funzionalità Principali del Prodotto
* Gestione degli spot di pesca, organizzati in categorie, con relativo tracciato geografico (tratto) disegnabile manualmente sulla mappa dell'app.
* Registrazione delle pescate, con data, fascia oraria, spot, condizioni personalizzabili (meteo, livello, trasparenza…), temperatura dell'acqua, riepilogo delle catture per specie ed esche utilizzate.
* Allegato di fotografie alle pescate, alle catture memorabili e alle esche, con compressione automatica per contenere lo spazio occupato.
* Registrazione delle catture memorabili, consultabili in un'apposita sezione.
* Definizione di caratteristiche personalizzate per ciascuna specie di pesce.
* Definizione di condizioni personalizzate e dei loro valori, collegate agli ambienti, per adattare l'app a qualsiasi tipo di pesca.
* Visualizzazione di statistiche e riepiloghi (per spot, per periodo, per specie) a partire dallo storico registrato.
* Pianificazione delle uscite future e degli obiettivi annuali.
* Consultazione delle previsioni meteo per uno spot, tramite chiamata diretta a un servizio meteo esterno.
* Archiviazione automatica dei dati meteo storici di ogni pescata (pioggia dei giorni precedenti, temperature, pressione, vento), per le statistiche.
* Backup e ripristino manuale di tutti i dati in un file, salvabile anche su Google Drive.

### 2.3 Caratteristiche degli Utenti
* **Utente singolo (proprietario dei dati)**: pescatore amatoriale con competenze tecniche informatiche di livello medio-basso; l'utilizzo dell'app avviene esclusivamente al termine della pescata. Non sono previsti ruoli multipli né gestione di permessi differenziati, trattandosi di un'applicazione a singolo utente e a dati esclusivamente personali.

### 2.4 Vincoli Generali
* L'applicazione deve funzionare in modalità completamente offline per tutte le funzionalità che non richiedono esplicitamente un dato esterno (consultazione meteo, tessere della mappa non ancora salvate, eventuali ricerche AI; il backup funziona offline, salvo il caricamento su Google Drive che esegue la sua app); inserimento di pescate, catture memorabili, foto e consultazione dei dati storici devono essere disponibili anche in assenza di connettività.
* Nessun costo ricorrente per servizi esterni: le API e i servizi di terze parti impiegati devono rientrare nei piani gratuiti disponibili, essendo un progetto personale/di tesi senza budget dedicato.
* Compatibilità cross-platform Android/iOS tramite un'unica base di codice.
* Occupazione di spazio su disco contenuta nel tempo, anche con uno storico pluriennale di foto e dati (vedi [INT-SW-03] relativo alla compressione immagini).

### 2.5 Assunzioni e Dipendenze
* Si assume la disponibilità di un servizio meteo pubblico gratuito, consultabile via API REST senza chiave, che fornisca sia previsioni sia dati storici. Il servizio scelto è **Open-Meteo** (piano gratuito per uso non commerciale, 10.000 richieste al giorno, dati con licenza CC BY 4.0 che richiede di citare la fonte nell'app). Il piano gratuito non garantisce la disponibilità: l'app deve tollerare che il servizio non risponda.
* Si assume la disponibilità di provider di tile mappa gratuiti (es. OpenStreetMap) per la visualizzazione cartografica.
* Si assume l'uso su dispositivo singolo per utente: non è previsto, nella versione base, un meccanismo di sincronizzazione multi-dispositivo o backup automatico su cloud.
* Per conservare il backup fuori dal telefono si assume che l'utente disponga di uno spazio cloud raggiungibile dalla condivisione di Android (es. l'app Google Drive installata), oppure che copi il file altrove; l'app non richiede un account Google.

---

## 3. Requisiti Specifici

> **Nota di compilazione:** Ciascun requisito deve essere univoco, verificabile e classificato tramite il metodo **MoSCoW** (Must have, Should have, Could have, Won't have). Per coerenza con la classificazione, i requisiti *Must have* usano "deve", i *Should have* "dovrebbe", i *Could have* "potrebbe".

### 3.1 Requisiti di sistema (in aggiornamento)

#### 3.1.1 Interfaccia Utente
* **[INT-UI-01]** - *Must have*: L'app deve fornire una schermata mappa interattiva che mostri gli spot come tratti colorati sovrapposti a una cartografia di base, con possibilità di zoom, ricerca per nome spot e apertura di una scheda di dettaglio al tocco di un tratto.
* **[INT-UI-02]** - *Should have*: L'app dovrebbe fornire una modalità di disegno guidato di un nuovo tratto direttamente sulla mappa (selezione punto di partenza, punti intermedi, punto di arrivo, conferma e assegnazione nome).
* **[INT-UI-03]** - *Could have*: L'app potrebbe offrire una vista satellitare alternativa alla cartografia standard, selezionabile dall'utente.
* **[INT-UI-04]** - *Could have*: L'app potrebbe offrire una vista a carosello per consultare le catture memorabili.

#### 3.1.2 Interfaccia Hardware
* **[INT-HW-01]** - *Must have*: L'app deve poter accedere alla fotocamera e/o alla galleria del dispositivo per l'acquisizione e l'allegazione di fotografie a pescate, catture memorabili ed esche.

#### 3.1.3 Interfaccia Software
* **[INT-SW-01]** - *Must have*: L'app deve integrare una libreria di database locale embedded (SQLite) per la persistenza strutturata di spot, pescate, catture memorabili, esche, specie, obiettivi e pianificazione, senza dipendenza da un database server remoto.
* **[INT-SW-02]** - *Must have*: L'app deve integrare una libreria di mappa client-side (es. flutter_map) in grado di visualizzare tile di provider cartografici gratuiti e di renderizzare tracciati geografici (polilinee) e marker.
* **[INT-SW-03]** - *Should have*: L'app dovrebbe integrare una libreria di compressione/ridimensionamento immagini lato client, applicata automaticamente al salvataggio di ogni fotografia.

#### 3.1.4 Interfaccia di Comunicazione
* **[INT-COM-01]** - *Must have*: L'app deve poter effettuare richieste HTTPS in sola lettura verso un'API meteo pubblica, inviando le coordinate dello spot selezionato e ricevendo le condizioni meteo previste o i dati meteo storici, senza che tale comunicazione richieda un server applicativo proprio.
* **[INT-COM-02]** - *Won't have*: L'app non prevede, nella versione base, comunicazioni verso un server applicativo proprio né sincronizzazione automatica o continua dei dati verso servizi cloud. L'unico trasferimento di dati personali verso il cloud è il backup manuale, quando l'utente sceglie di salvarlo su un servizio cloud (vedi [INT-COM-03]); all'assistente va solo il testo delle domande, che contiene dati personali solo se l'utente ve li scrive (vedi [INT-COM-04]).
* **[INT-COM-03]** - *Won't have*: L'app non comunica direttamente con le API di Google Drive. Il file di backup si consegna con la condivisione di Android (tra le destinazioni c'è "Salva su Drive" quando l'app Google Drive è installata) e si sceglie per il ripristino con la finestra di sistema (Storage Access Framework), che mostra anche le cartelle di Google Drive: il caricamento e il download li esegue l'app Google Drive. Così l'app non gestisce account, autorizzazioni OAuth 2.0 e credenziali (vedi `scelta_architetturale_backup_e_ripristino.md`).
* **[INT-COM-04]** - *Could have*: Per l'assistente (REQ-FUN-22) l'app può effettuare richieste HTTPS verso l'API di Gemini di Google, con la chiave dell'utente. Si inviano solo la domanda, la descrizione delle tabelle e i nomi del catalogo (specie, caratteristiche, ambienti, condizioni); mai i dati delle pescate, i nomi di spot e categorie, le coordinate o i risultati. Le scelte sono descritte in `scelta_architetturale_assistente_ai.md`.
* **[INT-COM-05]** - *Could have*: Per l'altitudine degli spot ([REQ-FUN-23]) l'app può effettuare richieste HTTPS in sola lettura verso il servizio pubblico di Open Topo Data (modello EU-DEM a 25 m, senza chiave, al massimo 100 punti per richiesta e 1000 richieste al giorno) e, di riserva, verso l'API dell'altitudine di Open-Meteo. Si inviano solo coordinate, una richiesta per spot, e solo la prima volta.

#### 3.1.5 Requisiti di Prestazione
* **[REQ-PERF-01]** - *Should have*: Il caricamento della schermata mappa, con l'intero insieme di tratti dell'utente visualizzati, dovrebbe completarsi in meno di 2 secondi su dispositivo di fascia media, per uno storico fino a qualche centinaio di spot.
* **[REQ-PERF-02]** - *Should have*: Le query di consultazione dello storico (es. filtro pescate per spot o per periodo, calcolo statistiche di riepilogo) dovrebbero restituire un risultato in meno di 1 secondo, anche con alcune migliaia di pescate accumulate nel tempo.

---

### 3.2 Requisiti Funzionali

#### 3.2.1 Gestione Spot

* **[REQ-FUN-01]** - *Must have*
  * **Descrizione**: Il sistema deve permettere la creazione di un nuovo spot disegnando manualmente il relativo tratto sulla mappa.
  * **Input**: Sequenza di punti selezionati dall'utente sulla mappa (punto di partenza, punti intermedi, punto di arrivo); nome, categoria e ambiente assegnati allo spot al termine del disegno.
  * **Elaborazione**: Validazione che nome, categoria e ambiente siano stati indicati e che il tratto abbia almeno un punto prima del salvataggio (anche modificando uno spot rimasto senza punti: uno spot senza punti non compare sulla mappa e non ha meteo); calcolo automatico della lunghezza del tratto in metri quando ha almeno due punti. Uno spot con un solo punto (es. una pozza) è ammesso e compare sulla mappa come segnaposto; i punti si possono spostare, inserire tra due esistenti ed eliminare, con la possibilità di annullare.
  * **Output / Risposta**: Nuovo spot salvato e visualizzato sulla mappa; messaggio di conferma del salvataggio.

* **[REQ-FUN-23]** - *Could have*
  * **Descrizione**: Il sistema potrebbe mostrare nella scheda dello spot la sua altitudine sul livello del mare, calcolata dal tratto disegnato.
  * **Input**: I punti del tratto; non si scrive a mano, come la lunghezza.
  * **Elaborazione**: Appena il tratto è disegnato (o i punti cambiano) il modulo dello spot calcola l'altitudine e la mostra sotto la lunghezza; salvando lo spot si salva anche lei, uscendo senza salvare va persa. Se il modulo non è riuscito a calcolarla (es. senza internet), la calcola la scheda dello spot quando si apre. Per il calcolo l'app prende un punto ogni 50 m circa lungo il tratto, inizio e fine compresi (al massimo 20), e per ognuno chiede al modello del terreno la quota del punto e di quattro punti a 40 m verso nord, sud, est e ovest, tenendo la più bassa: un torrente scorre in fondo a una valle spesso stretta, e un punto disegnato sulla sponda o una cella del modello che prende il versante darebbero decine di metri in più. L'altitudine è la mediana di questi valori, che un punto sbagliato non sposta. La fonte è il modello EU-DEM a 25 m (Open Topo Data); se non risponde si usa il Copernicus DEM a 90 m di Open-Meteo. Il risultato si salva e non si richiede più.
  * **Output**: "circa 820 m (da 790 a 850)", con la minima e la massima lungo il tratto (solo la quota per uno spot di un punto) e la fonte; una volta calcolata compare anche nel pannello che si apre toccando lo spot sulla mappa, che non la calcola; senza internet "non calcolata: serve internet" con il pulsante per riprovare.

* **[REQ-FUN-02]** - *Should have*
  * **Descrizione**: Il sistema dovrebbe permettere la modifica dei dati descrittivi di uno spot esistente (nome, categoria, ambiente, difficoltà, accessibilità, ostacoli, link parcheggio, note, voto) e del suo tratto.
  * **Input**: Selezione di uno spot esistente e nuovi valori per i campi modificabili.
  * **Output**: Scheda dello spot aggiornata con i nuovi valori; la rinomina dello spot si propaga a pescate, pianificazioni e coordinate collegate.

* **[REQ-FUN-03]** - *Could have*
  * **Descrizione**: Il sistema potrebbe permettere di visualizzare la mappa con diverse viste: colore dei tratti in base allo stato (spot in cui si è pescato o mai visitati), al voto, all'ambiente, alla categoria, alla difficoltà o all'accessibilità, e di filtrare gli spot mostrati.
  * **Input**: Selezione del tipo di vista e dei filtri (stato, ambienti, categorie, visibilità dei divieti).
  * **Output**: Modifica dei colori dei tratti sulla mappa e legenda dei soli valori presenti; i colori di ambienti e categorie restano gli stessi quando se ne aggiungono di nuovi.

* **[REQ-FUN-18]** - *Should have*
  * **Descrizione**: Il sistema dovrebbe permettere di registrare, modificare ed eliminare i divieti, disegnandone il tratto sulla mappa come per gli spot, e di visualizzarli sulla mappa in modo riconoscibile e indipendente dalla colorazione scelta per gli spot.
  * **Input**: Nome del divieto, note facoltative, sequenza di punti selezionati sulla mappa.
  * **Elaborazione**: Validazione che il nome non sia vuoto e che il tratto contenga almeno un punto. Più divieti possono avere lo stesso nome. I divieti non compaiono tra gli spot, nelle pescate e nelle statistiche.
  * **Output**: Divieto salvato e visualizzato sulla mappa; eliminandolo spariscono anche i suoi punti.

* **[REQ-FUN-19]** - *Strumento di sviluppo (non nella versione distribuita)*
  * L'import nell'app dei dati raccolti prima del suo utilizzo (storico personale) è uno strumento di migrazione dei dati per lo sviluppatore: legge un file JSON preparato a partire dallo storico (formato `diario-pesca-import`), lo controlla e ne importa spot, divieti e pescate solo in un diario vuoto. La voce *Importa dati* compare solo nell'app avviata in modalità debug (`flutter run`) e non nella versione distribuita: gli altri utenti non hanno uno storico in quel formato e trasferiscono i dati con il backup ([REQ-FUN-14], [REQ-FUN-15]). Resta come rete di sicurezza finché il backup non è stato usato a lungo; il file dello storico contiene dati personali e non entra nel repository.

* **[REQ-FUN-04]** - *Should have*
  * **Descrizione**: Il sistema dovrebbe permettere all'utente di creare, rinominare ed eliminare categorie, che funzionano come cartelle per gli spot (es. una valle laterale, oppure un tratto di fiume come *basso corso*).
  * **Elaborazione**: Una categoria che contiene spot non può essere eliminata così com'è: eliminandola, l'app chiede in quale altra categoria spostarne gli spot e fa le due operazioni insieme. Le categorie si gestiscono dalla schermata *Cataloghi*, che mostra quanti spot ha ognuna; toccando una categoria (o un ambiente) si apre l'elenco dei suoi spot, da cui si apre il modulo di ciascuno.
  * **Output**: Possibilità di assegnare uno o più spot a una categoria e di spostarli da una categoria all'altra.

* **[REQ-FUN-05]** - *Should have*
  * **Descrizione**: L'utente dovrebbe poter aggiungere un nuovo ambiente a quelli già presenti di base (fiume, lago, mare, torrente) e poi usarlo quando definisce nuovi spot.
  * **Input**: Inserimento del nome del nuovo ambiente.
  * **Elaborazione**: Il nome non può essere vuoto né coincidere, anche solo a meno di maiuscole e minuscole, con un ambiente già presente. Un ambiente può essere rinominato (il nuovo nome si applica a tutti i suoi spot) ed eliminato solo se nessuno spot lo usa.
  * **Output**: Elenco più vasto tra cui scegliere per indicare il tipo di spot.

#### 3.2.2 Gestione Pescate e Catture

* **[REQ-FUN-06]** - *Must have*
  * **Descrizione**: Il sistema deve permettere la registrazione di una nuova pescata, comprensiva di data, fascia oraria, spot frequentato e specie cercate; facoltativamente le condizioni previste per l'ambiente dello spot (es. meteo, livello, trasparenza, fondo, vedi [REQ-FUN-16]), la temperatura dell'acqua e note libere. La temperatura dell'aria non si inserisce: la fornisce il meteo scaricato ([REQ-FUN-17]).
  * **Input**: Data, fascia oraria, spot selezionato dall'elenco degli spot esistenti (con possibilità di crearne uno al momento: come dalla mappa, prima si disegna il tratto e poi si compilano i dati), una o più specie cercate (scelte con un tocco o scritte al momento), un valore per ciascuna condizione che si vuole compilare, dati facoltativi e note testuali.
  * **Elaborazione**: Lo spot è obbligatorio: una pescata nuova non può essere salvata senza spot, e a una pescata esistente non si può togliere lo spot. Fa eccezione solo una pescata il cui spot è stato eliminato (vedi [REQ-DES-07]), che resta modificabile anche senza spot.
    * Le **specie cercate** servono alle statistiche: una pescata conta per una specie se la si cercava o la si è presa, così un cappotto pesa solo sulle specie cercate e un'uscita al mare non tocca le statistiche della trota. Ne va indicata almeno una. Per non rallentare la registrazione, in una pescata nuova l'app le propone quando si sceglie lo spot: quelle dell'ultima pescata nello stesso spot (fino alla data della pescata) oppure, per uno spot dove non si è ancora pescato, quelle dell'ultima pescata in uno spot della stessa categoria; senza pescate precedenti non propone nulla. La proposta si cambia con un tocco. Cambiando spot la proposta del nuovo spot sostituisce le specie scelte, senza chiedere (se per il nuovo spot non c'è proposta restano quelle scelte); cambiando la data si aggiorna solo se l'utente non le ha scelte a mano. Una pescata già salvata tiene le sue.
    * Per le pescate registrate prima di questa funzione (e per lo storico importato) le specie cercate sono state ricavate una volta sola: quelle prese almeno una volta nel loro spot.
    * Facoltativamente il pescatore indica **come ha pescato**: *male*, *normale* o *bene*. Il voto non riguarda quante catture ha fatto, ma la distanza tra le catture fatte e quelle che la giornata permetteva senza errori (pesci persi, punti saltati, esca sbagliata): un cappotto senza errori in una giornata morta è *bene*. Toccando di nuovo il voto scelto lo si toglie. Le pescate già registrate restano senza voto. Il voto può correggere la stima delle statistiche, se si accende la correzione sperimentale ([REQ-FUN-20]).
    * Facoltativamente indica anche **quanto ha pescato il tratto**: *poco*, *in parte* o *tutto* (quanta parte del tratto ha battuto, o quanto tempo ci ha passato). Serve alle statistiche: una pescata breve conta meno come uscita ([REQ-FUN-20]). Toccando di nuovo la scelta fatta la si toglie; le pescate già registrate restano senza.
  * **Output**: Nuova pescata salvata e consultabile nello storico; lo spot risulta visitato (battuto).

* **[REQ-FUN-07]** - *Must have*
  * **Descrizione**: Il sistema deve permettere di registrare, all'interno di una pescata, il riepilogo delle catture per specie e di allegare foto alla pescata.
  * **Input**: Una o più coppie specie–quantità; per ciascuna specie, facoltativamente, la quantità di esemplari che soddisfano ogni caratteristica personale definita per quella specie; foto acquisite da fotocamera o selezionate da galleria.
  * **Elaborazione**: Ogni specie cercata ha la sua riga delle catture (vedi [REQ-FUN-06]), da completare con il solo totale: compare con la proposta che segue la scelta dello spot e quando si aggiunge una specie cercata a mano, e sparisce, se ancora vuota, quando la specie si toglie; una riga lasciata senza catture non viene salvata, e per quella specie la pescata risulta senza catture. Verifica che ogni specie compaia al massimo una volta nella pescata e che la quantità di ogni caratteristica non superi il totale della specie. Ridimensionamento e compressione delle foto prima del salvataggio su file system; generazione di un'anteprima (thumbnail) per la visualizzazione in elenco; salvataggio del percorso del file immagine come riferimento, senza memorizzare il file binario nel database.
  * **Output / Risposta**: Riepiloghi e foto salvati e associati alla pescata, con foto e anteprime consultabili nella scheda.

* **[REQ-FUN-08]** - *Should have*
  * **Descrizione**: Il sistema dovrebbe permettere all'utente di inserire, durante la registrazione di una pescata o in un secondo momento modificandola, una o più catture memorabili legate a quella pescata.
  * **Input**: Pescata di riferimento (da cui derivano data e spot), una o più foto, specie, esca usata e caratteristiche soddisfatte tra quelle definite per la specie.
  * **Elaborazione**: Ridimensionamento e compressione delle fotografie come in [REQ-FUN-07]. La cattura memorabile è una delle catture già contate nel riepilogo della pescata e non ne modifica i conteggi (vedi [REQ-DES-06]): la specie si sceglie tra quelle catturate nella pescata, l'esca tra quelle usate nella pescata, le caratteristiche tra quelle contate per quella specie. Le memorabili di una specie non possono essere più delle sue catture, e lo stesso vale per ogni caratteristica. La cattura memorabile si salva insieme alla pescata; dalla sua scheda si può anche modificare o eliminare da sola.
  * **Output / Risposta**: Cattura memorabile salvata e associata alla pescata, visibile in un'apposita sezione delle statistiche insieme alle altre catture da ricordare (vedi [INT-UI-04]).

* **[REQ-FUN-09]** - *Could have*
  * **Descrizione**: Il sistema potrebbe permettere di gestire un catalogo delle esche utilizzate, utile per ricerche filtrate delle pescate o per statistiche (es. in quante pescate questa stagione ho usato la gomma). Non si registra la quantità di catture per ciascuna esca: sarebbe troppo dettagliato, poco rilevante e rallenterebbe molto la registrazione delle pescate.
  * **Input**: Nome esca, descrizione (es. amo adottato, lunghezza, peso), foto (opzionale).
  * **Elaborazione**: Le informazioni di un'esca sono sempre modificabili; in una pescata si possono selezionare più esche, con possibilità di crearne una al momento. Il catalogo (schermata *Cataloghi*) mostra in quante pescate è stata usata ogni esca: un'esca mai usata si può eliminare, una già usata si può solo **nascondere**, così non compare più nei moduli ma resta nelle pescate in cui è stata usata e si può mostrare di nuovo. Lo stesso vale per specie e caratteristiche.
  * **Output / Risposta**: Catalogo esche.

#### 3.2.3 Pianificazione

* **[REQ-FUN-10]** - *Could have*
  * **Descrizione**: Il sistema potrebbe permettere la pianificazione di pescate future (spot, data, fascia oraria, note), in analogia al piano di battaglia oggi tenuto sul foglio di calcolo.
  * **Input**: Spot, data, fascia oraria e note per l'uscita pianificata.
  * **Output**: Elenco delle uscite pianificate, convertibili in pescata registrata una volta svolte.

* **[REQ-FUN-11]** - *Should have*
  * **Descrizione**: Il sistema dovrebbe permettere la definizione di obiettivi per la stagione; tutti gli obiettivi terminano di validità a fine anno solare.
  * **Input**: L'utente seleziona la specie per cui vuole aggiungere l'obiettivo e la quantità; può associare l'obiettivo a una sola caratteristica di quella specie (vedi [REQ-DES-04]).
  * **Elaborazione**: Il progresso è calcolato sommando le quantità dei riepiloghi (o dei dettagli per caratteristica) delle pescate dell'anno dell'obiettivo. Conta ogni cattura, anche quando la specie non era tra quelle cercate: a differenza delle classifiche delle statistiche, per un obiettivo un pesce preso è un pesce preso. I filtri delle statistiche, lo sforzo e il voto non c'entrano, e le catture da ricordare non si contano due volte (vedi [REQ-DES-06]). Per ogni anno c'è al massimo un obiettivo per specie, o per caratteristica.
  * **Output**: Per l'anno scelto, una barra per obiettivo con le catture fatte su quelle da fare e quante ne mancano; per un anno concluso è il riepilogo di fine anno, con gli obiettivi raggiunti e quelli mancati e il numero finale. Quando il salvataggio di una pescata fa raggiungere uno o più obiettivi compare un avviso, con il pulsante per aprirli. Gli obiettivi si aprono da una scheda del menu delle statistiche (vedi [REQ-FUN-20]), non da una sezione della barra in basso.

* **[REQ-FUN-12]** - *Won't have*
  * **Descrizione**: Il sistema non prevede obiettivi diversi da quelli sulle quantità di specie e caratteristiche, ad esempio obiettivi sul numero di pescate (es. "30 pescate all'alba"), sulle pescate con almeno N catture o sulla scoperta di nuovi spot.

#### 3.2.4 Meteo

* **[REQ-FUN-13]** - *Should have*
  * **Descrizione**: Il sistema dovrebbe permettere la consultazione delle condizioni meteo previste nei giorni e nelle ore successive per le coordinate di uno spot selezionato, anche durante la pianificazione di una pescata.
  * **Input**: Spot selezionato dall'utente.
  * **Elaborazione**: Invocazione dell'API meteo esterna con le coordinate dello spot. In assenza di connessione l'app lo segnala senza bloccare le altre funzionalità.
  * **Output / Risposta**: Visualizzazione delle condizioni meteo restituite (temperatura, precipitazioni, ecc.) all'interno della scheda dello spot o della pianificazione.

* **[REQ-FUN-17]** - *Should have*
  * **Descrizione**: Il sistema dovrebbe scaricare e archiviare automaticamente i dati meteo storici di ogni pescata, per poter fare statistiche sulle condizioni in cui si pesca (es. "come pesco dopo X mm di pioggia nelle ultime 2 settimane").
  * **Input**: Data della pescata e punto dello spot (la prima coordinata del tratto). Nessun input dell'utente: la condizione manuale *Meteo* ([REQ-FUN-16]) resta disponibile per registrare l'impressione sul posto.
  * **Elaborazione**:
    * per ogni pescata servono i **dati giornalieri dei 30 giorni precedenti e del giorno della pescata** (pioggia, temperatura minima e massima, pressione media, vento massimo, raffica massima, direzione dominante) e i **dati orari del giorno prima e del giorno della pescata** (pioggia, temperatura, pressione, vento, raffica, direzione);
    * i dati si salvano giorno per giorno e ora per ora, non come totali: le finestre (es. pioggia degli ultimi 3, 14 o 30 giorni) si calcolano al momento della statistica e si possono cambiare senza riscaricare nulla;
    * i dati sono archiviati per cella della griglia del modello meteo (alla quota del punto) e per giorno/ora, così pescate vicine nello spazio e nel tempo li condividono;
    * la registrazione di una pescata non attende mai il meteo: senza rete o con il servizio non disponibile, la pescata resta *da scaricare* e i dati vengono recuperati appena possibile; lo stesso vale per le pescate importate dallo storico;
    * la fonte è unica: l'archivio delle previsioni passate di Open-Meteo con il modello ad alta risoluzione (ICON-D2, circa 2 km sulle Alpi), disponibile fino al giorno precedente;
    * se cambia la data della pescata o il primo punto dello spot, la pescata torna *da scaricare*; rinominare o eliminare lo spot non tocca i dati già scaricati;
    * una pescata il cui spot non ha coordinate non ha dati meteo;
    * si scaricano solo i dati delle pescate di giornate già concluse;
    * un errore di rete o del servizio non blocca nulla: le pescate restano da scaricare e vengono ritentate.
  * **Output / Risposta**: Dati meteo consultabili nella scheda della pescata e utilizzabili nelle statistiche.
  * **Limiti noti**: i dati sono riferiti a una cella di circa 2 km; le temperature sono corrette per la quota del punto, ma vento e pioggia in fondo a una valle stretta possono scostarsi dal valore della cella. L'archivio è completo dalla metà del 2021: per le pescate più vecchie alcuni dati possono mancare.

#### 3.2.4-bis Statistiche

* **[REQ-FUN-20]** - *Should have*
  * **Descrizione**: Il sistema dovrebbe mostrare statistiche sullo storico registrato, secondo un filtro scelto dall'utente.
  * **Input**: Periodo (tutto lo storico, predefinito, oppure un anno), ambiente e categoria dello spot, una o più specie e, con una specie sola, una o più sue caratteristiche (es. *Over 30*, *Over 35*, *Over 40*); ogni filtro è facoltativo.
  * **Elaborazione**: L'unità è la **giornata di pesca**: più pescate (spot) nello stesso giorno sono un'uscita sola, senza catture solo se nessuno spot ha dato niente. Con una o più specie scelte una giornata conta se vi si cercava almeno una di quelle specie (le *specie cercate* della pescata, [REQ-FUN-06]); si contano tutte le catture delle specie scelte, ma una cattura vale per la media per giornata e per le giornate senza catture solo se la sua specie si cercava in quella pescata, mentre le altre (es. un persico preso mentre si cercavano lucci) si mostrano a parte. La regola è la stessa per una specie o per un gruppo di specie. Con delle caratteristiche si contano solo le catture che le hanno (una trota da 40 cm vale più di dieci trote piccole), mentre le uscite restano quelle in cui si cercava la specie: una giornata a trote con sole trote piccole è senza catture *Over 30*; così si vede dove, quando e a che ora escono le catture importanti. Con più caratteristiche le catture si sommano: il risultato è esatto se ogni cattura ne ha al massimo una tra quelle scelte (come soglie di misura segnate solo nella più alta), mentre una cattura con più caratteristiche scelte viene contata più volte, perché per ogni pescata si registra quante catture hanno ciascuna caratteristica e non quali; l'app lo avvisa sotto il riepilogo. Con un anno scelto si confronta con l'anno prima; per l'anno in corso, fino allo stesso giorno. I calcoli sono query di aggregazione sul database del telefono.
  * **Output**: Riepilogo (giornate, pescate, catture, media per giornata, giornate senza catture e loro quota, catture non cercate, confronto con l'anno prima); catture per specie con le caratteristiche e le giornate in cui la specie è stata presa (toccando una specie il filtro passa a quella); andamento mese per mese con una linea per anno, in catture o in media per giornata; classifiche per categoria, spot e fascia oraria, dove l'unità è la pescata (ogni spot battuto è un'uscita) e l'ordine segue una **media pesata** (media di catture per uscita con l'aggiunta di 2 uscite "tipiche" alla media generale), così uno spot visitato una volta sola compare ma un colpo di fortuna o un cappotto non bastano a portarlo in cima o in fondo; accanto alla stima si mostra sempre il dato reale (catture, uscite, media); classifiche sul meteo delle pescate con il meteo scaricato, con la stessa stima: pioggia caduta nei 3, 7 o 14 giorni prima (classi in mm al giorno, così 45 mm in 3 giorni sono *molta* e in 14 giorni *media*; finestre più lunghe non si propongono perché in un mese piove quasi sempre qualcosa e le classi si svuotano), giorni dall'ultima pioggia significativa (almeno 5 mm in un giorno: ieri, 2–3, 4–7, 8–14, più di 14 giorni), andamento della pressione nelle 24 ore, pressione, vento e temperatura dell'aria nelle ore della fascia oraria; le uscite senza meteo sono solo contate. Con la **correzione per il voto accesa** (interruttore *Correggi la stima per come ho pescato* nella spiegazione delle classifiche, **spento in partenza** perché sperimentale, da verificare dopo una stagione di voti) e almeno un'uscita votata, la **stima** di tutte le classifiche è calcolata sulle catture **corrette per come si è pescato** (catture × fattore del voto; senza voto il fattore è 1), mentre il dato reale sotto resta invariato: i fattori si calcolano su tutto lo storico, confrontando ogni giornata votata con le giornate comparabili (stessa categoria e stesse specie cercate) e misurando *bene* e *male* rispetto a *normale*, con 10 giornate neutre per la prudenza. Nella stima, e nell'atteso dei fattori, ogni pescata conta come uscita secondo **quanto si è pescato il tratto**: *poco* un quarto, *in parte* metà, *tutto* o non indicato un'uscita intera; anche qui il dato reale resta con le uscite vere. La spiegazione delle classifiche (un pannello che si apre dalla «i» accanto al titolo *Classifiche*, sopra le categorie) dice sempre come la stima tiene conto dello sforzo; per il voto dice se la correzione è accesa e, quando lo è e ci sono uscite votate, su quante e con quali fattori (dettagli e limiti in `validita_e_limiti_delle_statistiche.md`). Le statistiche sono divise in pagine, raggiunte da un menu di schede: **Panoramica** (riepilogo, specie, andamento), **Dove** (categorie e spot), **Quando** (fascia oraria, meteo scaricato e meteo osservato), **Condizioni** (le altre condizioni indicate nelle pescate, una alla volta scelta da un chip, con i valori nell'ordine della scala e quante uscite le hanno indicate: le pescate senza la condizione non contano), **Assistente** ([REQ-FUN-22]) e **Obiettivi** ([REQ-FUN-11]); il filtro è lo stesso in tutte le pagine di statistiche, e il menu lo ricorda quando è attivo.

#### 3.2.4-ter Galleria delle catture da ricordare

* **[REQ-FUN-21]** - *Should have*
  * **Descrizione**: Il sistema dovrebbe permettere di sfogliare tutte le catture da ricordare in una galleria.
  * **Input**: Filtri facoltativi per anno e specie; le scelte proposte sono gli anni e le specie che hanno catture da ricordare.
  * **Elaborazione**: Si leggono le catture da ricordare con le foto e la data e lo spot della loro pescata, dalla più recente; i filtri si applicano sull'elenco.
  * **Output**: Griglia con una casella per cattura (la miniatura della prima foto, o un'icona se la cattura non ha foto) con specie e data, e il numero di catture mostrate. Toccando una casella si apre la scheda della cattura, da cui *Apri la pescata* porta alla scheda della pescata. La galleria si apre da un'icona in alto nell'elenco delle pescate, non da una sezione della barra in basso: è una funzione secondaria rispetto a pescate, mappa e statistiche.

#### 3.2.4-quater Assistente del diario

* **[REQ-FUN-22]** - *Could have*
  * **Descrizione**: Il sistema potrebbe rispondere a domande in italiano sul diario (es. "in quale spot ho fatto più catture quest'anno?"), con l'aiuto di un modello di intelligenza artificiale (Gemini di Google).
  * **Input**: La domanda; una chiave personale di Gemini, che ogni utente crea gratuitamente e incolla nelle impostazioni dell'assistente; il modello principale e quello di riserva, scelti dall'elenco dei modelli che la chiave può usare.
  * **Elaborazione**: All'AI vanno solo la domanda, la descrizione delle tabelle con le regole del diario e i nomi del catalogo (specie, caratteristiche, ambienti, condizioni e valori): mai i dati delle pescate, i nomi di spot e categorie, le coordinate o il risultato. L'AI risponde con una query SQLite, le istruzioni per mostrarne il risultato (tipo di risposta e una frase con segnaposto) e una spiegazione a parole di come ha scelto e contato i dati; l'app controlla che la query sia una sola lettura e la esegue sul telefono su una connessione in sola lettura, al massimo 500 righe. Se la query non è valida o SQLite la rifiuta, l'errore torna all'AI una volta sola per la correzione. Se il modello principale ha finito le richieste del giorno, o è sovraccarico, si passa da soli a quello di riserva.
  * **Output**: Una frase con i valori veri inseriti dal telefono, le barre (classifiche e andamenti) o una tabella, tutti i dati e, in "Come l'ho calcolato", la spiegazione a parole (la query SQL resta visibile a richiesta). Una risposta si può salvare: le richieste salvate si rilanciano solo sul telefono, senza AI, anche offline e con i dati aggiornati. Senza chiave l'assistente spiega come averne una; il resto dell'app non ne ha bisogno.

#### 3.2.5 Backup e Ripristino Dati

* **[REQ-FUN-14]** - *Should have*
  * **Descrizione**: Il sistema dovrebbe consentire l'esportazione manuale di tutti i dati registrati nell'applicazione (spot, divieti, pescate, catture memorabili, meteo scaricato, esche, specie, caratteristiche, obiettivi, pianificazione) e di tutte le foto in un unico archivio ZIP, salvato dove l'utente sceglie (memoria del telefono o Google Drive).
  * **Input**: Comando di avvio backup e scelta della destinazione nella condivisione di Android (es. "Salva su Drive", app File, email).
  * **Elaborazione**: Copia coerente del database SQLite con `VACUUM INTO` (o copia del file sui telefoni con SQLite precedente alla 3.27); creazione di un archivio ZIP con un manifesto (formato, versione del formato, data di creazione, versione dello schema), la copia del database e la cartella delle foto con i percorsi relativi registrati nel database. Non serve la rete: se l'utente sceglie Google Drive, il caricamento lo esegue l'app Google Drive.
  * **Output / Risposta**: File di backup salvato, con nome che riporta data e ora (es. `diario_pesca_backup_2026-11-24_1050.zip`), e messaggio di conferma a schermo con data e ora del salvataggio.

* **[REQ-FUN-15]** - *Should have*
  * **Descrizione**: Il sistema dovrebbe consentire il ripristino di tutti i dati dell'applicazione a partire da un archivio ZIP di backup ([REQ-FUN-14]), anche su un dispositivo diverso da quello di origine e anche se creato da una versione precedente dell'app.
  * **Input**: Comando di ripristino, scelta del file di backup nella finestra di sistema (memoria del telefono o Google Drive) e conferma della sostituzione dei dati.
  * **Elaborazione**: Controllo del file prima di toccare i dati: archivio ZIP con manifesto e database, formato riconosciuto, versione del formato e dello schema non più recenti dell'app, integrità del database (`PRAGMA integrity_check`), percorsi delle foto interni alla loro cartella. Riepilogo del contenuto (data del backup, numero di spot, divieti, pescate e catture) e richiesta di conferma. Sostituzione del file del database e apertura con le migrazioni (vedi `scelta_architetturale_migrazioni_del_database.md`) se il backup viene da una versione precedente; se l'apertura fallisce, il database precedente torna al suo posto. Sostituzione della cartella delle foto, così che i percorsi relativi registrati tornino validi.
  * **Output / Risposta**: Dati e foto ripristinati e messaggio di conferma; in caso di file non valido, il motivo in parole; in caso di errore durante il ripristino, la conferma che i dati sono rimasti quelli di prima.

---

#### 3.2.6 Personalizzazione

* **[REQ-FUN-16]** - *Must have*
  * **Descrizione**: L'utente deve poter definire le condizioni da registrare nelle pescate e i loro valori, e collegarle agli ambienti per cui hanno senso, così da adattare l'app al proprio modo di classificare e a qualsiasi tipo di pesca (torrente, lago, mare…).
  * **Input**: Nome della condizione; elenco ordinato dei valori ammessi; ambienti a cui collegarla. Alla creazione di un nuovo ambiente, l'utente può copiare i collegamenti da un ambiente esistente.
  * **Elaborazione**:
    * nomi di condizioni e valori unici senza distinzione di maiuscole (all'interno della stessa condizione, per i valori);
    * l'ordine dei valori definisce la scala della condizione, usata da filtri e statistiche;
    * un valore usato in almeno una pescata non può essere eliminato ma solo disattivato; una condizione può essere eliminata solo se nessuno dei suoi valori è stato usato, altrimenti si disattiva;
    * la condizione *Meteo* c'è sempre: non si può rinominare né eliminare, ed è l'unica i cui valori hanno un'icona, scelta da un insieme di simboli del tempo (sole, nuvola, pioggia, neve…), che compare accanto al nome nel modulo, nella scheda e nell'elenco delle pescate;
    * l'ordine delle condizioni nel modulo della pescata si cambia trascinandole;
    * nel form di una pescata compaiono le condizioni attive collegate all'ambiente dello spot, più quelle che la pescata ha già compilato;
    * prima di cambiare l'ambiente di uno spot, l'app segnala le condizioni usate dalle sue pescate e non previste dal nuovo ambiente, proponendo di collegarle.
  * **Output**: Condizioni e valori disponibili nella registrazione delle pescate e nei filtri dello storico.
  * **Valori iniziali**: solo il *Meteo* (Sereno, Velato, Variabile, Coperto, Pioggia, ognuno con la sua icona), collegato a tutti gli ambienti di base: è l'unica condizione che vale in ogni ambiente, e non si può eliminare né rinominare. Le altre (per esempio livello, trasparenza o fondo per chi pesca nei corsi d'acqua, stato del mare per chi pesca al mare) sono personali come specie e caratteristiche e le aggiunge l'utente; il catalogo delle condizioni, finché c'è solo il Meteo, suggerisce di farlo. Fino alla versione 9 del database l'app creava anche Livello, Trasparenza e Fondo: aggiornando l'app restano se usate in almeno una pescata, altrimenti si tolgono.

---

### 3.3 Vincoli di Progettazione ed Implementazione

* **[REQ-DES-01]**: L'app deve essere sviluppata in Flutter (Dart), per garantire una base di codice unica cross-platform Android/iOS.
* **[REQ-DES-02]**: La persistenza dei dati deve avvenire esclusivamente tramite database locale embedded SQLite, utilizzato tramite il plugin `sqflite` con query SQL scritte a mano e un livello di mapping dedicato (`db_mappers.dart`); non è prevista, nella versione base, alcuna componente server-side né database relazionale remoto.
* **[REQ-DES-03]**: I file immagine devono essere salvati sul file system del dispositivo, nella cartella documenti dell'app, e referenziati nel database tramite percorso relativo a tale cartella; il database non deve contenere file binari. Il percorso relativo rende i riferimenti validi anche dopo un ripristino su un altro dispositivo o dopo un aggiornamento dell'app che cambi il percorso assoluto della cartella.
* **[REQ-DES-04]**: Per obiettivi "complessi", ad esempio trota "marmorata" (car1) + "over 70" (car2), non si allegano più caratteristiche allo stesso obiettivo: sarà il pescatore a creare una nuova caratteristica con quel nome associata alla specie trota (insieme: "marmorata over 70").
* **[REQ-DES-05]**: L'architettura del codice deve essere organizzata a livelli (presentazione, logica applicativa, accesso ai dati), per favorire manutenibilità e testabilità delle singole componenti.
* **[REQ-DES-06]**: Le caratteristiche aggiunte alla cattura memorabile non vengono conteggiate negli obiettivi: nella registrazione di una pescata il pescatore considera la cattura memorabile come una cattura qualsiasi e inserisce già da subito i valori totali per specie e caratteristiche. Questo semplifica l'inserimento dei dati; la cattura memorabile viene aggiunta a parte ma rimane comunque associata alla pescata.
* **[REQ-DES-07]**: Politiche di eliminazione, garantite dal database tramite vincoli di integrità referenziale:
  * una categoria che contiene spot non può essere eliminata;
  * un valore di condizione usato in almeno una pescata non può essere eliminato (si disattiva), e così la sua condizione;
  * un ambiente usato da almeno uno spot non può essere eliminato;
  * l'eliminazione di uno spot elimina il suo tratto e le sue pianificazioni, mentre le pescate svolte nello spot restano nello storico senza spot associato (è l'unico modo in cui una pescata può trovarsi senza spot, vedi [REQ-FUN-06]);
  * l'eliminazione di una pescata elimina riepiloghi, catture memorabili e foto collegate, compresi i file immagine sul dispositivo;
  * una specie usata in almeno una pescata o cattura memorabile non può essere eliminata;
  * un'esca o una caratteristica usata in almeno una pescata non può essere eliminata: si nasconde (vedi [REQ-FUN-09]). Il database da solo eliminerebbe i legami a cascata (`CASCADE`), perdendo dati delle pescate: il controllo lo fa il `CatalogoRepository` prima di eliminare.

* **[REQ-DES-08]**: Il collegamento tra condizioni e ambienti guida soltanto il form di registrazione e non vincola i dati: il database non impone che le condizioni di una pescata siano previste dall'ambiente del suo spot. In questo modo cambiare l'ambiente di uno spot o i collegamenti di un ambiente non rende invalide né cancella le condizioni già registrate nelle pescate passate.

---

### 3.4 Attributi di Qualità del Sistema (Requisiti Non Funzionali)

* **Sicurezza (Security)**: I dati dell'utente risiedono in locale sul dispositivo e non sono trasmessi a server dello sviluppatore o di terze parti. Le richieste meteo (previsioni e dati storici) trasmettono solo coordinate e date, senza dati identificativi. Gli unici dati personali che possono lasciare il dispositivo sono quelli contenuti nel file di backup, creato solo su comando esplicito dell'utente e salvato dove l'utente sceglie (per esempio il suo Google Drive, tramite l'app Google Drive): l'app non conosce né conserva credenziali.
* **Affidabilità e Disponibilità**: Non essendo prevista alcuna componente server-side, non si applicano requisiti di uptime; l'affidabilità è demandata all'integrità del database locale, garantita da vincoli e transazioni, e al backup manuale di dati e foto in un file, salvabile anche su Google Drive, a discrezione dell'utente.
* **Manutenibilità e Portabilità**: Il codice deve essere organizzato in moduli disaccoppiati (territorio e spot, pescate, catalogo di specie ed esche, obiettivi, statistiche, foto, meteo, backup; vedi `struttura_del_progetto_diario_di_pesca.md`), per permettere l'estensione futura del sistema (es. eventuale sincronizzazione multi-dispositivo) senza richiedere una riscrittura delle componenti esistenti. L'uso di Flutter garantisce la portabilità del client su Android e iOS a partire da un'unica base di codice.
