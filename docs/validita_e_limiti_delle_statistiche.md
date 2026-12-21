# Validità e limiti delle statistiche

Nota di lavoro per la tesi (capitolo sulle statistiche, REQ-FUN-20). Raccoglie cosa misurano davvero le statistiche del diario, come si possono usare e quali conclusioni **non** se ne possono trarre.

> I dati dello storico sono personali: qui non compaiono numeri reali, solo la forma dei risultati e degli esempi.

**Indice:** 1. Dati osservazionali · 2. Cosa misurano · 3. Come si usano · 4. Il voto su come si è pescato · 5. Lo sforzo di pesca: quanta parte del tratto si è battuta · 6. Come si calcola la stima, tutto insieme · 7. Altri limiti · 8. Possibili sviluppi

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

*I numeri degli esempi sono di fantasia.*

> **Correzione sperimentale, spenta in partenza.** Il voto si raccoglie sempre, ma la correzione della stima si accende solo con un interruttore (sezione 4.8): va verificata dopo una stagione di voti. Questa sezione descrive come funziona quando è accesa.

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

Il problema difficile è **calcolare i fattori**; una volta calcolati, nelle statistiche basta moltiplicare le catture di ogni pescata per il fattore del suo voto.

**Il voto si misura rispetto alle giornate comparabili.** Una giornata "bene" non ha la stessa scala ovunque: in fiume può essere un pesce, in torrente venti; nello stesso lago un luccio è una buona giornata, cento alborelle possono essere una giornata scarsa. Confrontare le catture con la media generale mescolerebbe queste scale: se per caso i voti *bene* cadessero soprattutto in fiume, la loro media sarebbe bassa e l'app concluderebbe che pescando bene si prende *meno*. Per questo ogni pescata votata si confronta con quello che ci si aspetta **nello stesso tipo di posto e con lo stesso obiettivo**.

1. **Atteso di una pescata**: la media delle pescate con la stessa **categoria e le stesse specie cercate** (es. lago + luccio). Le combinazioni possono avere poche pescate, quindi si usa la media pesata: con pochi dati l'atteso si avvicina alla media della **specie** in tutte le categorie. La media comprende anche la giornata stessa: una giornata senza altre comparabili (l'unica uscita a lucci) ha atteso uguale alle sue catture, quindi rapporto 1, e **non dice niente sulla forma**, come è giusto. Non si ripiega invece sulla media generale: mescolerebbe scale diverse, e la sola giornata a lucci, confrontata con una media alzata dalle alborelle, sembrerebbe pessima anche pescando bene. La categoria, e non lo spot, è un compromesso: lo spot sarebbe più preciso ma molti spot hanno poche uscite. L'atteso tiene conto anche dello **sforzo** (sezione 5): le medie sono per uscita intera, calcolate sulle uscite pesate, e una pescata in cui si è battuto poco il tratto si aspetta un quarto delle catture.
2. **Rapporto di ogni giornata** = catture / atteso (1 luccio contro 0,8 attesi → 1,25; 100 alborelle contro 120 → 0,83; 13 trote contro 10 → 1,30). Si calcola giornata per giornata, così **ogni giornata conta una volta** qualunque sia la scala: sommando prima catture e attesi, una giornata ad alborelle peserebbe quanto cento a lucci solo perché ha numeri grandi.
3. **Rapporto di un voto**: media dei rapporti delle sue giornate, con l'aggiunta di **k = 10 giornate neutre** (rapporto 1). È equivalente a una media dei rapporti delle coppie specie + categoria **pesata con il numero di giornate votate** di ogni coppia.
4. **Fattore** = rapporto di *normale* / rapporto del voto: *normale* ha sempre fattore 1, e *bene* e *male* si misurano rispetto a lui (vedi sotto).
5. **Catture equivalenti** = catture × fattore; le pescate senza voto hanno fattore 1.
6. **Stima delle classifiche**: la solita media pesata (k = 2) sulle catture equivalenti, divise per le uscite pesate per lo sforzo (sezione 5).

