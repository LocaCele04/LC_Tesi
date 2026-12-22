# Registro dei Test Automatici

La verifica del livello di persistenza viene eseguita tramite la libreria `flutter_test` affiancata a `sqflite_common_ffi`, così da poter eseguire i test direttamente in ambiente desktop senza emulatore. Ogni singolo test viene eseguito su un'istanza di database isolata e ripulita prima dell'esecuzione, garantendo risultati deterministici e indipendenti dall'ordine di lancio. Le suite dalla 9 alla 16 verificano invece lo stato dell'interfaccia (Riverpod) e le schermate, la 17 l'aggiornamento dello schema tra versioni, dalla 18 alla 21 la mappa, la 22 e la 23 il backup e il ripristino, la 24 l'import dello storico (strumento di sviluppo), la 25 la memoria dell'interfaccia, la 26 le tessere della mappa, la 27 le schermate dei cataloghi, la 28 i calcoli sul vento, la 29 la scelta dello spot, la 30 le foto, la 31 la scheda dello spot, la 32 la ricerca di uno spot sulla mappa, la 33 la scheda dell'esca, la 34 le catture memorabili, la 35 il riordino delle foto, la 38 gli obiettivi, dalla 39 alla 41 l'assistente, la 42 l'altitudine degli spot.

Dalla versione 10 un database nuovo ha come unica condizione il Meteo. I test che lavorano con condizioni e valori aggiungono all'inizio, con `aggiungiCondizioniDiProva` (`test/supporto/condizioni_di_prova.dart`), Livello, Trasparenza e Fondo come li creava l'app fino alla versione 9, così verificano le stesse regole di prima su dati di prova.

## 1. `test/database_integrita_test.dart` (22 test)

Questa suite valida direttamente lo schema relazionale definito in `DatabaseHelper`, verificando che il database stesso impedisca l'inserimento di dati incoerenti indipendentemente dalla logica applicativa:

* **Configurazione e struttura:** verifica che i vincoli di chiave esterna siano attivi (`PRAGMA foreign_keys = ON`) e che vengano create correttamente tutte le 28 tabelle e i 20 indici previsti; le richieste salvate dell'assistente devono avere domanda e piano non vuoti.

* **Inserimenti validi:** popola in sequenza tutte e 24 le tabelle con dati completi e facoltativi (`NULL`), confermando la compatibilità generale dei tipi e delle relazioni.

* **Vincoli di dominio (`CHECK` e `UNIQUE`):** testa il rifiuto automatico di stringhe composte da soli spazi, valori numerici fuori intervallo (lunghezze non positive, voti, temperature, coordinate geografiche, anni), con accettazione dei voti decimali (es. 4.5), stringhe non appartenenti ai domini enumerati, date di calendario inesistenti e duplicazioni della stessa specie all'interno della medesima pescata. Verifica inoltre l'esclusività (`XOR`) della tabella `Foto`, affinché ogni immagine appartenga esattamente a uno tra pescata, cattura memorabile ed esca, mai a più di uno o a nessuno.

* **Ambienti:** verifica la presenza dei quattro ambienti di base, il rifiuto di nomi vuoti e di duplicati che differiscono solo per maiuscole e minuscole, il rifiuto di spot con un ambiente non registrato e l'accettazione di un ambiente esistente scritto con maiuscole diverse.

* **Condizioni:** verifica le condizioni e i valori (Meteo e condizioni di prova) con il loro ordine e i collegamenti agli ambienti (il Lago prevede solo il Meteo); il rifiuto di condizioni e valori duplicati senza distinzione di maiuscole, ammettendo lo stesso nome in condizioni diverse; il rifiuto di un secondo valore per la stessa condizione in una pescata e di un valore attribuito alla condizione sbagliata (FK composta). Nelle azioni referenziali verifica il blocco dell'eliminazione di un valore usato (anche tramite la cascata dalla sua condizione), l'eliminazione a cascata di una condizione mai usata con valori e collegamenti, la propagazione della rinomina di un ambiente ai collegamenti e la pulizia delle condizioni di una pescata eliminata.

* **Divieti:** verifica il rifiuto di nomi vuoti, l'ammissione di più divieti con lo stesso nome, il rifiuto di punti duplicati, fuori intervallo, con ordine negativo o di un divieto inesistente, e l'eliminazione a cascata dei punti con il divieto.

* **Meteo:** verifica l'unicità delle celle e di una riga per cella e giorno (o ora), il rifiuto di fonti non valide, date inesistenti, pioggia negativa, ore in formato errato e direzioni del vento fuori intervallo; verifica che eliminando una pescata sparisca solo il suo collegamento al meteo (l'archivio resta) e che eliminando una cella sparisca il suo archivio.

* **Integrità incrociata tra specie:** controlla che le chiavi esterne composte impediscano di associare a una cattura, a un riepilogo o a un obiettivo una caratteristica appartenente a una specie diversa.

* **Azioni referenziali:** verifica il blocco dell'eliminazione (`ON DELETE RESTRICT`) per categorie, ambienti e specie ancora referenziati, la propagazione automatica delle rinomine (`ON UPDATE CASCADE`) su tabelle figlie e chiavi composte (comprese le specie cercate), e la pulizia coerente (`ON DELETE SET NULL` e `ON DELETE CASCADE`) alla rimozione di esche, spot e pescate.

## 2. `test/territorio_repository_test.dart` (15 test)

Questa suite verifica la traduzione tra righe SQLite e modelli immutabili Dart, nonché la logica applicativa incapsulata in `TerritorioRepository` (aggiornamento di `battuto` compreso, tramite `QueryCondivise`):

* **Gestione degli Ambienti:** verifica che vengano restituiti gli ambienti di base più quelli aggiunti in ordine alfabetico (con rimozione degli spazi superflui dal nome), il rifiuto di un duplicato con maiuscole diverse, la propagazione della rinomina agli spot collegati e il blocco dell'eliminazione di un ambiente ancora in uso.

* **Gestione delle Categorie:** testa l'inserimento e il recupero ordinato alfabeticamente, l'aggiornamento con rinomina della chiave primaria (verificando che gli spot collegati ereditino il nuovo nome) e il blocco dell'eliminazione quando la categoria è associata ad almeno uno spot; l'eliminazione che sposta prima gli spot in un'altra categoria (`spostaSpotIn`) e il numero di spot per categoria e per ambiente.

* **Gestione di Spot e Coordinate:** verifica il salvataggio transazionale di uno spot con le relative coordinate GPS ordinate e il calcolo automatico della lunghezza in metri tramite formula di Haversine quando non inserita manualmente. Testa inoltre la ricerca parametrica combinata (per categoria, ambiente *case-insensitive*, voto minimo e lunghezza massima), l'aggiornamento di uno spot esistente con risincronizzazione dei punti GPS e l'eliminazione completa di spot e categoria una volta liberata.

* **Divieti:** verifica che un divieto salvato riceva l'id, che i punti siano numerati nell'ordine della lista, che nome e note vengano ripuliti (note vuote salvate come assenti) e che il divieto non compaia tra gli spot né tra le loro coordinate; che l'aggiornamento sostituisca nome, note e tutti i punti; che `getDivieti` restituisca tutti i divieti con i loro punti, anche con lo stesso nome, ordinati per nome; che un divieto senza punti o inesistente venga rifiutato e che eliminarlo tolga anche i punti.

* **Condizioni al cambio di ambiente:** verifica che `getCondizioniNonPreviste` segnali le condizioni usate dalle pescate di uno spot e non previste dal nuovo ambiente (e nessuna se il nuovo ambiente le prevede tutte), e che il cambio di ambiente non tocchi i valori già salvati.

## 3. `test/pescate_repository_test.dart` (15 test)

Questa suite valida le operazioni, i filtri e le transazioni multi-tabella gestite da `PescateRepository`, l'unico componente che scrive pescate, riepiloghi, catture memorabili e pianificazioni:

* **Pianificazioni:** verifica inserimento, aggiornamento, filtro per spot e per intervallo di date ed eliminazione.

* **Pescate:** testa il salvataggio transazionale della pescata insieme ai valori delle condizioni, alle esche associate e alle foto allegate, la rilettura dei valori nell'ordine delle condizioni, l'aggiornamento automatico dello stato `battuto` dello spot, i filtri combinati (fascia oraria, valori di condizione, periodo) con eventuale limite sul numero di risultati, il rifiuto di due valori per la stessa condizione, di valori non salvati e di valori attribuiti alla condizione sbagliata, e la pulizia a cascata dei figli collegati all'eliminazione mantenendo integri spot ed esche; le icone dei valori scelti in ogni pescata, per l'elenco (solo i valori che ne hanno una).

