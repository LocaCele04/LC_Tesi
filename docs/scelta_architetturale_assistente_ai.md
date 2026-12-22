# Scelta Architetturale: Assistente del Diario con l'AI

## 1. Contesto e problema

Le statistiche dell'app rispondono a domande fissate in anticipo: le classifiche di Dove e Quando, il riepilogo, l'andamento. Chi pesca però si fa domande che nessuna schermata prevede, ad esempio "in quante pescate del 2026 ho fatto almeno 20 catture di trote?" o "quali sono le pescate mentre cercavo trote con la pressione in calo?". Per rispondere servirebbe scrivere una query SQL, cosa che l'utente non sa fare. L'assistente (REQ-FUN-22) permette di fare queste domande in italiano: un modello di intelligenza artificiale (AI) le trasforma in una ricerca nel diario.

Il meccanismo deve:

1. **proteggere i dati personali**: le pescate sono dati personali e non devono finire online (vincolo posto all'inizio del progetto);
2. **non poter modificare il diario**, qualunque cosa scriva l'AI;
3. dare risposte **comprensibili e verificabili**: una frase con i numeri, e una spiegazione di come sono stati ottenuti;
4. funzionare **senza un server** dello sviluppatore e senza costi, come il resto dell'app;
5. restare **facoltativo**: senza AI tutto il resto dell'app funziona uguale.

## 2. Alternative considerate

**Cosa mandare all'AI**

Il punto centrale è quanta parte del diario esce dal telefono. Sono state confrontate tre strade:

* **A. Solo la domanda.** All'AI vanno la domanda, la descrizione delle tabelle e i nomi del catalogo. L'AI risponde con una query, il telefono la esegue e mostra il risultato. Nessun dato delle pescate esce.
* **B. Domanda e risultato.** Come A, ma il risultato della query torna all'AI, che scrive una risposta libera a parole ("hai preso più marmorate a giugno, soprattutto a Carona"). Esce solo il risultato della singola domanda.
* **C. Tutto il diario.** A ogni domanda l'AI riceve tutte le pescate e risponde direttamente. È la più flessibile, ma ogni volta esce tutto, costa di più e per le domande sul diario non aggiunge molto a B.

Le strade B e C mandano dati personali a un servizio esterno. Quanto sia un rischio dipende dal servizio. Le condizioni sono state consultate a dicembre 2026:

* **API di Claude (Anthropic), a pagamento**: per impostazione predefinita input e output non sono usati per addestrare i modelli e vengono cancellati entro 30 giorni, salvo eccezioni (abusi, obblighi di legge).
* **API di Gemini (Google), piano gratuito**: i dati possono essere usati per migliorare i prodotti di Google, e revisori umani possono leggerli dopo averli scollegati dall'account.
* **API di Gemini, piano a pagamento**: i dati non sono usati per migliorare i prodotti.

In nessun caso i dati diventano pubblici o compaiono nelle risposte ad altri utenti: l'AI non ha memoria tra un utente e l'altro. Restano però per un periodo sui server di un'azienda, e con il piano gratuito di Gemini possono essere letti da persone.

**Quale servizio**

* **Claude**: solo a pagamento (pochi centesimi al mese per un uso personale), con le condizioni sui dati viste sopra.
* **Gemini, piano gratuito**: senza costi, con limiti per progetto (per il modello principale 20 richieste al giorno, per il modello di riserva 500) e con le condizioni sui dati viste sopra.

**Di chi è la chiave**

* **Una chiave dello sviluppatore dentro l'app**: comoda per gli utenti, ma una chiave in un APK si estrae in pochi minuti, i limiti sarebbero divisi tra tutti e le domande di tutti passerebbero dall'account dello sviluppatore.
* **Un server dello sviluppatore** che tiene la chiave e fa da tramite: risolve l'estrazione, ma va mantenuto, le domande di tutti passano da lì, e contraddice l'impostazione offline-first.
* **Ogni utente porta la propria chiave**: un passaggio in più al primo uso (due minuti su Google AI Studio), nessun server, limiti e condizioni di ognuno.

## 3. Soluzione adottata

È stata scelta la **strada A con Gemini gratuito e la chiave dell'utente**. Con la strada A le condizioni del piano gratuito non toccano i dati del diario, perché non escono: la scelta del servizio gratuito è sostenibile proprio grazie a questo.

### 3.1 Cosa esce dal telefono

All'AI vanno soltanto:

* la **domanda**, così come la scrive l'utente (se contiene il nome di uno spot, quel nome esce: la schermata lo ricorda);
* le **istruzioni** (`istruzioni_assistente.dart`): la descrizione delle tabelle, le regole del diario, il formato della risposta e alcuni esempi;
* i **nomi del catalogo**: specie con le loro caratteristiche, tipi di ambiente, condizioni con i loro valori. Servono a scrivere query con i nomi giusti ("trote di taglia" → le caratteristiche *Over 30*, *Over 40*…, "laterale" → il tipo di ambiente) e non dicono niente di dove o quanto si pesca.

Non escono le pescate, i nomi di spot e categorie (sono luoghi), le coordinate né il risultato della query. In caso di errore torna all'AI il messaggio di SQLite, che parla della query (una colonna che non esiste, un errore di sintassi), non dei dati.

### 3.2 La risposta senza i dati

La risposta a parole, che sembrava richiedere la strada B, si ottiene senza far vedere i dati all'AI. L'AI non risponde solo con la query, ma con un **piano** in JSON (`PianoRisposta`):

* la **query** SQLite;
* il **tipo** di risposta: un numero, una classifica, un andamento nel tempo o una tabella;
* una **frase con segnaposto**, ad esempio "Lo spot migliore è {spot}, con {catture} catture", che il telefono riempie con i valori veri (`compilaFrase`: il valore della prima riga, il numero di righe, il totale di una colonna);
* una **spiegazione** a parole di come ha scelto e contato i dati (quali pescate, cosa ha sommato, in che ordine, come ha interpretato la domanda), senza SQL e senza numeri;
* le **etichette** delle colonne in italiano.

Il limite è che la frase può dire solo ciò che la query calcola: il primo della classifica, un totale, un conteggio. Non può fare commenti liberi come "stranamente a luglio sei andato peggio del solito", perché per accorgersene servirebbe vedere i dati.

### 3.3 Le difese del diario

Una query scritta dall'AI potrebbe essere sbagliata o, in teoria, dannosa. Ci sono due difese indipendenti:

1. **Controllo della query** (`controllo_query.dart`): si accetta una sola istruzione che comincia con `SELECT` o `WITH`, senza commenti e senza parole che modificano il database (`INSERT`, `UPDATE`, `DELETE`, `DROP`, `PRAGMA`, `ATTACH`…), cercate fuori dalle stringhe. `UPDATE` e `DELETE` servono anche dopo un `WITH`, perché in SQLite possono seguirlo. `REPLACE` invece è ammesso, perché è anche una funzione delle stringhe.
2. **Connessione in sola lettura** (`DatabaseHelper.conLettura`): la query gira su una connessione al file del database aperta in sola lettura, chiusa subito dopo. Anche una query sfuggita al controllo non può scrivere.

In più il risultato ha al massimo **500 righe**: la query viene avvolta in `SELECT * FROM (…) LIMIT 501`, e la riga in più dice se il risultato è stato tagliato.

### 3.4 Errori e correzione

Se la query non passa il controllo o SQLite la rifiuta, la query e l'errore tornano all'AI **una volta sola**, nella stessa conversazione, per la correzione. Una seconda risposta sbagliata arriva all'utente come messaggio. Il limite a un tentativo serve a non consumare le poche richieste giornaliere del piano gratuito.

### 3.5 Due modelli

Si usano due modelli, scelti nelle impostazioni dall'elenco di quelli che la chiave può chiamare (l'elenco non consuma richieste):