Esempio per il voto *bene* (numeri di fantasia):

| Coppia | Giornate *bene* | Rapporto medio |
|---|---|---|
| Trota + torrente | 40 | 1,30 |
| Luccio + lago | 3 | 1,60 |
| Alborella + lago | 2 | 1,10 |
| Giornate neutre (k) | 10 | 1 |

Rapporto di *bene* = (40 × 1,30 + 3 × 1,60 + 2 × 1,10 + 10 × 1) / 55 = 1,25. Se il rapporto di *normale*, calcolato allo stesso modo, è 1, il fattore di *bene* è 1 / 1,25 = **0,80**: 6 pesci presi pescando bene valgono 4,8 catture equivalenti.

**Perché rispetto a *normale* e non all'atteso.** L'atteso comprende anche gli anni passati, quando il pescatore poteva essere meno bravo. Se oggi una giornata *normale* rende il 10% più dell'atteso (rapporto 1,1), con il fattore = 1 / rapporto anche le giornate *normali* verrebbero corrette verso il basso, e la correzione toglierebbe non solo la forma del giorno ma anche **i miglioramenti negli anni**, che sono reali. Misurando rispetto a *normale* (es. normale 1,1, bene 1,4, male 0,7 → bene 1,1 / 1,4 = 0,79, normale 1, male 1,1 / 0,7 = 1,57) si toglie solo la differenza tra pescare bene, normale o male.

Il fattore è dominato dalle coppie con più giornate votate, cioè dove il pescatore ha più esperienza registrata; è voluto. Una giornata eccezionale con un atteso basso (3 lucci contro 0,8 attesi, rapporto 3,75) sposta il fattore di poco, perché è una giornata tra tante; quando le giornate votate sono ancora poche, le giornate neutre ne limitano l'effetto. Se tutte le combinazioni avessero la stessa media, il calcolo coinciderebbe con il confronto con la media generale: cambia solo il riferimento.

**Perché k = 10.** Con una sola giornata *bene* di rapporto 4 (e *normale* a 1), senza giornate neutre il fattore sarebbe 0,25: ogni futura giornata *bene* ridotta a un quarto per colpa di un solo giorno. Con k = 10 il rapporto diventa (4 + 10) / 11 = 1,27 e il fattore 0,79. All'inizio i fattori restano vicini a 1 e quasi non correggono; man mano che i voti aumentano le giornate neutre pesano sempre meno. Così la correzione è attiva da subito, senza soglie né interruttori. Il k è più alto di quello delle classifiche (2) perché un fattore sbagliato sposta **tutte** le pescate con quel voto, non una sola classe.

**Le pescate senza voto.** Lo storico già registrato non ha voto, e nel database il voto **resta vuoto**: non viene messo a *normale*. Le pescate senza voto entrano nel calcolo in modo diverso a seconda del passo:

| Passo | Pescate senza voto |
|---|---|
| Atteso (passo 1) | **incluse**: sono un misto di giornate buone e storte, cioè proprio la giornata tipica, e sono la parte più ricca di dati |
| Rapporti e fattori (passi 2–4) | **escluse**: contano solo le giornate votate davvero; contarle come *normale* schiaccerebbe per sempre i fattori verso 1 |
| Applicazione (passo 5) | **fattore 1**, cioè trattate *come* normali: di una giornata di cui non si sa com'è andata, la scelta più onesta è non correggerla |

Il principio è: **una pescata senza voto non dà informazioni sulla forma, quindi non la corregge**. Finché le pescate senza voto sono la maggioranza, la correzione si nota poco nelle stime: è mancanza di informazione, non distorsione. Lasciare il voto vuoto permette anche di votare in seguito qualche pescata vecchia ricordata bene, che da quel momento conta, e non mescola finti *normale* con i voti veri.