* **Spot obbligatorio:** verifica che una nuova pescata senza spot (o con nome vuoto) venga rifiutata e che non si possa togliere lo spot a una pescata esistente; verifica poi che, eliminando lo spot, la pescata resti nello storico con spot nullo (`ON DELETE SET NULL`) e sia ancora modificabile.

* **Catture Memorabili e Dettaglio Completo:** verifica il salvataggio e il filtraggio delle catture con caratteristiche e foto, il cambio di specie in modifica, il blocco dell'associazione di caratteristiche appartenenti a una specie diversa, la creazione al volo di esche e caratteristiche nella stessa transazione della pescata (tramite `CatalogoRepository`) e la ricostruzione dell'intero aggregato `Pescata` tramite `getPescataCompleta`; le pescate in cui è usata un'esca (per la scheda dell'esca; dopo l'aggiornamento della pescata resta solo l'esca rimasta), le pescate con catture memorabili (per la stella nell'elenco), le pescate con foto proprie (per l'icona nell'elenco) e l'insieme di tutti i file usati da foto e anteprime di pescate, catture ed esche (per la pulizia all'avvio).

* **Riepiloghi Specie e Dettagli:** testa il salvataggio e l'aggiornamento dei riepiloghi con i dettagli per caratteristica attraverso `salvaPescata`, il rifiuto di un dettaglio superiore al totale, di una caratteristica di un'altra specie e della stessa specie ripetuta nella pescata, l'assenza di dati parziali dopo una transazione fallita e la rimozione dei riepiloghi; la creazione, nella stessa transazione, di una specie scritta al momento e il riuso di una esistente scritta con maiuscole e spazi diversi.

* **Specie cercate:** verifica che si salvino con la pescata, riconoscendo una specie del catalogo scritta con maiuscole e spazi diversi, creando quella nuova e salvando una volta sola una specie ripetuta; che modificando la pescata si sostituiscano e che eliminandola spariscano; che `ricavaSpecieCercateMancanti` dia a ogni pescata senza specie cercate quelle prese almeno una volta nel suo spot (anche a un cappotto), lasci com'è una pescata che le ha già, non ne dia a una pescata in uno spot dove non si è mai preso niente, e una seconda volta non cambi nulla.

* **Galleria:** verifica che `getGalleria` restituisca le catture da ricordare con la data e lo spot della loro pescata, dalla più recente e, nello stesso giorno, dall'ultima inserita; con le foto, e anche le catture senza foto.

* **Voto e sforzo:** verifica che il voto su come si è pescato e quanto si è pescato il tratto si salvino, si cambino e si tolgano, e che una pescata senza resti con i campi vuoti (il voto non diventa *normale*).

## 4. `test/catalogo_repository_test.dart` (15 test)

Questa suite verifica `CatalogoRepository`, che gestisce le anagrafiche personali del pescatore:

* **Specie:** testa inserimento, recupero ordinato alfabeticamente, ricerca testuale *case-insensitive* ed eliminazione; verifica poi, con una pescata reale, il blocco dell'eliminazione di una specie usata (`ElementoInUsoException` con il numero di pescate), la propagazione della rinomina a caratteristiche, obiettivi e riepiloghi (`ON UPDATE CASCADE`) e l'eliminazione a cascata di caratteristiche e obiettivi una volta liberata la specie.

* **Caratteristiche:** verifica salvataggio, aggiornamento, filtri per specie e per nome, eliminazione e il blocco del cambio di specie di una caratteristica già usata in un obiettivo.

* **Esche:** verifica inserimento e aggiornamento con zero, una o più foto, ordinamento, ricerca testuale *case-insensitive* ed eliminazione, comprese le foto collegate.

* **Creazione al volo con nome già esistente:** verifica la ricerca per nome senza distinzione di maiuscole e spazi (`getEscaPerNome`, `getCaratteristicaPerNome`); il riuso dell'esca o della caratteristica esistente quando quella nuova ha solo il nome; la `NomeDuplicatoException` (con l'id dell'elemento esistente) quando quella nuova porta foto o una descrizione diverse; l'annullamento completo della pescata o dell'obiettivo che si stava salvando.

* **Condizioni:** verifica le condizioni (Meteo e condizioni di prova) e i filtri per ambiente e per stato; la creazione di una condizione nuova con i suoi valori e il collegamento a un ambiente; la rinomina, l'aggiunta e l'eliminazione di valori non usati con l'ordine della scala; il rifiuto di eliminare un valore usato (con annullamento della modifica) e la sua disattivazione, che lo toglie dai valori attivi ma non dalla pescata; il blocco dell'eliminazione di una condizione usata (`ElementoInUsoException`); la copia dei collegamenti da un ambiente all'altro; le condizioni proposte nel form, che per una pescata già salvata includono anche condizioni non più previste e valori disattivati.

* **Elementi nascosti e utilizzo:** verifica che esche, specie e caratteristiche nascoste spariscano dagli elenchi *solo attivi* ma restino, con `attiva` falso, nella pescata che le usa, e che si possano mostrare di nuovo; il numero di pescate che usano ogni esca (anche tramite una cattura memorabile), specie e caratteristica e il numero di obiettivi per specie e caratteristica; il rifiuto di eliminare un'esca, una caratteristica o una specie usate, senza togliere nulla alle pescate, e l'eliminazione di quelle mai usate con i loro obiettivi; le icone di base dei valori del Meteo, cambiate e tolte; il Meteo che non si rinomina (le sole maiuscole sì) né si elimina, e le icone tolte dai valori delle altre condizioni; il nuovo ordine delle condizioni; la lettura e l'impostazione degli ambienti di una condizione.

## 5. `test/obiettivi_repository_test.dart` (2 test)

Questa suite verifica `ObiettiviRepository`: salvataggio e aggiornamento degli obiettivi (anche con una caratteristica creata al volo tramite il catalogo), filtri per anno, specie, caratteristica e tipologia (generici o legati a una caratteristica), eliminazione e rifiuto di un obiettivo collegato a una caratteristica di un'altra specie.

## 6. `test/meteo_repository_test.dart` (7 test)

Questa suite verifica `MeteoRepository`, l'archivio dei dati meteo storici, e la statistica sulla pioggia dello `StatisticheService`:

* **Intervalli e pescate da scaricare:** verifica che per una pescata si chiedano 31 giorni (30 precedenti più il giorno stesso) e le ore, in UTC, dalla mezzanotte locale del giorno prima a quella del giorno dopo; che sia da scaricare solo una pescata il cui spot ha coordinate, usando il primo punto del tratto, e che senza coordinate lo stato sia *non disponibile*.

* **Salvataggio e lettura:** verifica che i dati salvati rendano la pescata *scaricata* e vengano restituiti in ordine (31 giorni, ore in UTC, quota della cella); che il codice del tempo (WMO) di giorni e ore salvato e riletto; una seconda pescata nello stesso punto riusi la cella già nota e che risultino mancanti solo i giorni e le ore nuovi; il collegamento di una pescata a una cella già completa senza nuovi dati; la sostituzione di un dato riscaricato e la creazione di una cella distinta per lo stesso punto della griglia a un'altra quota.

* **Stato calcolato:** verifica che modificare lo spot senza cambiare il primo punto lasci il meteo *scaricato*, che cambiare il primo punto o la data della pescata lo renda *da scaricare* (e di nuovo *scaricato* tornando alla data originale), che rinominare o eliminare lo spot non tocchi i dati e che eliminando la pescata resti l'archivio.

* **Pioggia cumulata:** verifica la somma della pioggia sui 3, 14 e 30 giorni precedenti escludendo il giorno della pescata, il risultato nullo se il meteo non è scaricato e il rifiuto di finestre oltre i 30 giorni.

## 7. `test/meteo_service_test.dart` (8 test)

Questa suite verifica `MeteoService` senza accedere alla rete: un client HTTP simulato (`MockClient` del pacchetto `http`) risponde nel formato reale di Open-Meteo (`timeformat=unixtime`, scarto orario, blocchi `daily` e `hourly`) e registra le richieste ricevute. La data di "oggi" è fissata nel test.

* **Storico delle pescate:**
  * una pescata si scarica con una sola chiamata all'archivio delle previsioni passate, con i parametri corretti (coordinate del primo punto, intervallo di 31 giorni più un giorno di margine per lato, fuso orario, variabili, nessun modello imposto, `weather_code` tra le variabili giornaliere e orarie), e risulta collegata alla cella con 31 giorni, ore in UTC, pressione media calcolata dalle ore, codice del tempo di giorni e ore e solo le ore necessarie salvate;
  * una pescata di ieri si scarica subito con una sola chiamata, e i dati di oggi, non ancora conclusi, non vengono salvati;
  * due spot nella stessa cella della griglia ma a quote diverse ottengono celle distinte;
  * una pescata nello stesso punto e nello stesso giorno non richiede chiamate, una del giorno dopo richiede solo il giorno mancante;
  * le pescate della giornata in corso non vengono scaricate;
  * rete assente, errore HTTP del servizio e risposta in formato inatteso vengono contati come errori senza interrompere l'aggiornamento né salvare dati;
  * se il servizio non restituisce i dati di alcuni giorni la pescata resta incompleta e si completa al tentativo successivo.

* **Previsioni:** verifica che `getPrevisioni` chieda i giorni indicati all'API delle previsioni, restituisca giorni e ore senza salvarli e rifiuti un numero di giorni non valido.

## 8. `test/statistiche_service_test.dart` (25 test)

Questa suite verifica `StatisticheService`, il servizio di sola lettura per le statistiche.

* **Riepiloghi:** la lettura dei riepiloghi filtrati per pescata o per specie su più pescate, completi dei dettagli per caratteristica, e il risultato vuoto per una specie mai catturata.
* **Condizioni:** con una condizione di fantasia (Livello: Basso, Normale, Alto) e il Meteo osservato, ci sia una classifica per ogni condizione indicata in almeno una pescata (non per quelle mai usate), con i valori nell'ordine della scala; contino solo le pescate in cui la condizione è indicata, cappotti compresi, e per ognuna si sappia quante sono sul totale (3 su 5); il filtro valga anche qui.
* **Statistiche filtrate:** su uno storico di fantasia di sei pescate in due anni, due spot (un torrente dove si cercano trote e un lago dove si cercano cavedani, in due categorie) e due specie, verifica che:
  * senza pescate tutto sia a zero, le medie non esistano e non ci siano anni da scegliere;
  * il riepilogo conti le **giornate**: due spot nello stesso giorno sono un'uscita sola (5 giornate e 6 pescate), con media per giornata e quota di giornate senza catture;
  * il filtro per anno, anche fino a un certo giorno (per il confronto con lo stesso periodo dell'anno prima), e quelli per ambiente e categoria, anche combinati, contino solo le pescate giuste;
  * con il filtro per specie giornate e giornate senza catture contino solo le pescate in cui la specie si cercava: le uscite al lago non toccano le trote, i cappotti nel torrente sì; una trota presa per caso al lago conta tra le catture (anche nella sezione Specie e nell'andamento mensile, come cattura non cercata) ma non cambia giornate, media per giornata e cappotti;
  * con più specie insieme valga la stessa regola: la giornata conta se se ne cercava almeno una, ogni cattura vale per la media solo se la sua specie si cercava in quella pescata (una trota al lago tra i cavedani e un cavedano nel torrente tra le trote sono non cercate, e il cappotto nel torrente resta un cappotto anche per il gruppo), la sezione Specie mostra le specie scelte con tutte le loro catture e il filtro non dipende dall'ordine delle specie;
  * le medie per spot, categoria e fascia oraria contino le pescate (non le giornate), con le specie solo quelle in cui la specie si cercava (il lago a cavedani sparisce dalle trote anche con una trota presa per caso), e siano ordinate per media pesata;
  * la media pesata, sugli esempi del documento (Rio Alto, Rio Nuovo, Ponte Ruga, Fosso Secco), valga quanto atteso con media generale 2 e ordini i gruppi con il risultato confermato davanti allo spot promettente visitato una volta, che resta sopra lo spot costante, e il cappotto singolo in fondo; senza gruppi la media generale è 0;
  * con una caratteristica (le trote *Over 30*) riepilogo, andamento e medie per spot contino solo le catture con quella caratteristica, con le uscite che restano quelle in cui si cercava la trota (le giornate con sole trote piccole sono senza catture), e che cambiando specie la caratteristica si tolga; con più caratteristiche (*Over 30* e *Over 40*, segnate solo nella soglia più alta) le catture si sommino e il filtro non dipenda dal loro ordine;
  * con un meteo di fantasia per tre pescate, le classifiche sul meteo mettano ogni uscita nella classe giusta di pioggia dei giorni prima, andamento e livello della pressione, vento e temperatura, contino a parte le uscite senza meteo (anche con il filtro per specie) e misurino la pioggia sui giorni scelti; i giorni dall'ultima pioggia contino l'ultimo giorno con almeno 5 mm (una pioggia debole più recente non conta) e diano *più di 14 giorni* quando nei 30 giorni scaricati non ce n'è;
  * le classi del meteo abbiano le soglie attese: 45 mm di pioggia sono *molta* in 3 giorni, *tanta* in 7, *media* in 14 e *poca* in 30, la soglia appartiene alla classe sopra, i giorni dall'ultima pioggia cadano nelle classi 1, 2–3, 4–7, 8–14 e oltre 14, e i giorni di pioggia oltre 30 sono rifiutati;
  * una pescata il cui spot è stato eliminato conti nello storico ma non nei filtri sul luogo;
  * le statistiche per specie diano catture, giornate con almeno una cattura e caratteristiche, dalla specie più catturata, senza le specie mai prese nel filtro;
  * l'andamento mensile dia giornate e catture per ogni mese di ogni anno con almeno una giornata, anche filtrato per specie e anno.
  * con il **voto** su come si è pescato: senza voti nessuna correzione; votando tre pescate i fattori, calcolati sullo storico, siano quelli del calcolo a mano (*bene* 41/43, *normale* 1, *male* 41/35); la stima usi le catture corrette mentre catture e uscite restano quelle vere, le pescate senza voto non si correggano, la media generale sia sulle catture corrette e i fattori non cambino con il filtro (anno).
  * con lo **sforzo**: una pescata *poco* conta come un quarto di uscita nella stima e nella media generale (Ponte Ruga 3 + 1/4 uscite pesate), mentre uscite e catture restano quelle vere e uno spot con tutte le uscite intere non ha pesi;
* **Calcolo dei fattori del voto** (`FattoriVoto.calcola`, senza database):
  * senza voti nessuna correzione;
  * un calcolo a mano: 16 uscite comparabili con media 3, con due giornate per voto, danno *bene* 12/14 e *male* 12/10 (rapporti sull'atteso, 10 giornate neutre, fattori rispetto a *normale*);
  * una sola giornata *bene* da quattro volte il solito non porta il fattore a 0,25 ma resta tra 0,7 e 1;
  * lucci e alborelle nello stesso lago si confrontano ognuno con le proprie giornate: *bene* riduce le catture, *male* le aumenta, e con dieci volte le catture i fattori sono gli stessi;
  * con lo sforzo, una giornata *bene* in cui si è pescato poco il tratto si confronta con un quarto dell'atteso: il fattore di *bene* resta sotto 1 (calcolo a mano), mentre senza lo sforzo salirebbe sopra 1;
  * una giornata senza altre comparabili (l'unica a lucci) ha rapporto 1 e non cambia il fattore.

## 9. `test/spot_state_test.dart` (5 test)

Questa suite verifica lo stato degli spot gestito con Riverpod (`lib/ui/state/spot_state.dart`) sul database reale in memoria: nel contenitore dei provider (`ProviderContainer.test`) viene sostituito solo `databaseHelperProvider`, quindi è provata tutta la catena notifier → repository → SQLite. I nuovi tentativi automatici sono disattivati.

* **Lettura:** verifica che l'elenco degli spot si carichi in ordine alfabetico e che ambienti e categorie siano disponibili; che, se il repository non riesce a leggere, lo stato sia un errore senza nuovi tentativi automatici e che invalidare il provider (pulsante *Riprova*) rilegga il database.
* **Scrittura:** verifica che salvare uno spot aggiorni da solo sia l'elenco sia il dettaglio già osservati (coordinate e lunghezza calcolata); che rinominare ed eliminare uno spot aggiornino l'elenco; che un errore di salvataggio (ambiente inesistente) arrivi a chi salva lasciando l'elenco com'era.

## 10. `test/home_screen_test.dart` (3 test)

Questa suite sostituisce quella dell'elenco degli spot, tolto insieme alla sezione Spot della barra in basso (gli spot si cercano dalla mappa e si consultano nella loro scheda). Verifica la sezione da aprire all'avvio: quella salvata per nome; la posizione numerica salvata dalle versioni con tre sezioni (2, la Mappa, resta la Mappa; 1, la vecchia sezione Spot, riparte dalle Pescate); nessun valore o un valore sconosciuto riparte dalle Pescate.

## 11. `test/modulo_pescata_test.dart` (26 test)

Questa suite verifica le regole del modulo *Registra pescata* (`ModuloPescataNotifier` e `BozzaPescata`) senza interfaccia, sul database in memoria e con una data di "oggi" fissa (`orologioProvider`).

* **Controlli:** verifica che la bozza parta dalla data di oggi e che senza spot, fascia oraria e almeno una specie cercata non si possa salvare; che vengano segnalati, con messaggi per l'utente, la data futura, la temperatura dell'acqua fuori intervallo, la caratteristica che supera il totale e la specie ripetuta (anche con maiuscole diverse); che, corretti i dati, la bozza sia valida e accetti la virgola decimale.
* **Compilazione:** verifica che le condizioni proposte dipendano dall'ambiente dello spot (tutte per il torrente, solo il meteo per il lago), che toccare di nuovo un valore lo tolga e che passare a uno spot di un altro ambiente tolga i valori scelti; che un'esca nuova con il nome di una esistente (maiuscole e spazi diversi) selezioni quella e che la stessa esca nuova non si duplichi; che cambiare la specie di una riga ne tolga le caratteristiche; che una specie scritta al momento scelga quella del catalogo o una già scritta (senza duplicarla), resti in sospeso finché una riga la usa, venga segnalata da `specieScartata` solo quando togliere o cambiare la riga la scarterebbe, e non entri nel catalogo prima del salvataggio.
* **Modifiche non salvate:** verifica che il modulo appena aperto non risulti modificato, che una riga di catture vuota (o riportata a zero, anche con la specie scelta) non conti come modifica mentre fascia oraria e totali sì, e che lo spot già scelto all'apertura (pescata aperta dalla mappa) non sia una modifica dell'utente, a differenza del cambio di spot.
* **Foto:** verifica che aggiungere e togliere foto cambi la bozza e conti come modifica (togliendole tutte il modulo torna non modificato); che cambiare l'ordine delle foto conti come modifica e che l'ordine si conservi salvando; che le foto si salvino con la pescata, con percorsi relativi di foto e anteprima, e che riaprendo la pescata siano nella bozza senza risultare una modifica.
* **Catture memorabili:** verifica che le specie proponibili siano solo quelle con catture contate, con le loro caratteristiche contate; che una specie le cui catture sono già tutte memorabili e una caratteristica già usata tante volte quante è contata non si propongano più, tranne per la memorabile che si sta modificando; che cambiando le catture dopo aver aggiunto le memorabili il salvataggio sia bloccato con messaggi chiari (più memorabili che catture, caratteristica non più contata, specie tolta dalle catture); che togliendo dalla pescata un'esca usata da una memorabile (anche un'esca nuova, che viene scartata) la memorabile resti, senza esca e con il resto dei suoi dati; che togliendo la riga di una specie o cambiandone la specie le sue memorabili si tolgano (non se un'altra riga ha la stessa specie); che gli errori da mostrare subito sotto i campi (temperatura, specie ripetuta, caratteristica più del totale, problemi delle memorabili) coincidano con quelli del salvataggio (vedi `scelta_architetturale_controlli_dei_moduli.md`); che aggiungere, sostituire e togliere una cattura memorabile cambi la bozza (togliendola il modulo torna com'era); che le catture memorabili si salvino con la pescata (specie, esca, caratteristica, foto, descrizione) senza cambiare i conteggi, anche con una specie e un'esca nate con la pescata (l'esca è proprio quella appena creata, non un doppione); che riaprendo la pescata siano nella bozza senza risultare una modifica e che togliendone una e salvando sparisca.
* **Specie cercate:** verifica che la proposta metta una riga di catture per ogni specie cercata, che una nuova proposta tolga le righe vuote delle specie non più cercate ma tenga quelle con catture, che anche toccando a mano un chip compaia la riga della specie e togliendolo sparisca la sua riga ancora vuota (una specie nuova scritta al momento compresa), e che una riga senza totale non blocchi il salvataggio e non diventi un riepilogo (per quella specie la pescata è senza catture). Su uno storico di fantasia verifica che la proposta venga dall'ultima pescata nello spot fino alla data della pescata (registrando una pescata vecchia conta l'ultima fino a quel giorno), per uno spot mai pescato dall'ultima pescata della stessa categoria, e che senza spot o in una categoria senza pescate non ci sia proposta; che la proposta applicata non conti come scelta dell'utente mentre toccare un chip sì; che togliere una specie non dipenda da maiuscole e spazi; che una specie scritta al momento riconosca quella del catalogo, che una nuova nasca salvando la pescata e che riscritta nelle catture con un'altra grafia resti la stessa; che una specie solo cercata conti come usata nel catalogo; che riaprendo una pescata le specie cercate siano nella bozza senza risultare una modifica, che la proposta non venga dalla pescata stessa e che cambiandole e salvando si aggiornino.
* **Voto:** verifica che il voto parta vuoto, si scelga e si cambi (è una modifica), che toccando di nuovo quello scelto si tolga (il modulo torna non modificato) e che passi alla pescata da salvare.
* **Sforzo:** verifica che quanto si è pescato il tratto parta vuoto, si scelga (è una modifica), si tolga (il modulo torna non modificato) e passi alla pescata da salvare.
* **Salvataggio:** verifica che il salvataggio registri la pescata completa (spot, data, fascia, temperatura, note ripulite, valore della condizione, esca esistente ed esca nuova con la sua descrizione, riepiloghi con dettagli) e che subito dopo l'elenco delle pescate, lo stato *battuto* dello spot e il catalogo delle esche risultino aggiornati; che una specie nuova entri nel catalogo (e nel provider delle specie) solo salvando la pescata.

## 12. `test/registra_pescata_screen_test.dart` (6 test)

Questa suite verifica la schermata `RegistraPescataScreen` senza database: spot, specie ed esche sono sostituiti da dati preparati nel test.

* salvando il modulo vuoto il pulsante smette di mostrare il salvataggio in corso e compare il dialogo con i problemi (spot, fascia oraria e specie cercata mancanti);
* le specie cercate si scelgono con i chip; *Altra specie* aggiunge una specie nuova, che compare scelta e segnata come *nuova* e, tolta, sparisce dai chip;
* scegliere una fascia oraria la evidenzia, selezionare un'esca aggiorna il conteggio delle selezionate e aggiungere una specie con il suo totale aggiorna il totale della pescata;
* una temperatura dell'acqua fuori intervallo si segnala subito sotto il campo e il messaggio sparisce correggendola;
* senza catture contate *Aggiungi cattura memorabile* è disattivato e un testo spiega che la cattura memorabile è una delle catture;
* *Nuova esca* apre il modulo completo dell'esca (con le foto e l'avviso che l'esca entra nel catalogo solo salvando la pescata); l'esca nuova compare selezionata e segnata come *nuova*; toglierla apre la richiesta di conferma (annullando resta, confermando viene scartata), mentre un'esca del catalogo si toglie senza domande.

## 13. `test/modulo_spot_test.dart` (12 test)

Questa suite verifica il modulo dello spot (`ModuloSpotNotifier`, `BozzaSpot` e `leggiCoordinata`) senza interfaccia, sul database in memoria.

* **Lettura dei punti:** verifica che `leggiCoordinata` riconosca i formati copiati da Google Maps (due numeri con punto o virgola decimale, separati da virgola, spazio o punto e virgola; gradi-primi-secondi; link completo con il punto o con la vista) e rifiuti testo qualsiasi, un numero solo, coordinate fuori intervallo e i link brevi senza coordinate.
* **Compilazione:** verifica i messaggi per nome mancante o già usato (anche con maiuscole diverse), categoria, ambiente e tratto mancanti (basta un punto), voto e lunghezza non validi (gli stessi errori, per nome già usato, voto e lunghezza, si vedono subito sotto i campi), e che la virgola decimale sia accettata; che i punti si aggiungano, spostino e tolgano, e che con due punti la lunghezza scritta a mano sia ignorata a favore di quella calcolata; che la difficoltà si tolga toccandola di nuovo.
* **Altitudine:** con un modello del terreno finto, l'altitudine di uno spot nuovo si calcola appena ci sono i punti, prima di salvare, e si salva con lo spot (aprendo la scheda non si chiede più niente); modificando uno spot senza cambiarne i punti resta quella salvata, senza richieste; cambiando i punti si salva quella dei punti nuovi.
* **Modifiche non salvate:** verifica che il modulo appena aperto non risulti modificato e che un testo scritto e poi cancellato non conti; che, modificando uno spot esistente, aggiungere un punto al tratto sia una modifica e toglierlo torni allo stato iniziale, e che conti anche la difficoltà.
* **Salvataggio:** verifica che uno spot nuovo, con una categoria scritta nel modulo (che entra nel catalogo solo salvando), si salvi con i punti, la lunghezza calcolata, l'accessibilità e le note ripulite; che rinominando lo spot e passando dal torrente al lago venga proposto di collegare il solo *Livello* usato nelle pescate (il meteo è già previsto per il lago), che dopo il collegamento il lago preveda entrambe e che la pescata segua il nuovo nome; che eliminando lo spot le sue pescate restino senza spot; che una categoria scritta al momento scelga quella esistente con lo stesso nome (maiuscole e spazi diversi), che `categoriaScartata` segnali quando sceglierne un'altra scarterebbe quella nuova e che un modulo abbandonato non lasci categorie nel catalogo.

## 14. `test/modulo_spot_screen_test.dart` (3 test)

Questa suite verifica la schermata `ModuloSpotScreen` senza database (spot, categorie e ambienti preparati nel test):

* per uno spot nuovo non c'è il pulsante di eliminazione e salvando il modulo vuoto compare il dialogo con nome, categoria, ambiente e tratto mancanti;
* un testo che non è un punto mostra l'errore sotto il campo, mentre un punto valido, confermato con il pulsante *Aggiungi punto*, viene aggiunto all'elenco come primo punto, quello del meteo, e l'altitudine compare subito (con un modello del terreno finto);
* senza modifiche la freccia indietro chiude subito il modulo; dopo aver scritto il nome chiede *Uscire senza salvare?*: *Annulla* resta nel modulo, *Esci* lo chiude.

## 15. `test/pescate_state_test.dart` (4 test)

Questa suite verifica lo stato delle pescate (`pescate_state.dart`) e il modulo della pescata in modifica, sul database in memoria, con una data di "oggi" fissa e un Open-Meteo finto (`test/supporto/open_meteo_finto.dart`, condiviso con `meteo_service_test.dart`): nessuna richiesta esce dal test.

* **Elenco:** verifica che l'elenco sia dalla più recente e che i totali delle catture e le pescate con il meteo da scaricare si aggiornino da soli dopo un salvataggio e un'eliminazione; che scaricare il meteo faccia una sola richiesta, porti la pescata a *scaricato*, renda disponibile la pioggia dei giorni precedenti, svuoti l'elenco del meteo mancante e produca il messaggio per l'utente, e che un secondo aggiornamento non faccia richieste e dica che è già tutto scaricato.
* **Modifica:** verifica che il modulo aperto su una pescata salvata parta dai suoi dati (spot, fascia, temperatura, note, valore della condizione, esca, catture con caratteristiche, specie cercate), che le condizioni del modulo includano quelle usate, che una riga aggiunta riceva una chiave nuova e che il salvataggio aggiorni la stessa pescata (stesso id, nessuna pescata in più, dettagli e totali aggiornati); che una pescata rimasta senza spot si possa modificare senza sceglierne uno.

## 16. `test/elenco_pescate_screen_test.dart` (6 test)

Questa suite verifica la schermata `ElencoPescateScreen` senza database (pescate, totali e meteo mancante preparati nel test):

* le pescate compaiono divise per mese e raggruppate per giorno: l'intestazione di ogni giornata riporta data, numero di tratti e catture totali (al singolare o al plurale); ogni riga ha spot (o *Spot eliminato*), fascia con le icone delle condizioni osservate (un nome di icona sconosciuto si ignora) e le icone delle catture memorabili e delle foto solo per le pescate che ne hanno, totale delle catture e l'icona del meteo da scaricare solo dove serve;
* le pescate dello stesso giorno stanno nello stesso blocco, in ordine di fascia oraria (alba, mattina, …), anche se il database le restituisce in altro ordine; il raggruppamento mantiene i giorni dal più recente e un elenco vuoto non produce giornate;
* in alto c'è l'icona *Catture da ricordare* che apre la galleria;
* lo sforzo compare come icona (la stessa clessidra) solo per *poco* e *in parte*, con il livello nella spiegazione al tocco prolungato; *tutto* e senza indicazione non hanno icona;
* senza pescate compare l'invito a registrarne una, con il pulsante *Registra la prima pescata*;
* al primo avvio (nessuno spot) compare il benvenuto, che spiega da dove partire (lo spot si crea con la prima pescata o con *Disegna* sulla Mappa) e propone di ripristinare un backup.

## 17. `test/migrazioni_test.dart` (18 test)

Verifica l'aggiornamento dello schema tra versioni (vedi `scelta_architetturale_migrazioni_del_database.md`). I test lavorano su file veri in una cartella temporanea, perché un database in memoria sparisce alla chiusura e non si potrebbe riaprirlo con una versione nuova. Si appoggiano alle fotografie dello schema in `test/schemi/` (istruzioni `CREATE` e dati iniziali di ogni versione) e a `test/supporto/fotografia_schema.dart`, che le scatta, le ricarica e confronta due database (schema normalizzato e contenuto di tutte le tabelle).

* **Schema attuale:** `onCreate` crea esattamente lo schema della fotografia della versione attuale, quindi una modifica allo schema senza alzare la versione fa fallire il test; alla prima esecuzione dopo aver alzato la versione il test scatta la fotografia nuova e chiede di controllarla. Ogni versione fotografata precedente, aperta dall'app, viene aggiornata alla versione attuale e risulta identica a un database nuovo. I passaggi registrati vanno dalla versione 2 a quella attuale senza buchi. Un database della prima stesura della versione 3, con la colonna `icona` e un valore usato in una pescata, aggiornato alla 4 perde la colonna, tiene il valore della pescata con la chiave esterna funzionante e ha lo stesso schema di un database nuovo. Se l'archivio meteo contiene giorni senza codice del tempo, l'aggiornamento alla 5 lo svuota (giorni, ore e collegamenti delle pescate) lasciando pescate e celle; un archivio che ha già i codici resta com'è. L'aggiornamento alla 6 toglie *Plumbeo* e *Ventoso* dal Meteo solo se nessuna pescata li usa, dà le icone ai valori di base e rinumera i valori rimasti come in un database nuovo, con le pescate che seguono il nuovo numero e nessuna chiave esterna rotta. L'aggiornamento alla 7 dà a ogni pescata come specie cercate quelle prese almeno una volta nel suo spot (anche a un cappotto in quello spot), più quelle prese nella pescata stessa se è rimasta senza spot, e nessuna a una pescata in uno spot dove non si è mai preso niente.
* **Versione 8:** il voto si aggiunge vuoto alle pescate già registrate e accetta solo *male*, *normale* e *bene*.
* **Versione 9:** lo sforzo si aggiunge vuoto alle pescate già registrate (il voto resta) e accetta solo *poco*, *parte* e *tutto*.
* **Versione 10:** un database nuovo ha come unica condizione il Meteo, con i suoi valori e le icone, in tutti e quattro gli ambienti; aggiornando un database con una pescata che usa Livello e Meteo, il Livello resta con tutti i suoi valori, Trasparenza e Fondo (mai usati) si tolgono, le condizioni si riordinano e la pescata ha ancora i suoi valori. Il test della versione 6 sulla rinumerazione ora si aspetta per *Pioggia* il numero di un database nuovo, perché dopo la versione 10 i valori del Meteo partono da 1.
* **Meccanismo, con passaggi finti:** ricostruire la tabella `Spot` con un vincolo in più non tocca coordinate, pianificazioni e pescate (le azioni a cascata non partono), ricrea gli indici, lascia le chiavi esterne attive e funzionanti sulla tabella nuova e applica il nuovo vincolo; un passaggio che fallisce, o che lascia righe senza la riga a cui puntano, annulla l'intero aggiornamento lasciando versione e dati come prima; un passaggio mancante blocca l'aggiornamento; un database più recente dell'app non viene aperto né modificato.

## 18. `test/colori_mappa_test.dart` (10 test)

Verifica, senza widget, i colori della mappa: le sei fasce del voto larghe un punto (meno di 5, 5–5,5, 6–6,5, 7–7,5, 8–8,5, 9 e oltre) con i valori di confine, tutte di colori diversi; il bianco per gli spot senza voto e la difficoltà non indicata, che nessuna scala né la tavolozza usano; per chi è daltonico, la luminosità che cresce sempre con il voto e cala con la difficoltà; lo stato *battuto* in blu e quello mai pescato in bianco; la legenda del voto ordinata dal migliore, con la voce *senza voto* solo se serve; i colori fissi, distinti e della tavolozza per daltonici degli ambienti di base; gli ambienti aggiunti con colori diversi tra loro e da quelli di base; i colori delle prime otto categorie tutti diversi, assegnati in ordine alfabetico senza distinguere maiuscole e spazi; la legenda per categoria con i soli valori presenti, una volta sola e in ordine alfabetico; le legende fisse di difficoltà e accessibilità.

## 19. `test/tratto_in_modifica_test.dart` (3 test)

Verifica, senza mappa, le operazioni del disegno di un tratto: aggiungere punti, inserire un punto a metà di un segmento e toglierne uno, con l'ordine sempre ricalcolato e la lunghezza; un trascinamento formato da molti spostamenti che si annulla in un colpo solo, come ogni altra operazione, fino a tornare al tratto vuoto; svuotare il tratto e annullare; il confronto con i punti di partenza (`modificato`), usato per chiedere conferma prima di uscire senza salvare.

## 20. `test/mappa_state_test.dart` (3 test)

Verifica lo stato della mappa su un database in memoria: gli spot sulla mappa con le loro coordinate seguono da soli il salvataggio di uno spot, una pescata (lo spot diventa *battuto* e cambia colore nella vista per stato) e l'eliminazione; i divieti si salvano, si aggiornano e si eliminano, un divieto senza punti viene rifiutato lasciando l'elenco com'era, e i divieti non compaiono tra gli spot. Verifica anche la combinazione dei filtri per stato, ambiente e categoria (senza distinzione di maiuscole), l'azzeramento dei filtri e che colorazione e sfondo restino.

## 21. `test/modulo_divieto_screen_test.dart` (3 test)

Verifica il modulo del divieto con un elenco di divieti finto: i problemi segnalati (nome mancante, nessun punto); il numero di punti e la lunghezza del tratto appena disegnato; il dialogo che chiede il nome e il salvataggio di nome, note e punti con ritorno alla pagina precedente; l'eliminazione di un divieto esistente dopo la conferma.

## 22. `test/backup_service_test.dart` (15 test)

Verifica il servizio di backup e ripristino su file veri in una cartella temporanea (il ripristino sostituisce il file del database), con soli dati di fantasia.

* **Creazione e lettura:** il nome proposto riporta data e ora e la dimensione del file si scrive in byte, KB o MB; il backup letto riporta la data di creazione, la versione dello schema e il numero di spot, divieti, pescate e catture; anche la copia di riserva usata senza `VACUUM INTO` (telefoni con SQLite precedente alla 3.27) e il backup di un database in memoria sono validi.
* **Ripristino:** i dati attuali vengono sostituiti da quelli del backup (un divieto eliminato dopo il backup torna, uno aggiunto dopo sparisce) e il database riaperto ha le chiavi esterne attive; un backup della versione 1 dello schema viene portato alla versione attuale dalle migrazioni e si usa normalmente; se il database del backup non si apre (versione più recente dell'app) i dati attuali restano e non rimane la copia messa da parte; le foto finiscono nel backup e il ripristino rimette la cartella com'era al momento del backup (foto cambiate ripristinate, foto nuove tolte).
* **File non validi:** vengono rifiutati, con il motivo specifico in parole e senza toccare i dati, un file vuoto, un file che non è uno ZIP, uno ZIP troncato a metà, uno ZIP senza manifesto o senza database, un manifesto di un altro formato, un backup di una versione più recente del formato o dello schema, un database danneggiato e una foto con un percorso che esce dalla sua cartella.

## 23. `test/backup_screen_test.dart` (5 test)

Verifica la schermata `BackupScreen` con un servizio finto e finestre di salvataggio e scelta finte: il backup viene salvato con il nome proposto e la schermata ne conferma data, ora e dimensione, e se l'utente chiude la condivisione senza scegliere dove salvarlo lo avvisa di riprovare; scelto un backup compare il riepilogo (data, spot, divieti, pescate e catture), *Ripristina* chiede conferma, *Annulla* non tocca i dati e *Sostituisci* esegue il ripristino e mostra *Ripristino completato*; un file non valido mostra il motivo senza il pulsante *Ripristina*; un ripristino fallito dice che i dati sono rimasti quelli di prima.

## 24. `test/import_service_test.dart` (4 test)

Verifica l'import dello storico (`ImportService`, solo in modalità debug) su un database in memoria, con dati di fantasia: un file valido importa ambienti, specie, spot, divieti e pescate collegati tra loro; un file non valido o di un altro formato viene rifiutato prima di scrivere; vengono segnalati spot ripetuti, riferimenti sconosciuti e catture incoerenti; su un diario che contiene già dei dati l'import non si fa.

## 25. `test/memoria_ui_test.dart` (4 test)

Verifica la memoria delle scelte dell'interfaccia (`MemoriaUi`, in RAM): senza scelte salvate la mappa parte con OpenStreetMap e la colorazione per voto; sfondo e colorazione scelti vengono salvati e ritrovati da un nuovo avvio (nuovo contenitore dei provider, stessa memoria); un valore salvato che non esiste più viene ignorato; numeri e testi si scrivono e si rileggono.

## 26. `test/strati_mappa_test.dart` (2 test)

Verifica le impostazioni delle tessere della mappa: entrambi gli sfondi (OpenStreetMap e OpenTopoMap) tengono in memoria più tessere fuori dallo schermo di quelle predefinite di flutter_map, e le tessere salvate nella cache si usano per 30 giorni.

## 27. `test/cataloghi_screen_test.dart` (10 test)

Verifica le schermate dei cataloghi con un `CatalogoRepository` finto in memoria e dati di fantasia:

* **Esche:** ogni esca mostra in quante pescate è usata; per un'esca usata il menu propone *Nascondi* e non *Elimina*; un'esca nascosta passa sotto *Nascoste* con la sua nota e torna tra le altre con *Mostra nei moduli*; un'esca mai usata si elimina dopo la conferma; una nuova esca con il nome di una esistente (con maiuscole e spazi diversi) non viene creata e compare l'avviso; la riga di un'esca con foto mostra la miniatura, quella senza foto un'icona; nel modulo dell'esca (con i pulsanti *Dalla galleria* e *Scatta*) si cambiano descrizione e foto e il salvataggio le passa al repository, lasciando l'esca attiva; uscendo dal modulo con modifiche non salvate si chiede conferma e l'esca resta com'era.
* **Modulo della condizione:** un valore mai usato si può togliere, uno usato ha solo l'interruttore per disattivarlo e mostra in quante pescate compare; le condizioni diverse dal Meteo non hanno il pulsante dell'icona; aggiunti un valore e un ambiente, il salvataggio passa al repository i valori nell'ordine e gli ambienti, e il modulo si chiude; nel Meteo il nome non si modifica e non c'è il pulsante per eliminarlo, mentre l'icona di un valore si cambia dalla griglia e viene salvata; un valore senza nome blocca il salvataggio con l'elenco dei problemi.

## 28. `test/vento_test.dart` (14 test)

Verifica i calcoli sul vento, con coordinate di fantasia e orari confrontati in UTC, così i test non dipendono dal fuso del computer:

* **Nomi:** i nomi della rosa dei venti in 8 settori di 45° centrati sulle direzioni (22° è ancora Tramontana, 23° è Grecale, 360° torna Tramontana).
* **Sole e fasce:** alba e tramonto ai due solstizi entro 5 minuti dai valori attesi; nessun orario vicino al polo in inverno; le fasce seguono il sole (alba da un'ora prima a due ore dopo il sorgere, tramonto da due ore prima a un'ora dopo) e coprono la giornata da mezzanotte a mezzanotte senza buchi né sovrapposizioni.
* **Media:** sono contate solo le ore del periodo (inizio incluso, fine esclusa); la direzione prevalente è la media dei vettori (350° e 10° danno 0°) e il vento più forte pesa di più; con calma piatta non c'è direzione, senza dati non c'è media.
* **Tempo nel periodo:** vince il codice più frequente e non il più intenso (tre ore serene e una di temporale danno sereno); a parità vince il più intenso; contano solo le ore del periodo; senza codici non c'è risultato.
* **Pressione:** media nelle ore della pescata e variazione rispetto alle stesse ore del giorno prima (un calo di 6 hPa è *in calo*); senza le ore del giorno prima non c'è variazione; sotto i 3 hPa è *stabile*.

## 29. `test/scelta_spot_test.dart` (3 test)

Verifica il pannello per scegliere lo spot della pescata, con 301 spot di fantasia: costruisce solo le righe visibili (meno di 40, non 301) e segna lo spot già scelto; la ricerca trova per nome, categoria o ambiente, dice quando non trova niente, e toccando uno spot lo restituisce. I risultati sono in ordine di pertinenza: prima gli spot il cui nome inizia con il testo cercato, poi quelli che lo contengono nel nome, poi quelli della categoria e infine quelli dell'ambiente ("gio" propone "Giongo" prima degli spot della categoria "Val Taleggio"); maiuscole e spazi ai lati non contano.

## 30. `test/foto_service_test.dart` (6 test)

Verifica `FotoService` e `ArchivioFoto` su file veri in una cartella temporanea, con una galleria e una fotocamera finte (nessuna foto reale):

* **Acquisizione:** le foto della galleria vengono copiate nella cartella con un nome unico (data, ora e quattro caratteri), percorsi relativi e anteprima in `anteprime/`, e i file temporanei non restano; lo scatto annullato o la galleria chiusa non producono foto; se l'anteprima non si crea si usa una copia della foto.
* **Pulizia:** `eliminaOrfane` toglie solo foto e anteprime che il database non usa e non fa nulla se la cartella non esiste ancora.
* **ArchivioFoto:** cancella i file dai percorsi relativi alla cartella e ignora quelli che non esistono.

## 31. `test/scheda_spot_test.dart` (11 test)

Verifica la scheda dello spot senza database (spot, pescate e catture di fantasia preparati nel test):

* **Riepilogo:** conta le pescate, le giornate diverse (alba e sera dello stesso giorno sono una giornata), l'ultima giornata e le catture (le giornate compaiono solo se sono meno delle pescate); uno spot mai pescato non ha ultima giornata. Le pescate dello spot vengono dall'elenco, nello stesso ordine, e uno spot senza pescate ne ha zero.
* **Schermata:** mostra nome, categoria e ambiente (in due etichette), voto, difficoltà, accessibilità, lunghezza, punti complicati e note, senza campi da compilare, con *Modifica* e *Registra pescata qui*; mostra il riepilogo in cima, prima delle informazioni, in riquadri separati, ognuno con la sua etichetta (*Pescate*, *Ultima giornata*, *Catture in tutto*), così il totale delle catture non sembra quello dell'ultima giornata; elenca solo le pescate di quello spot con le loro catture e, toccandone una, apre la sua scheda; per uno spot senza voto, difficoltà né punti mostra *Senza voto*, *Non indicata* e l'avviso sul meteo; uno spot che non esiste più lo dice e non offre i pulsanti.
* **Mappa del tratto:** la richiesta di mostrare uno spot sulla mappa resta finché la mappa non la esegue; la piccola mappa compare solo per gli spot con almeno un punto (senza scaricare tessere durante i test) e, toccandola, la scheda si chiude tornando alla schermata principale con la richiesta di mostrare lo spot.
* **Altitudine:** con un'altitudine già calcolata (niente modello del terreno nei test) la scheda mostra *circa 820 m (da 790 a 850)*; uno spot senza punti non ha la riga dell'altitudine; senza internet compare *Non calcolata: serve internet* e *Riprova* rifà il calcolo, che mostra la sola quota quando minima e massima coincidono.
* **Collegamenti:** dagli spot filtrati dei Cataloghi (spot di una categoria o di un ambiente) toccando uno spot si apre la sua scheda, non più la modifica.

## 32. `test/mappa_screen_test.dart` (5 test)

Verifica la ricerca di uno spot sulla mappa, con spot e coordinate di fantasia, senza database e senza scaricare tessere: scegliendo uno spot dall'elenco (cercato per nome) si apre il suo pannello, con *Registra pescata qui* e *Dettagli* e l'altitudine se è già stata calcolata, senza avvisi; uno spot nascosto dai filtri lo dice, e *Togli i filtri* li azzera; uno spot senza punti dice che non ha punti sulla mappa. Senza nessuno spot, al posto della legenda compare il riquadro che spiega come disegnare il primo con *Disegna*; con degli spot il riquadro non c'è.

## 33. `test/scheda_esca_test.dart` (5 test)

Verifica la scheda dell'esca senza database, con esche e pescate di fantasia: mostra nome, foto (senza la ✕), riepilogo (*Pescate* con le giornate, *Ultima giornata*), descrizione ed elenco delle pescate con spot e fascia (anche per uno spot eliminato), senza campi da compilare e con *Modifica*; toccando una pescata si apre la sua scheda; un'esca nascosta e mai usata lo dice e non ha l'elenco; un'esca che non esiste più lo dice; dal catalogo delle esche, toccando una riga si apre la scheda.

## 34. `test/cattura_memorabile_test.dart` (6 test)

Verifica la pagina e la scheda di una cattura memorabile senza database, con specie, caratteristiche ed esche di fantasia come le passa il modulo della pescata:

* senza specie la cattura non si aggiunge e compare *Scegli la specie*; scelte specie, caratteristica (tra quelle contate per quella specie), esca (tra quelle della pescata) e descrizione, *Aggiungi alla pescata* restituisce la cattura al modulo con la descrizione ripulita;
* riaprendo una cattura e cambiando specie, prima si chiede conferma e poi le caratteristiche scelte si tolgono (la nuova specie non ne ha di contate); l'esca si sceglie toccandola e si toglie toccandola di nuovo, senza una voce *Nessuna*;
* uscendo con modifiche si chiede conferma e, confermando, al modulo non torna niente;
* la scheda in sola lettura mostra specie, spot e data, esca, caratteristiche e descrizione, senza campi da compilare, con *Modifica* ed *Elimina*;
* la matita apre il modulo con la specie ancora sceglibile (la cattura che si modifica non conta tra quelle già memorabili) e salva solo quella cattura, con il suo id e la sua pescata;
* il cestino chiede conferma, elimina la cattura e chiude la scheda;
* aperta dalla pescata la scheda non ha *Apri la pescata* (c'è solo se aperta dalla galleria).

## 35. `test/foto_widgets_test.dart` (3 test)

Verifica il riordino delle foto nei moduli (pescata, esca, cattura memorabile), con percorsi di fantasia: tenendo premuta un'anteprima e trascinandola oltre le altre, l'elenco arriva nel nuovo ordine con le stesse foto; senza la funzione di riordino (nelle schede) o con una foto sola le anteprime non si spostano; la sezione *Foto* dei moduli spiega come spostarle quando ce n'è più di una.

## 36. `test/statistiche_screen_test.dart` (18 test)

Questa suite verifica il menu `StatisticheScreen` e le pagine Panoramica, Dove, Quando e Condizioni senza database (risultati, anni, ambienti, categorie e specie preparati nel test; i calcoli sono in `statistiche_service_test.dart`):

* il menu ha le sue schede (Condizioni e Assistente comprese), con giornate e catture su Panoramica e gli obiettivi raggiunti dell'anno in corso su Obiettivi, e senza filtro nessun promemoria; il filtro scelto in Panoramica si ritrova in Dove, il menu lo ricorda con "Filtri attivi" e *Azzera* lo toglie;
* il riepilogo mostra giornate, catture, media per giornata senza le catture non cercate, giornate senza catture con la quota e la riga delle catture prese mentre si cercava altro; senza anno non c'è confronto; le specie mostrano le giornate in cui sono state prese e, in piccole etichette accanto, le caratteristiche con le loro catture; c'è il grafico dell'andamento con la scelta *Catture* / *Media per giornata*;
* toccando una specie il filtro passa a quella (il riepilogo ne mostra il nome in cima) e compare *Azzera*, che riporta a tutte le specie;
* con una specie sola compare il chip *Caratteristica*: il riepilogo dice quante catture hanno ciascuna caratteristica; scegliendone una il riepilogo ne mostra il nome accanto alla specie, scegliendone due mostra entrambi i nomi e l'avviso che le catture si sommano; aggiungendo un'altra specie le caratteristiche e il loro chip spariscono;
* dal pannello delle specie se ne scelgono più di una, le specie nascoste non si propongono e il chip mostra le specie scelte;
* scegliendo l'anno in corso dal pannello del periodo compare il confronto con l'anno prima fino allo stesso giorno, con le variazioni e la media dell'anno prima;
* in Dove categorie e spot mostrano la stima e sotto il dato reale, e accanto allo spot la targhetta con la sua categoria (con le catture prese mentre si cercava altro); gli spot sono i primi 10, gli altri con *Mostra tutti*; toccando una categoria il filtro passa a quella; le fasce non ci sono: in Quando sono nell'ordine della giornata, e lì non ci sono gli spot;
* la sezione Meteo dice su quante uscite con meteo si basa, mostra le classi nel loro ordine naturale con le loro soglie, scegliendo 3 giorni le soglie della pioggia si riducono, i 30 giorni non sono proposti e i giorni dall'ultima pioggia compaiono nel loro ordine con la soglia scritta;
* la spiegazione delle classifiche non occupa spazio nella pagina: la «i» in alto, in Dove e in Quando, apre il pannello; il pannello dice sempre come conta lo sforzo (un quarto, metà); la correzione per il voto parte spenta (il pannello dice che il voto non cambia la stima), si accende con l'interruttore e la scelta resta nella memoria dell'interfaccia; accesa e senza uscite votate dice che non c'è correzione, accesa e con le uscite votate mostra il numero di uscite votate e i fattori di *bene* e *male*; non ci sono né una classifica né un filtro per voto;
* con uscite che contano meno per lo sforzo la riga di ogni voce resta con le uscite vere;
* medie e stime sotto 1 hanno due decimali (0,24 e 0,15, che con una cifra sarebbero entrambe 0,2), da 1 in su una;
* in Quando c'è il meteo osservato, con quante uscite lo hanno indicato, e non le altre condizioni; in Condizioni si vede una condizione alla volta (la prima oltre al meteo), con i valori nell'ordine della scala e quante uscite la hanno indicata; il chip apre l'elenco senza il meteo, la scelta cambia la classifica e si ricorda; senza condizioni oltre al meteo la pagina spiega come aggiungerle;
* senza pescate la schermata lo dice.

## 37. `test/galleria_screen_test.dart` (6 test)

Verifica la galleria delle catture da ricordare senza database (catture di fantasia come le dà il repository, già dalla più recente):

* `filtraGalleria` tiene solo l'anno e la specie scelti, nello stesso ordine; le scelte dei filtri sono gli anni dal più recente e le specie in ordine alfabetico;
* la griglia ha una casella per cattura con specie e data (senza il giorno della settimana) e il numero di catture; senza foto c'è l'icona del pesce;
* scegliendo anno e specie la griglia si riduce e il numero si aggiorna; le specie proposte vengono da tutte le catture, non solo da quelle già filtrate; senza risultati lo dice; *Azzera* riporta a tutte;
* toccando una casella si apre la scheda della cattura giusta, con *Apri la pescata*;
* senza catture da ricordare dice dove si aggiungono e non mostra i filtri.

## 38. `test/obiettivi_test.dart` (11 test)

Verifica gli obiettivi annuali ([REQ-FUN-11]) su dati di fantasia (trote e cavedani a Ponte Ruga):

* **Catture dal database:** `getCatturePerObiettivo` somma i riepiloghi della specie (o i dettagli della caratteristica) solo nelle pescate dell'anno dell'obiettivo, anche le trote prese mentre si cercavano cavedani; un obiettivo senza catture vale 0; con l'anno restituisce solo i suoi obiettivi. `leggiProgressi` mette per la stessa specie prima l'obiettivo generico e poi quello con la caratteristica.
* **Obiettivi appena raggiunti:** con 3 trote su 5 nessun obiettivo è raggiunto; la pescata con altre 2 trote lo fa raggiungere e viene segnalato con 5 catture; la pescata successiva non lo segnala di nuovo; senza la lettura di prima non c'è avviso.
* **Regole:** raggiunto, catture mancanti e parte della barra (al massimo piena anche oltre l'obiettivo); un secondo obiettivo per la stessa specie, o per la stessa caratteristica anche scritta ora con maiuscole e spazi diversi, nello stesso anno viene rifiutato, mentre si può modificare quello esistente o farne uno per un altro anno o un'altra specie; la quantità deve essere almeno 1; gli anni da scegliere sono il prossimo, quello in corso e quelli con pescate o obiettivi, dal più recente; il testo dell'avviso per uno o più obiettivi.
* **Schermata (senza database):** per l'anno in corso barre, catture su quelle da fare, quante ne mancano e quanti obiettivi sono raggiunti; per un anno concluso la riga "concluso" e quante catture sono mancate; un anno senza obiettivi spiega come aggiungerli; toccando un obiettivo si apre il modulo per modificarlo, con il cestino e la quantità; il modulo nuovo non ha il cestino e senza specie non si salva.

## 39. `test/assistente_test.dart` (9 test)

Verifica le parti dell'assistente che non usano la rete ([REQ-FUN-22]):

* **Controllo delle query:** passano una SELECT o un WITH, anche con il punto e virgola finale, con parole come *Delete* dentro una stringa e con la funzione `replace`; sono rifiutati DELETE, UPDATE, un DELETE dopo un WITH, due istruzioni, PRAGMA, ATTACH, i commenti, una stringa non chiusa e la query vuota. Il limite chiede una riga in più del massimo, per sapere se il risultato è tagliato.
* **Risposta:** il piano si legge dal JSON e torna uguale, anche senza spiegazione (piani salvati prima) e con la spiegazione; l'AI può dire che non si può rispondere; tipo sconosciuto e query mancante sono rifiutati. La frase si compila sul telefono con la prima riga, il numero di righe e i totali, con i decimali come nelle statistiche; un segnaposto sconosciuto resta visibile.
* **Istruzioni:** contengono la data, il catalogo (specie con caratteristiche, ambienti, condizioni con valori) e il formato; le query dei cinque esempi passano il controllo e funzionano sul database creato dall'app, ogni esempio ha la sua spiegazione e ogni segnaposto delle loro frasi è una colonna del risultato. La richiesta di correzione rimanda query ed errore di SQLite.

## 40. `test/assistente_service_test.dart` (12 test)

Verifica l'assistente con un'AI finta e un database in memoria (dati di fantasia), e il collegamento a Gemini con un client HTTP finto:

* il catalogo per le istruzioni ha specie, caratteristiche, ambienti e condizioni; una domanda diventa una query eseguita sul telefono, la frase ha i valori veri e all'AI vanno la domanda e le istruzioni ma non i nomi degli spot;
* se il modello principale ha finito le richieste, o è sovraccarico, si passa a quello di riserva; se lo sono tutti l'errore arriva alla persona; una chiave sbagliata invece ferma subito;
* una query che SQLite rifiuta torna all'AI con l'errore (domanda, risposta e richiesta di correzione) e la correzione viene eseguita; se anche la seconda è sbagliata l'errore arriva alla persona;
* una query che modifica il diario non viene eseguita nemmeno dopo la correzione, e le pescate restano;
* l'AI può dire che la domanda non riguarda il diario; il JSON si trova anche dentro un blocco di codice;
* oltre 500 righe il risultato si taglia e lo dice;
* una richiesta salvata si rilancia senza AI, con i dati aggiornati dopo una pescata nuova, e si elimina;
* `ClienteGemini` manda la chiave nell'intestazione, le istruzioni e la conversazione con i ruoli giusti, e salta le parti di ragionamento della risposta; gli errori diventano chiave, limite, modello, sovraccarico (503) o altro; l'elenco dei modelli tiene solo quelli che generano testo.

## 41. `test/assistente_screen_test.dart` (3 test)

Verifica la schermata dell'assistente con un servizio finto, senza database né rete:

* senza chiave spiega come averla, mostra comunque le richieste salvate e porta alle impostazioni, con i modelli iniziali;
* toccando una domanda d'esempio compaiono la frase, le barre della classifica e, aprendo *Come l'ho calcolato*, la spiegazione a parole, con la query SQL solo a richiesta; gli esempi spariscono; salvata, la richiesta compare nell'elenco e toccandola si rilancia senza AI;
* un errore (il limite di richieste) si spiega a parole.

## 42. `test/altitudine_test.dart` (19 test)

Verifica l'altitudine degli spot (REQ-FUN-23) con coordinate inventate e fonti finte, senza rete:

* **Campionamento:** uno spot di un punto si campiona in quel punto; su un tratto di 200 m un punto ogni 50 m, inizio e fine compresi; su un tratto di 5 km al massimo 20 punti, cioè 100 quote in una richiesta; la spezzata si segue anche dove gira; i quattro punti dell'intorno stanno a 40 m.
* **Calcolo:** per ogni punto si tiene la quota più bassa del suo intorno (un intorno senza quote si salta), poi mediana, minima e massima arrotondate; un punto sbagliato non sposta la mediana; in una valle stretta un punto disegnato sulla sponda prende la quota del torrente, con una sola richiesta; se la prima fonte risponde con un errore si usa la riserva, come quando non ha quote per quei punti, ma senza connessione non si prova la riserva e l'errore arriva alla scheda.
* **Fonti:** la richiesta a Open Topo Data (EU-DEM 25 m) e quella a Open-Meteo hanno la forma attesa e le quote tornano nell'ordine dei punti (un punto senza quota resta vuoto); un errore del servizio e l'assenza di rete si distinguono.
* **Salvataggio:** l'altitudine si calcola una volta sola e poi si legge dal database; per uno spot senza punti non si chiede niente; modificando note o nome dello spot l'altitudine resta, cambiando i punti si svuota; il database rifiuta un'altitudine fuori dall'intervallo ammesso.
* **Testo:** *circa 820 m (da 790 a 850)*, solo *circa 820 m* se minima e massima coincidono.