* il **principale** (Gemini 4 Hydrogen), il più accurato nello scrivere query, con 20 richieste al giorno;
* quello **di riserva** (Gemini 3.5 Flash Lite), meno preciso ma con 500 richieste al giorno.

Se il principale ha finito le richieste (errore 429), è **sovraccarico** (errore 503, frequente per i modelli gratuiti nelle ore di punta) o non esiste più (404), l'app passa da sola alla riserva. Una chiave sbagliata invece ferma subito: cambiare modello non la aggiusta. L'elenco di Google contiene anche modelli solo a pagamento. Senza un metodo di pagamento collegato non c'è nessun costo: quei modelli rispondono "limite raggiunto". L'interfaccia `ClienteAi` tiene l'assistente indipendente da Gemini: per passare a un altro servizio basta un'altra implementazione.

### 3.6 Le richieste salvate

Una risposta si può **salvare**: nella tabella `RichiestaSalvata` (dalla versione 11 dello schema) restano la domanda e il piano. Rilanciarla non passa dall'AI: la query gira solo sul telefono, **anche offline**, senza consumare richieste, e tiene conto delle pescate registrate dopo. Le richieste salvate entrano nel backup con il resto del database.

### 3.7 La chiave

La chiave è dell'utente e sta nella **memoria protetta** del telefono (`flutter_secure_storage`, Keystore di Android), fuori dal database e dalle preferenze. Quindi non entra nel backup, non si copia con il database e non compare mai nel codice né su GitHub. Senza chiave l'assistente spiega come ottenerla. Le richieste salvate funzionano comunque.