La media pesata verso un valore di riferimento si usa così più volte con lo stesso significato: con pochi dati, fidarsi del riferimento; con molti, dei dati.

### 4.5 Dove si vede

* **Solo nella stima.** La stima, che decide l'ordine delle classifiche, è calcolata sulle catture equivalenti; la riga sotto mostra sempre i **dati reali** (catture, uscite, media). Una grande differenza tra stima e media reale è essa stessa un'informazione: in quella classe si è pescato particolarmente bene o male.
* **Nella spiegazione delle classifiche** (il pannello che si apre dalla «i» accanto al titolo *Classifiche*, sopra le categorie), in fondo, c'è l'interruttore *Correggi la stima per come ho pescato*. Con la correzione spenta il pannello dice che il voto si registra ma non cambia la stima; accesa, una riga dice su quante uscite votate si basa la correzione e quali fattori usa (es. "le catture contano ×0,8 se hai pescato bene e ×1,25 se hai pescato male"): è l'unico posto in cui si vedono, e dicono quanto conta la forma del pescatore rispetto alle condizioni. Non c'è una classifica per voto né un filtro per voto: la correzione è già in tutte le stime, e un filtro lascerebbe fuori tutto lo storico senza voto.

### 4.6 Fattori fissi o calcolati, e su quali pescate

**Calcolati, non fissi.** Fattori scelti a mano (es. *male* × 1,3) funzionerebbero da subito e sarebbero semplici, ma sarebbero un'ipotesi del pescatore presentata come risultato: se sbagliati, sposterebbero tutte le classifiche senza che nessuno se ne accorga, e la domanda "quanto conta come pesco?" non avrebbe più risposta. I fattori calcolati invece la **misurano**.

**Su tutto lo storico, non sul filtro.** I fattori si ricalcolano a ogni nuova pescata votata, ma sempre su tutte le pescate votate, qualunque filtro sia scelto:

* con i filtri le pescate votate di ogni gruppo sarebbero poche e i fattori instabili;
* la forma è una caratteristica del pescatore più che dello spot o della specie (ipotesi ragionevole, da dichiarare);
* la stessa pescata vale le stesse catture equivalenti in ogni vista, quindi le classifiche restano confrontabili.

Il filtro scelto in alto decide invece **a quali pescate si applicano**:

| Passo | Pescate |
|---|---|
| 1–4. Attesi, rapporti e fattori | tutto lo storico, qualunque sia il filtro (gli attesi su tutte le pescate, i fattori sulle sole votate) |
| 5. Catture equivalenti | solo le pescate nel filtro |
| 6. Stima delle classifiche | solo le pescate nel filtro, con le catture equivalenti |

Con il filtro *Trota + Laterali*, per esempio, i fattori restano quelli dello storico, si prendono solo le pescate a trote nei laterali e se ne moltiplicano le catture di trota per il fattore del voto. Vale la regola delle specie: si correggono solo le catture delle specie cercate, quelle prese per caso restano fuori. Anche la media generale che entra nella stima (k = 2) si calcola sulle catture equivalenti del filtro, così stima e media generale sono sulla stessa scala.

### 4.7 Valore e limiti

Con il voto la stima acquista molto significato: non è più solo "media prudente", ma una stima di come sarebbe andata **a parità di modo di pescare**, cioè più vicina all'effetto delle condizioni, che è quello che il pescatore vuole sapere. Restano dei limiti:

* il voto è **soggettivo**: il potenziale della giornata è immaginato dal pescatore, e lo immagina **dopo** aver visto il risultato, quindi tende a farsi influenzare (dopo un cappotto viene da pensare di aver pescato male, dopo una gran giornata di aver pescato bene); il voto vale quanto è onesto e costante il giudizio;
* tre livelli sono una scala **grossolana**;
* la correzione presume che la forma agisca **in proporzione e allo stesso modo ovunque** (pescare bene vale circa la stessa percentuale in più con le trote e con i lucci); se per una specie la forma contasse molto di più, il fattore, dominato dalle coppie con più giornate, la sottostimerebbe;
* le prime pescate votate saranno tutte della stessa stagione, quindi all'inizio i fattori possono riflettere la stagione più che la forma (la media pesata attenua l'effetto);
* la correzione **non risolve la scelta** di dove e quando uscire (sezione 1): riduce il rumore della forma, non gli errori sistematici.

