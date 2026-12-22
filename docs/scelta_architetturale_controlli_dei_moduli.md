# Scelta Architetturale: Controlli dei moduli

## 1. Contesto e problema

I moduli dell'app (pescata, spot, esca, cattura memorabile, divieto) raccolgono dati che devono rispettare delle regole: un totale di catture non può essere più basso dei conteggi delle sue caratteristiche, una cattura memorabile è una delle catture contate, la temperatura dell'acqua sta in un intervallo, due spot non possono avere lo stesso nome, e così via.

Nelle prime versioni quasi tutti i controlli scattavano solo premendo *Salva*: un dialogo elencava i problemi. Con le catture memorabili questo è diventato un difetto evidente. Togliendo una riga di catture, cambiandone la specie o togliendo un'esca, le memorabili collegate restavano "appese" e l'utente lo scopriva solo alla fine, senza capire quale gesto lo avesse causato. Lo stesso succedeva con un numero sbagliato scritto molto prima del salvataggio.

Serve quindi una regola unica, uguale in tutti i moduli, che dica **quando** e **come** l'app segnala un problema.

## 2. Tipi di situazione

| Tipo | Esempi | Caratteristica |
| :--- | :--- | :--- |
| **A. Si toglie o si cambia qualcosa da cui dipende altro** | Togliere una riga di catture o cambiarne la specie quando ci sono catture memorabili; togliere un'esca usata da una memorabile; scartare una specie o un'esca nuova; cambiare l'ambiente di uno spot le cui pescate usano condizioni non previste | Un gesto preciso ha conseguenze su altri dati |
| **B. Si scrive un valore che non va** | Caratteristica più del totale; più memorabili che catture; temperatura fuori intervallo; specie ripetuta; nome già usato; voto fuori da 0–10 | Il valore passa per stati intermedi mentre si scrive |
| **C. Manca qualcosa di obbligatorio** | Spot, fascia oraria, specie cercate (almeno una), specie di una riga, nome, categoria, ambiente, tratto dello spot (almeno un punto) | Il modulo è semplicemente incompleto |

## 3. Alternative considerate

| Alternativa | Pro | Contro |
| :--- | :--- | :--- |
| **Controllo solo al salvataggio** | Semplice; un solo punto di controllo | I problemi si scoprono tardi e lontano dal gesto che li ha causati |
| **Conferma subito, poi conseguenze automatiche** | L'utente sa subito cosa perde e decide; i dati restano coerenti senza passaggi manuali | Adatta ai gesti (A); per i valori scritti (B) chiederebbe conferma a ogni cifra |
| **Impedire il gesto** (pulsante disattivato, messaggio "prima togli…") | I dati non diventano mai incoerenti | Costringe a girare per il modulo per sbloccarsi; poco chiaro se non si spiega perché |
| **Errore subito sotto il campo** | Si vede mentre si scrive, vicino al valore da correggere; non blocca la compilazione | Adatto ai valori (B); per i campi mancanti (C) sarebbe solo rumore mentre si compila |

## 4. Decisione

Una regola per tipo, uguale in tutti i moduli:

* **A → conferma subito, poi conseguenze automatiche.** Prima del gesto l'app dice esattamente cosa si perde ("la cattura memorabile di Trota viene tolta, con foto e descrizione"); se l'utente conferma, toglie anche ciò che ne dipende. Le modifiche restano nella bozza: uscendo senza salvare non si perde niente. Se il gesto non ha conseguenze non chiede nulla.
* **B → errore subito sotto il campo o la sezione interessata**, in rosso, appena il valore non va; sparisce quando lo si corregge.
* **C → segnalato al salvataggio**, nel dialogo dei problemi.
* **Il salvataggio resta l'ultima rete di sicurezza:** controlla sempre tutte le regole (A, B e C) e non salva se qualcosa non va.
* **Impedire il gesto** si usa solo dove il gesto non avrebbe senso, spiegando perché: *Aggiungi cattura memorabile* è disattivato quando non ci sono catture libere, con un testo sotto.

Le regole stanno nello stato dei moduli, non nelle schermate: la stessa funzione dà l'errore da mostrare sotto il campo e il messaggio del salvataggio (per esempio `erroreDettaglio`, `erroriMemorabili`, `erroreTempAcqua` in `BozzaPescata`; `erroreNome`, `erroreVoto`, `erroreLunghezza` in `BozzaSpot`). Così le due segnalazioni non possono contraddirsi, e le regole si verificano con test senza interfaccia.

## 5. Applicazione

| Modulo | A (conferma e conseguenze) | B (errore sotto il campo) | C (al salvataggio) |
| :--- | :--- | :--- | :--- |
| Pescata | Togliere una riga o cambiarne la specie (memorabili tolte, specie nuova scartata, conteggi delle caratteristiche azzerati); togliere un'esca (tolta dalle memorabili; un'esca nuova scartata) | Temperatura dell'acqua; specie ripetuta; caratteristica più del totale; problemi delle memorabili rispetto alle catture (sotto la loro sezione) | Spot, fascia oraria, specie di una riga con catture, data futura |
| Spot | Cambiare l'ambiente quando le pescate usano condizioni non previste (domanda se collegarle; *Annulla* rimette l'ambiente di prima); scartare una categoria nuova | Nome già usato; voto; lunghezza | Nome, categoria, ambiente |
| Esca | — | Nome già usato | Nome |
| Cattura memorabile | Cambiare specie toglie le caratteristiche scelte (sono della specie precedente) | — (le scelte possibili sono già solo quelle valide) | Specie |
| Divieto | — | — | Nome |

## 6. Conseguenze

* L'utente scopre le conseguenze di un gesto nel momento in cui lo fa, e i valori sbagliati mentre li scrive.
* I dati della bozza restano coerenti: dopo un gesto di tipo A non restano riferimenti "appesi" da sistemare a mano.
* Ogni nuova regola va scritta una volta nello stato del modulo e collegata al campo; il controllo al salvataggio la include automaticamente.
* Il controllo al salvataggio di casi che l'interfaccia ormai impedisce (per esempio l'esca di una memorabile non più tra le esche della pescata) resta come difesa, per dati arrivati per altre strade (backup, import).