### 3.8 Limiti noti

* **Fasce orarie approssimate**: per il meteo l'assistente usa ore fisse (alba 5-8, mattina 8-12, pomeriggio 12-17, tramonto 17-20, sera 20-24, notte 0-5), mentre la pagina Quando usa alba e tramonto veri, calcolati per il luogo e il giorno. Le risposte sul meteo possono differire di poco da Quando.
* **Interpretazioni sbagliate**: l'AI può capire male una domanda o scrivere una query plausibile ma sbagliata, ad esempio contando le pescate invece delle giornate. Per questo ci sono la spiegazione a parole, che dichiara le interpretazioni, e la query, visibile a richiesta. Le classifiche delle statistiche restano lo strumento affidabile.
* **Regole del diario non tutte replicate**: le classifiche usano la stima con la media pesata, lo sforzo e le specie cercate. L'assistente segue le regole scritte nelle istruzioni, ma non la stima: risponde con i dati reali.
* **Servizio esterno**: servono internet e un servizio di Google che può cambiare modelli, limiti e condizioni. Per questo modelli e limiti si scelgono dalle impostazioni e non sono scritti nel codice.

## 4. Verifica con i test

* `assistente_test.dart` verifica il controllo delle query, la lettura del piano, la frase compilata sul telefono e le istruzioni. In particolare prende le query degli esempi delle istruzioni e le esegue sul database creato dall'app, così un esempio con una colonna sbagliata fa fallire il test.
* `assistente_service_test.dart` usa un'AI finta: verifica il passaggio alla riserva (limite, sovraccarico), la correzione dopo un errore di SQLite, il rifiuto di una query che modifica il diario anche dopo la correzione, il taglio a 500 righe, le richieste salvate e il collegamento a Gemini con un client HTTP finto. Verifica anche che nelle istruzioni non compaiano i nomi degli spot.
* `assistente_screen_test.dart` verifica la schermata con un servizio finto.

## 5. Conseguenze

* I dati del diario non escono dal telefono: il vincolo sulla privacy resta rispettato anche con un'AI esterna e un piano gratuito.
* Il diario non può essere modificato dall'assistente, grazie a due difese indipendenti.
* L'utente ottiene risposte a parole e capisce come sono state calcolate, senza conoscere SQL.
* Ogni utente deve creare una propria chiave: è un passaggio in più, ma evita costi, server e chiavi esposte.
* Le domande ricorrenti, salvate, funzionano offline e gratis: l'AI serve solo per le domande nuove.

## Fonti

Condizioni consultate a dicembre 2026:

* Anthropic, uso dei dati dei prodotti commerciali e dell'API: https://privacy.claude.com/en/articles/7996868-how-long-do-you-store-my-organization-s-data
* Anthropic, conservazione dei dati dell'API: https://support.claude.com/en/articles/7996866-how-long-do-you-store-personal-data
* Google, condizioni aggiuntive dell'API di Gemini (servizi gratuiti e a pagamento): https://ai.google.dev/gemini-api/terms
* Google, registrazione e condivisione dei dati dell'API di Gemini: https://ai.google.dev/gemini-api/docs/logs-policy