### 4.8 Perché è sperimentale e spenta in partenza

Rivedendo il calcolo completo della stima, i tre strati non valgono allo stesso modo:

* la **media pesata** (k = 2) è una tecnica standard (*shrinkage*, restringimento verso la media), semplice da spiegare e utile;
* lo **sforzo** (sezione 5) è semplice, trasparente e corregge un errore grande e frequente: anche un peso approssimativo è meglio che contare uguale venti minuti e tre ore;
* la **correzione per il voto** è invece sproporzionata rispetto all'informazione che usa: un giudizio soggettivo su tre livelli, dato dopo aver visto il risultato, passa per atteso, cascata, rapporti, giornate neutre e normalizzazione. Il rischio è una **precisione apparente**: numeri con due decimali costruiti su un'impressione.

Altri motivi:

* restano casi trattati in modo approssimato: le **pescate miste** (se si cercano insieme lucci e alborelle, il totale è dominato dalle alborelle e il rapporto della giornata dice poco sui lucci; una soluzione sarebbe un rapporto per specie, più complesso e con meno dati), la forma che pesa diversamente per specie, i primi voti tutti della stessa stagione, i voti dati a posteriori;
* **le stime cambiano nel tempo**: ogni nuovo voto ricalcola i fattori, quindi la stima di uno spot si sposta anche se lì non è successo niente;
* **non è verificabile per ora**: senza voti veri non si sa se migliora le stime o aggiunge rumore, e per mesi farebbe comunque poco.

Per questo:

* il **voto si raccoglie sempre** (un tocco nel modulo): il dato ha valore e non si recupera a posteriori;
* la **correzione resta nel codice ma spenta**, con un interruttore *Correggi la stima per come ho pescato* nella spiegazione delle classifiche, ricordato tra un avvio e l'altro;
* **la verifica**: dopo una stagione di voti si confrontano le classifiche con e senza correzione. Se cambiano poco o in modo poco sensato la correzione si toglie; se cambiano in modo convincente (e coerente con l'esperienza del pescatore) si tiene accesa.

Così la correzione diventa un'**ipotesi da verificare sui dati**, non una regola data per buona.

## 5. Lo sforzo di pesca: quanta parte del tratto si è battuta

### 5.1 Il problema

Spesso il pescatore registra uno spot con tutto il suo tratto ma ne batte solo un pezzo, o ci passa poco tempo: qualche pozza prima di spostarsi altrove. Le statistiche contano però ogni pescata come **un'uscita intera**, quindi uno spot battuto per tre ore e uno visto per venti minuti pesano allo stesso modo: le visite brevi abbassano la media di uno spot che non è peggiore.

Nella biologia della pesca è il problema dello **sforzo di pesca**: le catture non si confrontano per uscita ma per unità di sforzo (ore di pesca, tratto battuto), e l'indicatore classico è la **CPUE** (*catch per unit effort*, catture per unità di sforzo).

Il problema pesa in modo diverso sulle statistiche:

* **classifiche per spot, categoria, fascia oraria e meteo**: l'unità è la pescata, quindi pesa molto;
* **riepilogo per giornata**: pesa meno, perché lo sforzo di un'intera giornata varia molto meno di quello di un singolo tratto;
* **fattori del voto**: in modo indiretto. Una giornata pescata bene in poche pozze ha poche catture rispetto all'atteso di un tratto intero, e sembrerebbe una giornata scarsa, tirando giù il fattore di *bene*.

Il **voto** invece non va cambiato: se in quelle poche pozze si è pescato bene, *bene* è giusto. Il voto misura **come** si è pescato ciò che si è pescato, lo sforzo **quanto** se ne è pescato: sono due grandezze diverse e restano separate.

### 5.2 La soluzione: quanto si è pescato il tratto

Per ogni pescata il pescatore può indicare, facoltativamente, **quanto ha pescato il tratto**: *poco*, *in parte* o *tutto* (quanta parte del tratto ha battuto, o quanto tempo ci ha passato). Come per il voto basta un tocco, e le pescate già registrate restano senza indicazione.

Nelle statistiche lo sforzo dà a ogni pescata un **peso come uscita**:

| Sforzo | Peso |
|---|---|
| *poco* | 1/4 |
| *in parte* | 1/2 |
| *tutto* | 1 |
| non indicato | 1 |

* **Stima delle classifiche**: le catture si dividono per le **uscite pesate**. Esempio (numeri di fantasia): 7 catture in 4 uscite, una delle quali *poco* → 3 + 1/4 uscite pesate. La media generale usata dalla stima si calcola allo stesso modo.
* **Fattori del voto**: l'atteso di una pescata si moltiplica per il suo peso. Esempio: dieci giornate intere da 3 trote e una giornata *bene* in cui si è pescato poco il tratto, con 2 trote. Senza lo sforzo il rapporto sarebbe circa 0,69 (giornata scarsa) e il fattore di *bene* salirebbe sopra 1, come se pescando bene si prendesse meno; con lo sforzo l'atteso è circa 0,8 trote e il rapporto circa 2,6, coerente con *bene*.
* **Dato reale**: la riga sotto ogni classe resta con le uscite vere. La spiegazione delle classifiche dice sempre, come parte della definizione della stima, che un'uscita pescata poco conta un quarto e una pescata in parte la metà.

Le pescate senza indicazione contano come un'uscita intera: come per il voto, di una pescata di cui non si sa niente la scelta più onesta è non correggerla, e le statistiche di oggi non cambiano.

### 5.3 Perché così, e i limiti

* **Tre livelli invece delle ore**: la durata in ore sarebbe la misura vera dello sforzo e permetterebbe la CPUE vera e propria, ma andrebbe annotata ogni volta ed è imprecisa a memoria. Tre livelli costano un tocco e bastano a distinguere la visita breve dal tratto battuto.
* **I pesi 1/4 e 1/2 sono una scelta**, non una misura: dicono "poco" ≈ un quarto del tratto (qualche pozza), "in parte" ≈ metà. Sono semplici da spiegare; se servisse, si potrebbero rivedere.
* La scala è **soggettiva** come il voto, ma meno: quanto tratto si è battuto si ricorda più facilmente di come si è pescato.
* **Il peso non penalizza la pescata breve, ne pesa il ritmo.** Il peso agisce sulle uscite, non sulle catture: 10 trote in una pescata *poco* restano 10 catture, ma in un quarto di uscita, cioè in proporzione 40 su un tratto intero. Una pescata breve andata bene alza lo spot più di una intera con le stesse catture, una andata male lo abbassa meno. Esempio (numeri di fantasia, media generale 3, k = 2), uno spot con tre uscite intere da 3 trote a cui si aggiunge una pescata breve:

  | Lo spot | Catture | Uscite pesate | Stima |
  |---|---|---|---|
  | solo le tre uscite intere | 9 | 3 | (9 + 6) / (3 + 2) = **3,0** |
  | + un cappotto, sforzo non indicato | 9 | 4 | (9 + 6) / (4 + 2) = **2,5** |
  | + lo stesso cappotto, indicato *poco* | 9 | 3,25 | (9 + 6) / (3,25 + 2) = **2,9** |
  | + 10 trote, sforzo non indicato | 19 | 4 | (19 + 6) / (4 + 2) = **4,2** |
  | + le stesse 10 trote, indicate *poco* | 19 | 3,25 | (19 + 6) / (3,25 + 2) = **4,8** |

  Il cappotto in poche pozze abbassa lo spot molto meno (da 3,0 a 2,9 invece che a 2,5), perché conta come un quarto di uscita: non dice molto sul tratto intero. Allo stesso modo le 10 trote prese in poche pozze alzano lo spot di più.
* **Proporzione pura, non pesi più prudenti.** Si è valutato di usare pesi meno estremi (*poco* 1/2, *in parte* 3/4), nell'ipotesi che in una pescata breve si facciano le pozze migliori e quindi le catture non crescano in proporzione al tratto. Per questo pescatore però *poco* significa quasi sempre le **prime pozze del tratto**, poi si smette per mancanza di tempo: le pozze non sono scelte, sono un campione qualsiasi del tratto, e la proporzione pura è la più veritiera. Resta un'approssimazione per chi scegliesse le pozze migliori.
* **Amplificazione delle visite brevi**: con 1/4 una pescata breve conta in proporzione quattro volte, quindi uno spot con poche uscite può farsi trascinare da una visita breve fortunata (con la sola pescata *poco* da 10 trote la stima è (10 + 2 × 3) / (0,25 + 2) = 7,1 invece di 5,3). La media pesata (k = 2) attenua l'effetto, e con più uscite si diluisce.

## 6. Come si calcola la stima, tutto insieme

Le sezioni 4 e 5 spiegano le due correzioni separatamente; qui il calcolo completo della **stima** che si vede a destra di ogni voce delle classifiche (categorie, spot, fasce orarie, meteo), con un esempio. Il riepilogo, le specie e l'andamento mensile non hanno stima e mostrano solo dati reali.

### 6.1 Gli ingredienti

| Ingrediente | Da dove viene | Si calcola su |
|---|---|---|
| **Catture** di una pescata | le catture delle specie cercate (regola delle specie) | la pescata |
| **Fattore del voto** | *bene*, *normale* (sempre 1), *male* (sezione 4.4); 1 senza voto. **Solo con la correzione accesa** (sezione 4.8); spenta, è 1 per tutte | tutto lo storico, uguale per ogni filtro |
| **Peso dello sforzo** | *poco* 1/4, *in parte* 1/2, *tutto* 1; 1 se non indicato (sezione 5.2) | la pescata |
| **k = 2** | uscite "tipiche" aggiunte a ogni voce per prudenza | fisso |

### 6.2 I passi

1. Per ogni pescata nel filtro: **catture corrette** = catture × fattore del voto, e **uscita pesata** = peso dello sforzo.
2. Per ogni voce (uno spot, una categoria, una classe di pioggia…): si sommano catture corrette e uscite pesate delle sue pescate.
3. **Media generale** della classifica: somma di tutte le catture corrette diviso somma di tutte le uscite pesate, sulle stesse pescate della classifica.
4. **Stima** della voce = (catture corrette + k × media generale) / (uscite pesate + k).
5. Sotto ogni voce resta il **dato reale**: catture vere, uscite vere, media vera.

In una formula: stima = (Σ catture × fattore + 2 × media generale) / (Σ pesi + 2).

### 6.3 Un esempio (numeri di fantasia)

Con la correzione per il voto **accesa** e i fattori già calcolati sullo storico: *bene* 0,8, *normale* 1, *male* 1,25. Due spot:

| Pescata | Spot | Catture | Voto | Sforzo | Catture corrette | Uscita pesata |
|---|---|---|---|---|---|---|
| A | Ponte Ruga | 4 | bene | tutto | 4 × 0,8 = 3,2 | 1 |
| B | Ponte Ruga | 1 | male | poco | 1 × 1,25 = 1,25 | 0,25 |
| C | Ponte Ruga | 0 | — | — | 0 | 1 |
| D | Lago Nero | 2 | normale | tutto | 2 | 1 |
| E | Lago Nero | 3 | — | in parte | 3 | 0,5 |

* **Ponte Ruga**: 4,45 catture corrette in 2,25 uscite pesate; dato reale 5 catture in 3 uscite (media 1,7).
* **Lago Nero**: 5 catture corrette in 1,5 uscite pesate; dato reale 5 catture in 2 uscite (media 2,5).
* **Media generale**: (4,45 + 5) / (2,25 + 1,5) = 9,45 / 3,75 = **2,52**.
* **Stima di Ponte Ruga**: (4,45 + 2 × 2,52) / (2,25 + 2) = 9,49 / 4,25 = **2,2**.
* **Stima di Lago Nero**: (5 + 2 × 2,52) / (1,5 + 2) = 10,04 / 3,5 = **2,9**.

Come cambia la stima aggiungendo una correzione alla volta:

| | Media generale | Ponte Ruga | Lago Nero |
|---|---|---|---|
| Solo media pesata (k = 2) | 2,00 | 1,80 | 2,25 |
| + voto | 1,89 | 1,65 | 2,20 |
| + sforzo | 2,67 | 2,43 | 2,95 |
| Voto e sforzo | 2,52 | 2,23 | 2,87 |

Con la correzione per il voto **spenta** (come in partenza) vale la riga *+ sforzo*.

Si legge così:

* **il voto** abbassa un po' Ponte Ruga: le 4 trote della pescata A sono arrivate pescando bene, quindi contano 3,2. La pescata B, pescata male, sale da 1 a 1,25, ma pesa meno perché ha meno catture;
* **lo sforzo** alza entrambi gli spot: la pescata B (poche pozze) e la E (metà tratto) non contano più come uscite intere, quindi non abbassano la media come se il tratto fosse stato battuto tutto;
* **k = 2** tiene tutte le stime vicine alla media generale: con così poche uscite nessuno dei due spot può allontanarsene molto. Con molte uscite la stima si avvicina alle catture corrette per uscita pesata dello spot;
* la riga sotto resta sempre quella vera (Ponte Ruga: 5 catture in 3 uscite, media 1,7).

### 6.4 Cosa succede con lo storico di oggi

La correzione per il voto è spenta in partenza, quindi oggi la stima è media pesata e sforzo. Le pescate già registrate non hanno voto né sforzo: fattore 1 e peso 1. Finché sono la maggioranza, la stima è quasi quella di prima (solo media pesata) e cambia man mano che si indicano voto e sforzo nelle nuove pescate. Con nessuna pescata votata o con sforzo indicato, la stima è esattamente quella di prima.

## 7. Altri limiti

* **Fattori sovrapposti**: la stagione si sovrappone al meteo (i periodi senza pioggia cadono spesso in piena estate); anno, specie e categoria aiutano a separarli, ma con filtri stretti i dati si riducono.
* **Pochi dati**: con pochi casi una media è instabile; la media pesata (k = 2) attenua i casi estremi ma non crea informazione che non c'è.
* **Meteo per cella**: i dati Open-Meteo sono riferiti a una cella di circa 2 km; in fondo a una valle stretta pioggia e vento possono essere diversi.
* **Finestre lunghe**: oltre due settimane quasi sempre piove qualcosa, quindi la pioggia cumulata si propone solo su 3, 7 e 14 giorni e il lungo periodo è coperto dai giorni dall'ultima pioggia.
* **Caratteristiche sommate**: con più caratteristiche scelte una cattura che le ha tutte conta più volte (spiegato nell'app).

## 8. Possibili sviluppi

* Una vista *dopo la pioggia, quale categoria rende meglio* (categorie incrociate con i giorni dall'ultima pioggia), o la stessa domanda posta all'assistente IA.
* Registrare la durata della pescata (ora di inizio e di fine) per calcolare la CPUE vera e propria, in catture per ora.
* Annotare nelle pescate le uscite rinunciate per il meteo ridurrebbe il problema della scelta, ma costerebbe fatica al pescatore: per ora non previsto.
