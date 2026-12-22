# Struttura e Architettura del Progetto *Diario di Pesca*

## 1. Panoramica Architetturale

**Diario di Pesca** è un'applicazione mobile sviluppata in **Flutter** (linguaggio **Dart**) con architettura **offline-first** basata su database relazionale locale **SQLite**.

Per mantenere il codice ordinato, leggibile e facilmente estendibile, il progetto è strutturato secondo un'**architettura a strati (Layered Architecture)**. Ogni livello usa solo i livelli sottostanti, mai quelli superiori.

```
+-----------------------------------------------------------------------+
|  PRESENTAZIONE (UI)                                        [in corso]  |
|  lib/ui/   screens/ · widgets/ · state/ (Riverpod)                     |
+-----------------------------------------------------------------------+
            |                                   |
            | operazioni semplici               | operazioni composte
            v                                   v
+----------------------------------+  +---------------------------------+
|  REPOSITORY                      |  |  SERVIZI                        |
|  lib/repositories/               |<-|  lib/services/                  |
|  Territorio · Pescate ·          |  |  Statistiche                    |
|  Catalogo · Obiettivi            |  |  Backup · Meteo · Foto [prev.]  |
+----------------------------------+  +---------------------------------+
            |                                   |
            v                                   v
+-----------------------------------------------------------------------+
|  DATI   lib/data/                                                      |
|  DatabaseHelper (SQLite) · DbMappers · QueryCondivise · ArchivioFoto   |
+-----------------------------------------------------------------------+

     MODELLO DI DOMINIO   lib/models/   (usato da tutti i livelli)
```

* **Dati (`data`)**: le due sorgenti dati dell'app, il database SQLite e il file system delle foto, più la traduzione tra righe SQL e oggetti Dart.
* **Dominio (`models`)**: entità dell'applicazione come classi Dart immutabili, indipendenti dal database e da Flutter.
* **Repository (`repositories`)**: lettura, salvataggio ed eliminazione degli aggregati del dominio, con le relative transazioni.
* **Servizi (`services`)**: logica che coinvolge più sorgenti o più aggregati (database + file, database + rete, aggregazioni statistiche).
* **Presentazione (`ui`)**: schermate, componenti grafici e gestione dello stato dell'interfaccia con **Riverpod** (in corso; vedi `scelta_architetturale_gestione_dello_stato.md`).

### 1.1 Regola d'uso: repository o servizi?
* Per le **operazioni semplici** di lettura e salvataggio (creare uno spot, modificare un'esca, elencare le pescate) l'interfaccia usa **direttamente il repository**, attraverso i provider di Riverpod (`lib/ui/state/`), che dopo una modifica aggiornano tutte le schermate interessate.
* I **servizi** esistono solo dove la logica tocca più cose insieme e non appartiene a un singolo aggregato: acquisizione e compressione di una foto prima del salvataggio (file system + repository), backup e ripristino (database + file delle foto), previsioni meteo (rete), statistiche (query di aggregazione su più tabelle).
* Un servizio può usare i repository e il livello dati; un repository non usa mai un servizio.

### 1.2 Regola di scrittura: ogni tabella ha un solo proprietario
Ogni tabella è scritta da **un solo repository**. Così ogni regola di validazione esiste in un solo punto e non può divergere tra due copie.

| Repository | Tabelle che scrive |
| :--- | :--- |
| `TerritorioRepository` | `Categoria`, `Ambiente`, `Spot`, `Coordinata`, `Divieto`, `CoordinataDivieto` |
| `PescateRepository` | `Pescata`, `Pescata_Condizione`, `Pescata_Esca`, `Pescata_SpecieCercata`, `RiepilogoSpecie`, `DettaglioRiepilogo`, `CatturaMemorabile`, `Cattura_Caratteristica`, `Pianificazione`, `Foto` di pescate e catture |
| `CatalogoRepository` | `Specie`, `Caratteristica`, `Esca`, `Foto` delle esche, `Condizione`, `ValoreCondizione`, `Ambiente_Condizione` |
| `ObiettiviRepository` | `Obiettivo` |
| `MeteoRepository` | `CellaMeteo`, `MeteoGiornaliero`, `MeteoOrario`, `PescataMeteo` |

Quando una pescata, una cattura memorabile o un obiettivo devono creare **al volo** un'esca, una specie o una caratteristica (es. l'utente scrive un'esca nuova mentre registra la pescata), il repository chiamante non scrive la tabella `Esca`, `Specie` o `Caratteristica`: chiama i metodi `assicuraEscaSalvata` / `assicuraSpecieSalvata` / `assicuraCaratteristicaSalvata` del `CatalogoRepository`, passando la propria transazione. La creazione resta atomica con il resto del salvataggio e la logica sta in un solo punto. Allo stesso modo `salvaSpotConCoordinate` crea, nella sua transazione, la categoria scritta al momento nel modulo dello spot. Se il nome corrisponde a un elemento esistente (senza distinzione di maiuscole e spazi), si usa quello.

**Regola dell'interfaccia:** ciò che l'utente scrive al momento in un modulo (esca, specie, categoria) resta *in sospeso* nella bozza e nasce nel catalogo solo salvando il modulo; un modulo abbandonato non lascia nulla. Togliere dalla bozza un elemento in sospeso lo scarta, e prima di farlo l'interfaccia chiede conferma.

Se il nome scritto dall'utente è già usato da un'esca o da una caratteristica esistente (senza distinzione di maiuscole e spazi):
* se l'elemento nuovo ha solo il nome, o dati già presenti in quello esistente, viene **riusato l'elemento esistente**: non si crea un doppione e non si perde nulla;
* se porta dati diversi (una descrizione diversa, foto che l'esistente non ha), il salvataggio viene **annullato** con una `NomeDuplicatoException`, che indica l'id dell'elemento esistente. Riusarlo farebbe perdere quei dati senza avvisare, quindi la scelta spetta all'utente: usare l'elemento esistente oppure cambiare nome.

Per avvisare l'utente già durante l'inserimento, prima di salvare, l'interfaccia può usare `getEscaPerNome` e `getCaratteristicaPerNome` del `CatalogoRepository`.

Le dipendenze tra repository sono quindi:
```
PescateRepository  ──usa──>  CatalogoRepository  <──usa──  ObiettiviRepository
TerritorioRepository        (indipendente)
MeteoRepository             (indipendente; usato da StatisticheService e dal futuro MeteoService)
```

Lo `StatisticheService` è di **sola lettura**: interroga direttamente il livello dati con query di aggregazione e non scrive mai.

---

## 2. Pacchetti e Dipendenze (`pubspec.yaml`)

Il progetto utilizza l'SDK **Dart `^3.11.1`** e integra un insieme essenziale di pacchetti per la persistenza locale, la gestione dei percorsi e il collaudo:

| Pacchetto | Versione | Ruolo nel progetto |
| :--- | :--- | :--- |
| **`flutter`** | SDK | Framework principale per lo sviluppo dell'interfaccia utente multipiattaforma. |
| **`sqflite`** | `^2.4.2` | Plugin nativo per la creazione e gestione del database SQLite su Android e iOS. |
| **`path`** | `^1.9.1` | Libreria per comporre in modo sicuro i percorsi dei file su disco (database e immagini). |
| **`sqflite_common_ffi`** | `^2.4.0` | Driver SQLite basato su FFI che consente di eseguire il motore relazionale su desktop durante i test automatici. |
| **`http`** | `^1.2.2` | Client HTTP per le richieste a Open-Meteo (dati meteo storici e previsioni); nei test viene sostituito da un client simulato (`MockClient`). |
| **`flutter_localizations`** | SDK | Traduzioni italiane dei componenti di Flutter (calendario, dialoghi, menu). |
| **`flutter_riverpod`** | `^3.4.1` | Gestione dello stato dell'interfaccia: rende disponibili repository e servizi alle schermate e le aggiorna quando i dati cambiano (vedi `scelta_architetturale_gestione_dello_stato.md`). |
| **`flutter_map`** | `^8.3.2` | Mappa degli spot: tessere OpenStreetMap e OpenTopoMap (con cache su disco integrata, per le zone già viste senza rete), linee dei tratti con tocco riconosciuto, segnaposto. |
| **`latlong2`** | `^0.9.1` | Tipo `LatLng` delle coordinate usato da `flutter_map`. |
| **`share_plus`** | `^13.2.0` | Consegna del file di backup con la condivisione di Android: "Salva su Drive", app File, email (`BackupScreen`). |
| **`shared_preferences`** | `^2.5.3` | Memoria delle scelte dell'interfaccia tra un avvio e l'altro: sezione aperta, sfondo, colorazione e inquadratura della mappa (`MemoriaUi`). |
| **`file_picker`** | `^13.4.1` | Finestra di sistema per scegliere il file da ripristinare, nella memoria del telefono o su Google Drive (`BackupScreen`). |
| **`archive`** | `^4.0.7` | Creazione e lettura dell'archivio ZIP del backup. |
| **`fl_chart`** | `^1.3.1` | Grafici delle statistiche: l'andamento mese per mese con una linea per anno (`StatisticheScreen`). |
| **`geolocator`** | `^14.0.2` | Posizione del telefono (GPS) per il pulsante *La mia posizione*; il permesso viene chiesto solo al primo uso. |
| **`cupertino_icons`** | `^1.0.8` | Raccolta standard di icone in stile iOS affiancata alle Material Icons di Flutter. |
| **`flutter_test`** | SDK | Framework ufficiale per l'esecuzione dei test automatizzati. |
| **`flutter_lints`** | `^6.0.0` | Regole di analisi statica per mantenere coerenza stilistica e qualità del codice Dart. |
| **`flutter_launcher_icons`** | `^0.14.4` | Solo per lo sviluppo: genera le icone dell'app per Android dalle immagini in `assets/icona` (`dart run flutter_launcher_icons`), compresa l'icona adattiva che Android ritaglia a cerchio o a quadrato arrotondato. |

---

## 3. Organizzazione delle Directory

La radice del progetto separa il codice sorgente dell'applicazione (`lib/`) dalla suite di test (`test/`). Le voci marcate *[previsto]* non sono ancora state create.

```
diario_pesca/
├── android/
│   ├── app/build.gradle.kts           # Identificativo it.locacele.diariopesca, firma da key.properties
│   ├── app/src/main/AndroidManifest.xml  # Nome sotto l'icona, permessi, backup automatico spento
│   ├── app/src/main/res/xml/regole_backup.xml  # Nessun dato nel backup automatico di Android
│   └── key.properties                 # Dati della chiave di firma: solo sul PC, escluso da Git
├── lib/
│   ├── data/
│   │   ├── database_helper.dart       # Connessione SQLite, schema (27 tabelle, 20 indici), versione
│   │   ├── migrazioni.dart            # Passaggi di aggiornamento dello schema tra versioni
│   │   ├── db_mappers.dart            # Conversione tra righe SQL e classi Dart
│   │   ├── query_condivise.dart       # Query usate da più componenti (stato battuto, riepiloghi)
│   │   └── archivio_foto.dart         # Accesso ai file immagine sul dispositivo
│   ├── models/
│   │   ├── territorio/
│   │   │   ├── altitudine_spot.dart
│   │   │   ├── ambiente.dart
│   │   │   ├── categoria.dart
│   │   │   ├── coordinata.dart
│   │   │   ├── divieto.dart
│   │   │   └── spot.dart
│   │   ├── pescate/
│   │   │   ├── cattura_memorabile.dart
│   │   │   ├── pescata.dart
│   │   │   ├── pianificazione.dart
│   │   │   ├── riepilogo_caratteristica.dart
│   │   │   ├── riepilogo_specie.dart
│   │   │   └── voce_galleria.dart     # Cattura da ricordare con data e spot della pescata
│   │   ├── catalogo/
│   │   │   ├── caratteristica.dart
│   │   │   ├── condizione.dart
│   │   │   ├── esca.dart
│   │   │   ├── specie.dart
│   │   │   └── valore_condizione.dart
│   │   ├── meteo/
│   │   │   ├── cella_meteo.dart
│   │   │   ├── meteo_giorno.dart
│   │   │   ├── meteo_ora.dart
│   │   │   ├── meteo_pescata.dart     # Vista di sola lettura
│   │   │   └── richiesta_meteo.dart   # Vista di sola lettura
│   │   ├── assistente/
│   │   │   ├── richiesta_salvata.dart    # Domanda salvata con la sua query
│   │   │   └── risposta_assistente.dart  # Piano dell'AI, risultato, frase con i segnaposto
│   │   ├── obiettivi/
│   │   │   ├── obiettivo.dart
│   │   │   └── progresso_obiettivo.dart  # Obiettivo con le catture fatte nel suo anno
│   │   ├── statistiche/
│   │   │   ├── filtro_statistiche.dart     # Periodo, ambiente, categoria, specie, caratteristiche
│   │   │   └── risultati_statistiche.dart  # Riepilogo, specie, andamento, medie pesate, fattori del voto
│   │   ├── enums.dart                 # Domini chiusi
│   │   ├── foto.dart                  # Condivisa da pescate, catture ed esche
│   │   └── uguaglianza.dart           # Confronto tra liste per gli operator ==
│   ├── repositories/
│   │   ├── catalogo_repository.dart
│   │   ├── eccezioni.dart             # NomeDuplicatoException
│   │   ├── meteo_repository.dart
│   │   ├── obiettivi_repository.dart
│   │   ├── pescate_repository.dart
│   │   └── territorio_repository.dart
│   ├── services/
│   │   ├── assistente/
│   │   │   ├── assistente_service.dart    # Domanda → query dell'AI → risultato sul telefono
│   │   │   ├── cliente_ai.dart            # Collegamento a Gemini (sostituibile)
│   │   │   ├── controllo_query.dart       # Solo letture, massimo 500 righe
│   │   │   ├── custode_chiave.dart        # Chiave nella memoria protetta del telefono
│   │   │   └── istruzioni_assistente.dart # Schema, regole, formato ed esempi per l'AI
│   │   ├── statistiche_service.dart
│   │   ├── vento.dart                 # Vento della fascia oraria, alba e tramonto, nomi dei venti
│   │   ├── posizione_service.dart     # Posizione del telefono (GPS)
│   │   ├── foto_service.dart          # Foto da galleria e fotocamera, anteprime, pulizia
│   │   ├── backup_service.dart        # Backup in un file ZIP e ripristino
│   │   ├── import_service.dart        # Import dello storico (solo debug)
│   │   ├── altitudine_service.dart    # Altitudine degli spot dal modello del terreno
│   │   └── meteo_service.dart         # Open-Meteo: storico e previsioni
│   ├── ui/
│   │   ├── state/
│   │   │   ├── dipendenze.dart        # Provider di database, repository, servizi, orologio
│   │   │   ├── spot_state.dart        # Stato degli spot (schema di riferimento)
│   │   │   ├── pescate_state.dart     # Pescate: elenco, dettaglio, totali, meteo
│   │   │   ├── catalogo_state.dart    # Esche, specie, caratteristiche, condizioni
│   │   │   ├── cataloghi_state.dart   # Cataloghi completi e utilizzo di ogni elemento
│   │   │   ├── modulo_pescata_state.dart  # Bozza del modulo "Registra pescata"
│   │   │   ├── scheda_spot_state.dart # Pescate e riepilogo di uno spot
│   │   │   ├── modulo_spot_state.dart # Bozza del modulo dello spot, lettura dei punti
│   │   │   ├── mappa_state.dart       # Spot e divieti sulla mappa, colorazione, filtri, sfondo
│   │   │   ├── memoria_ui.dart        # Scelte dell'interfaccia ricordate tra gli avvii
│   │   │   ├── statistiche_state.dart # Filtro e dati della schermata Statistiche
│   │   │   ├── galleria_state.dart    # Catture da ricordare e filtro della galleria
│   │   │   ├── assistente_state.dart  # Chiave, modelli, domanda in corso, richieste salvate
│   │   │   ├── obiettivi_state.dart   # Obiettivi dell'anno, anni, salvataggio, obiettivi appena raggiunti
│   │   │   └── bozza_non_valida.dart  # Errore comune dei moduli
│   │   ├── screens/
│   │   │   ├── cattura_memorabile_screen.dart  # Pagina, riga e scheda di una cattura memorabile
│   │   │   ├── galleria_screen.dart   # Griglia delle catture da ricordare, filtri anno e specie
│   │   │   ├── obiettivi_screen.dart  # Obiettivi di un anno con le barre del progresso
│   │   │   ├── assistente_screen.dart # Domanda, risposta, richieste salvate
│   │   │   ├── impostazioni_assistente_screen.dart  # Chiave di Gemini e modelli
│   │   │   ├── modulo_obiettivo_screen.dart  # Specie, caratteristica, quantità e anno di un obiettivo
│   │   │   ├── home_screen.dart       # Barra in basso: Pescate | Mappa | Statistiche
│   │   │   ├── statistiche_screen.dart  # Menu delle statistiche e pagine Panoramica, Dove, Quando
│   │   │   ├── elenco_pescate_screen.dart
│   │   │   ├── backup_screen.dart     # Backup e ripristino
│   │   │   ├── cataloghi/
│   │   │   │   ├── cataloghi_screen.dart        # Indice dei cataloghi
│   │   │   │   ├── comuni_cataloghi.dart        # Riga con menu, dialogo nome/testo, esito
│   │   │   │   ├── esche_screen.dart
│   │   │   │   ├── modulo_esca_screen.dart  # Nome, descrizione e foto di un'esca
│   │   │   │   ├── scheda_esca_screen.dart  # Scheda di un'esca in sola lettura
│   │   │   │   ├── specie_screen.dart           # Specie e loro caratteristiche
│   │   │   │   ├── condizioni_screen.dart       # Elenco riordinabile e modulo della condizione
│   │   │   │   └── territorio_cataloghi_screen.dart  # Categorie e ambienti
│   │   │   ├── importa_screen.dart    # Import dello storico (solo debug)
│   │   │   ├── scheda_pescata_screen.dart
│   │   │   ├── scheda_spot_screen.dart
│   │   │   ├── modulo_spot_screen.dart
│   │   │   └── registra_pescata_screen.dart
│   │   ├── mappa/
│   │   │   ├── mappa_screen.dart      # Mappa: colori, legenda, filtri, schede, "Disegna"
│   │   │   ├── mappa_del_tratto.dart  # Piccola mappa ferma del tratto, per la scheda dello spot
│   │   │   ├── disegna_tratto_screen.dart  # Disegno del tratto di uno spot o divieto
│   │   │   ├── modulo_divieto_screen.dart  # Nome, note e tratto di un divieto
│   │   │   ├── tratto_in_modifica.dart     # Punti in disegno con annulla (senza widget)
│   │   │   ├── colori_mappa.dart      # Colori e legende delle viste (senza widget)
│   │   │   └── strati_mappa.dart      # Sfondi e cache delle tessere, crediti, linee, segnaposto
│   │   └── widgets/
│   │       ├── vista_asincrona.dart   # Caricamento / errore / dati
│   │       ├── colori.dart            # Colori con un significato, titoli di sezione con icona
│   │       ├── guida_vuota.dart       # Cosa mostrare dove non c'è ancora niente (primo avvio)
│   │       ├── dialoghi.dart          # Problemi del modulo, conferma, uscita protetta
│   │       ├── dialogo_nome.dart
│   │       ├── foto_widgets.dart      # Anteprime (riordinabili nei moduli), sezione Foto, galleria a tutto schermo
│   │       ├── icone.dart             # Descrizione e icona del codice meteo WMO
│   │       ├── scelta_spot.dart       # Pannello di ricerca per scegliere lo spot
│   │       ├── filtri.dart            # Chip di filtro e scelta da un pannello (statistiche, galleria, obiettivi)
│   │       ├── spiegazione_meteo.dart # Pannello che spiega i dati meteo (e le classifiche)
│   │       └── etichette.dart
│   └── main.dart                      # Punto di ingresso dell'applicazione
├── test/
│   ├── backup_screen_test.dart
│   ├── backup_service_test.dart
│   ├── catalogo_repository_test.dart
│   ├── database_integrita_test.dart
│   ├── elenco_pescate_screen_test.dart
│   ├── home_screen_test.dart
│   ├── modulo_pescata_test.dart
│   ├── modulo_spot_screen_test.dart
│   ├── modulo_spot_test.dart
│   ├── meteo_repository_test.dart
│   ├── meteo_service_test.dart
│   ├── migrazioni_test.dart
│   ├── obiettivi_repository_test.dart
│   ├── obiettivi_test.dart
│   ├── assistente_test.dart
│   ├── assistente_service_test.dart
│   ├── assistente_screen_test.dart
│   ├── altitudine_test.dart
│   ├── pescate_repository_test.dart
│   ├── pescate_state_test.dart
│   ├── registra_pescata_screen_test.dart
│   ├── spot_state_test.dart
│   ├── statistiche_service_test.dart
│   ├── territorio_repository_test.dart
│   ├── schemi/
│   │   ├── schema_v1.json             # Fotografia dello schema della versione 1
│   │   ├── schema_v2.json             # ... della versione 2 (divieti)
│   │   ├── schema_v3.json             # ... della versione 3 (cataloghi, codice meteo)
│   │   ├── schema_v4.json             # ... della versione 4 (uguale alla 3)
│   │   ├── schema_v5.json             # ... della versione 5 (uguale alla 3)
│   │   ├── schema_v6.json             # ... della versione 6 (icone dei valori, Meteo più semplice)
│   │   ├── schema_v7.json             # ... della versione 7 (specie cercate)
│   │   ├── schema_v8.json             # ... della versione 8 (voto su come si è pescato)
│   │   ├── schema_v9.json             # ... della versione 9 (quanto si è pescato il tratto)
│   │   └── schema_v10.json            # ... e della versione 10 (solo il Meteo tra le condizioni di base)
│   └── supporto/
│       ├── condizioni_di_prova.dart   # Livello, Trasparenza e Fondo per i test sulle condizioni
│       ├── fotografia_schema.dart     # Scatta, ricarica e confronta le fotografie dello schema
│       └── open_meteo_finto.dart      # Risposta finta di Open-Meteo per i test
├── assets/icona/                      # Immagini da cui si generano le icone dell'app
├── scriptCopiaDB.bat                  # Copia il database dal telefono al PC (per DBeaver)
└── pubspec.yaml                       # Dipendenze e configurazione delle icone
```

---

Come si crea la chiave di firma, si compila l'APK e si aggiorna l'app: `rilascio_e_firma.md`.

## 4. Descrizione dei Pacchetti e delle Classi

### 4.1 `lib/data/` — Livello dati
* **`DatabaseHelper`**: implementa il pattern *Singleton* per fornire un'unica istanza del database all'app (oltre a una variante in memoria per i test). Contiene lo schema relazionale composto da **27 tabelle** e **20 indici**, con vincoli di integrità referenziale attivi, e inserisce alla creazione gli ambienti e le condizioni di base. Dichiara la versione dello schema (`versioneSchema`) e all'apertura aggiorna un database di una versione precedente con i passaggi di `migrazioni.dart`, con le chiavi esterne spente durante l'aggiornamento e accese subito dopo.
* **`migrazioni.dart`**: i passaggi di aggiornamento, uno per versione, e `ricostruisciTabella` per le modifiche che `ALTER TABLE` non permette (vedi `scelta_architetturale_migrazioni_del_database.md`).
* **`DbMappers`**: traduce le righe restituite da SQLite (`Map<String, Object?>`) nelle classi del modello di dominio e viceversa. Contiene solo conversioni, nessuna query.
* **`QueryCondivise`**: query usate da più componenti, scritte in un solo punto: l'aggiornamento di `Spot.battuto` (usato da `TerritorioRepository` e `PescateRepository`) e la lettura dei riepiloghi con i dettagli per caratteristica (usata da `PescateRepository` e `StatisticheService`).
* **`ArchivioFoto`**: accesso ai file immagine sul dispositivo. I repository lo usano per cancellare i file rimasti senza riferimento, sempre dopo il commit della transazione.

### 4.2 `lib/models/` — Modello di Dominio
Tutte le classi modello sono **oggetti immutabili** (campi `final`, metodo `copyWith` e uguaglianza strutturale, vedi `scelta_architetturale_immutabilit_dei_modelli.md`). Sono suddivise in quattro sotto-pacchetti, uno per area del dominio, più tre file comuni:

* **`enums.dart`**: domini chiusi (`FasciaOraria`, `Difficolta`, `Accessibilita`) e `StatoMeteo`, che non è salvato ma calcolato. Meteo, livello, trasparenza e fondo non sono enum ma condizioni personalizzabili (`catalogo/condizione.dart`). Sono salvati nel database con il nome del valore (`.name`): **i nomi dei valori non vanno rinominati**, altrimenti i dati già salvati non vengono più letti.
* **`foto.dart`**: `Foto`, riferimento a un'immagine salvata sul dispositivo (`percorso` e `percorsoThumbnail`), associabile in modo esclusivo a una pescata, a una cattura memorabile o a un'esca. Sta fuori dai sotto-pacchetti perché è usata da più aree.
* **`uguaglianza.dart`**: funzione `listeUguali`, usata dagli `operator ==` dei modelli che contengono liste.
* **Pacchetto `territorio/`**:
  * `Ambiente`: tipologia di corso o specchio d'acqua dello spot (di base *Torrente*, *Fiume*, *Lago*, *Mare*), estendibile dall'utente.
  * `Categoria`: raggruppamento di spot scelto dall'utente, come una cartella (es. *Fondopiano*, *Val Sorbina*, *Valle Ombrosa*).
  * `Spot`: luogo di pesca con le sue caratteristiche fisiche e logistiche e la lista delle coordinate.
  * `AltitudineSpot`: altitudine calcolata di uno spot (mediana, minima e massima lungo il tratto, in metri); non fa parte di `Spot` perché non si modifica con lo spot ma si calcola e si salva a parte.
  * `Coordinata`: singolo punto GPS (`latitudine`, `longitudine`, `ordine`) che compone il tracciato di uno spot o di un divieto.
  * `Divieto`: tratto in cui la pesca è vietata, con nome, note e punti. Non è uno spot: si vede solo sulla mappa; l'identità è l'`id`, perché più divieti possono avere lo stesso nome.
* **Pacchetto `pescate/`**:
  * `Pescata`: entità centrale che raccoglie data, condizioni meteo-ambientali, spot visitato, esche utilizzate, riepiloghi, catture memorabili e foto.
  * `RiepilogoSpecie` e `RiepilogoCaratteristica`: totale degli esemplari catturati per specie in una pescata e loro suddivisione per caratteristica.
  * `CatturaMemorabile`: singola cattura da ricordare, collegata a una pescata, con specie, esca, caratteristiche e foto.
  * `Pianificazione`: pescata futura prevista, con data, fascia oraria, spot e note.
* **Pacchetto `catalogo/`** (anagrafiche personali del pescatore):
  * `Specie`: specie ittiche.
  * `Caratteristica`: tratto distintivo definito dall'utente per una specie (es. livrea o taglia).
  * `Esca`: esca o artificiale, con descrizione ed eventuali foto.
  * `Condizione` e `ValoreCondizione`: condizioni che il pescatore registra nelle pescate (es. Livello, Meteo, Stato del mare) con i loro valori ordinati in una scala. Sono definite dall'utente e collegate agli ambienti per cui hanno senso; la `Pescata` contiene i valori scelti (`valoriCondizioni`, al massimo uno per condizione).
* **Pacchetto `obiettivi/`**:
  * `Obiettivo`: traguardo numerico annuale per una specie, generico o legato a una caratteristica.
  * `ProgressoObiettivo`: vista di sola lettura, un obiettivo con le catture fatte nel suo anno (raggiunto, quante ne mancano, la parte da mostrare nella barra).
* **Pacchetto `meteo/`** (dati meteo storici scaricati da Open-Meteo):
  * `CellaMeteo`: cella della griglia del modello meteo (circa 2 km) a cui appartiene il punto di uno spot, alla quota di quel punto. La quota fa parte dell'identità della cella perché Open-Meteo corregge le temperature in base alla quota.
  * `MeteoGiorno` e `MeteoOra`: dati giornalieri e orari di una cella (pioggia, temperature, pressione, vento). Le ore sono in UTC.
  * `RichiestaMeteo` e `MeteoPescata`: viste di sola lettura, cioè una pescata da scaricare con il punto a cui chiedere i dati, e il meteo completo di una pescata (stato, cella, 31 giorni, ore del giorno prima e del giorno stesso).

#### Identità degli oggetti: id nullable e chiavi naturali
I modelli identificano le righe del database in due modi.

* **Id numerico generato da SQLite** (`Pescata`, `CatturaMemorabile`, `RiepilogoSpecie`, `Pianificazione`, `Foto`, `Esca`, `Caratteristica`, `Condizione`, `ValoreCondizione`, `Obiettivo`, `CellaMeteo`): il campo è `int? id`.
  * `id == null` significa **oggetto non ancora salvato**: l'id lo assegna SQLite all'inserimento, quindi prima non esiste. Il getter `isNuovo` rende esplicito il controllo.
  * Grazie a questa convenzione una sola classe rappresenta sia l'oggetto nuovo sia quello salvato, e i repository decidono se inserire o aggiornare in base a `isNuovo`. È anche ciò che permette la **creazione al volo** (§1.2): un'esca con `isNuovo == true` dentro una cattura viene creata nella stessa transazione.
  * I repository **restituiscono sempre oggetti con l'id valorizzato**. L'interfaccia deve continuare a lavorare sull'oggetto restituito dal salvataggio, non su quello che ha passato.
  * Dentro un aggregato non ancora salvato anche gli id dei genitori sono `null` (es. le foto di una pescata nuova hanno `pescataId == null`): li assegna il repository al salvataggio.
  * Il salvataggio produce un oggetto diverso (con l'id), quindi per `==` e `hashCode` l'oggetto prima e dopo il salvataggio non sono uguali. Un oggetto nuovo non va usato come chiave di una `Map` o di un `Set` da ritrovare dopo il salvataggio.
* **Chiave naturale**, cioè il nome (`Spot`, `Categoria`, `Ambiente`, `Specie`): il nome è sia l'identità sia il dato da mostrare. Da solo l'oggetto non dice se è nuovo o già salvato, per questo i repository hanno metodi distinti per inserire e aggiornare, e l'aggiornamento riceve il `nomeOriginale` (necessario anche per rinominare).

#### Regola sui riferimenti tra modelli
* Un modello **contiene come oggetti** i propri componenti interni: `Pescata` contiene `RiepilogoSpecie`, `CatturaMemorabile` e `Foto`; `Spot` contiene le `Coordinata`; `Esca` contiene le sue `Foto`.
* Il riferimento al **genitore** è sempre una chiave: `Foto.pescataId`, `CatturaMemorabile.pescataId`, `Coordinata.spotNome`, `RiepilogoCaratteristica.riepilogoSpecieId`.
* Il riferimento a un'entità di **un altro pacchetto** dipende dal tipo di chiave:
  * se la chiave è **naturale** (il nome stesso), basta la chiave, perché è già il dato da mostrare: `spotNome`, `specieNome`, `categoriaNome`, `ambiente`;
  * se la chiave è un **id numerico**, il modello porta l'oggetto, così l'interfaccia ha il nome senza query aggiuntive: `Pescata.esche`, `Pescata.valoriCondizioni`, `CatturaMemorabile.esca`, `CatturaMemorabile.caratteristiche`, `Obiettivo.caratteristica`, `RiepilogoCaratteristica.caratteristica`.

### 4.3 `lib/repositories/` — Repository
Un repository per area del dominio; la tabella in §1.2 indica quali tabelle scrive ciascuno.

* **`TerritorioRepository`**: categorie, ambienti, spot e coordinate GPS, con il calcolo automatico della lunghezza del tratto (formula di Haversine), lo spostamento degli spot tra categorie, i divieti con i loro punti (`getDivieti`, `salvaDivieto`, `eliminaDivieto`) e, prima di cambiare l'ambiente di uno spot, l'elenco delle condizioni usate dalle sue pescate e non previste dal nuovo ambiente (`getCondizioniNonPreviste`).
* **`PescateRepository`**: pescate complete (salvate in modo atomico con valori delle condizioni, esche, specie cercate, foto, riepiloghi, dettagli e catture memorabili), catture memorabili e pianificazioni, con il filtro delle pescate per valori di condizione e i totali delle catture di ogni pescata per gli elenchi (`getTotaliCatture`). Garantisce lo spot obbligatorio, un solo valore per condizione, il vincolo dettaglio ≤ totale e la pulizia dei file immagine non più usati. Propone le specie cercate per una pescata nuova (`getSpecieCercateProposte`: l'ultima pescata nello spot fino alla data, altrimenti l'ultima nella categoria dello spot, altrimenti nessuna) e le ricava dallo storico per le pescate che non ne hanno (`ricavaSpecieCercateMancanti`, usato dopo l'import: le specie prese almeno una volta nel loro spot, come la migrazione alla versione 7).
* **`CatalogoRepository`**: specie, caratteristiche, esche e condizioni (con valori, attivazione, collegamenti agli ambienti, copia dei collegamenti da un altro ambiente e le condizioni da mostrare nel form di una pescata, `getCondizioniPerForm`); offre agli altri repository la creazione al volo di esche, specie e caratteristiche dentro una transazione esistente, con il controllo dei nomi già usati (`NomeDuplicatoException`), e all'interfaccia la ricerca per nome (`getEscaPerNome`, `getCaratteristicaPerNome`).
* **`ObiettiviRepository`**: obiettivi annuali, con la creazione al volo della caratteristica scritta nel modulo dell'obiettivo. Il progresso è una statistica e lo calcola lo `StatisticheService`.
* **`MeteoRepository`**: archivio dei dati meteo storici. Indica quali pescate sono da scaricare e con quale punto, quale cella è già nota per un punto e quali giorni e ore mancano in archivio; salva i dati scaricati (un dato riscaricato sostituisce il precedente); calcola lo stato del meteo di una pescata e ne restituisce i dati. Non accede alla rete.

Tutti i repository ricevono il `DatabaseHelper` (e, dove serve, gli altri repository e l'`ArchivioFoto`) dal costruttore: in produzione si usano le istanze predefinite, nei test un database in memoria.

### 4.4 `lib/services/` — Servizi
* **Assistente del diario** *(implementato, `services/assistente/`, REQ-FUN-22)*: risponde a domande in italiano sul diario con Gemini di Google, senza mandargli i dati. Le scelte (cosa esce dal telefono, la chiave dell'utente, le difese, i limiti) sono in `scelta_architetturale_assistente_ai.md`.
  * `istruzioni_assistente.dart` prepara le istruzioni: il formato della risposta (query, tipo, frase con segnaposto, spiegazione a parole, colonne), le tabelle spiegate, le regole del diario (pescate e giornate, specie cercate, cappotto, caratteristiche di misura, meteo con ore fisse per le fasce, ultima pioggia, andamento della pressione), cinque esempi e i nomi del catalogo. Nomi di spot e categorie restano fuori: sono luoghi. Per il meteo le fasce sono approssimate con ore fisse (la mattina dalle 8 alle 12, …), mentre la pagina Quando usa alba e tramonto veri: le risposte possono differire di poco.
  * `controllo_query.dart` accetta solo una SELECT (o un WITH … SELECT) senza commenti né comandi che modificano il database, e aggiunge il limite di 500 righe; `DatabaseHelper.conLettura` esegue la query su una connessione aperta in sola lettura: sono due difese indipendenti.
  * `AssistenteService.chiedi` manda la domanda al modello principale e, se ha finito le richieste, è sovraccarico (risposta 503, frequente nelle ore di punta per i modelli gratuiti) o non esiste più, a quello di riserva; se la query non passa il controllo o SQLite la rifiuta, rimanda all'AI la query con l'errore di SQLite (che parla della query, non dei dati) una volta sola. `esegui` esegue un piano senza AI: è anche il modo in cui si rilanciano le richieste salvate (tabella `RichiestaSalvata`, dalla versione 11 dello schema).
  * `cliente_ai.dart`: l'interfaccia `ClienteAi` tiene l'assistente indipendente dal servizio; `ClienteGemini` usa l'API REST di Gemini (`generateContent` con risposta in JSON, `models` per l'elenco dei modelli, che non consuma richieste) e traduce gli errori in chiave, limite, modello, sovraccarico, rete.
  * `custode_chiave.dart`: la chiave sta nella memoria protetta del telefono (`flutter_secure_storage`), fuori dal database e dalle preferenze, quindi fuori dal backup. Ogni utente usa la propria chiave ("porta la tua chiave"): una chiave dentro l'app si potrebbe estrarre dall'APK e i limiti del piano gratuito sarebbero divisi tra tutti.
* **`ImportService`** *(strumento di sviluppo)*: import dello storico personale da un file JSON (formato `diario-pesca-import`), usato per caricare nell'app i dati raccolti prima (REQ-FUN-19). `leggi` controlla il file senza scrivere; `importa` scrive tramite i repository, solo in un diario vuoto. La schermata `ImportaScreen` si apre dal menu dell'elenco pescate solo in modalità debug (`kDebugMode`). Il file dello storico contiene dati personali: il `.gitignore` esclude `storico*.json`.
* **`vento.dart`**: calcoli sul vento a partire dai dati orari già scaricati, senza nuovi dati nel database: `orariDelSole` (alba e tramonto con la formula approssimata della NOAA), `periodoDellaFascia` (le ore di una fascia oraria, che segue il sole: l'alba va da un'ora prima a due ore dopo il sorgere del sole, il tramonto da due ore prima a un'ora dopo), `ventoNelPeriodo` (velocità media e direzione prevalente come media dei vettori, così 350° e 10° danno nord), `codiceNelPeriodo` (il codice del tempo più frequente nelle ore, a parità il più intenso; per le statistiche), `pressioneNelPeriodo` e `andamentoPressione` (pressione media nelle ore e variazione rispetto a 24 ore prima) e `nomeVento` (Tramontana, Grecale… in 8 settori di 45°).
* **`StatisticheService`** *(in corso)*: statistiche di sola lettura sullo storico. Espone la lettura dei riepiloghi per pescata o per specie e la pioggia cumulata nei giorni precedenti una pescata (`getPioggiaCumulata`, con finestra da 1 a 30 giorni). Per la schermata *Statistiche* calcola, con query di aggregazione SQL e sempre secondo un `FiltroStatistiche` (anno, eventuale ultimo giorno per il confronto con l'anno prima, ambiente, categoria, specie): il riepilogo generale (`getRiepilogoGenerale`: giornate, pescate, catture, giornate senza catture), le catture per specie con le caratteristiche (`getStatisticheSpecie`), l'andamento mese per mese di ogni anno (`getAndamentoMensile`), le medie per categoria, spot o fascia oraria (`getMediePer`, con unità la pescata e ordine per media pesata: `MediaPerGruppo.mediaPesata` aggiunge `MedieRaggruppate.k = 2` uscite alla media generale, così uno spot visto una volta sola conta senza andare da solo in cima o in fondo) gli anni con pescate (`getAnniConPescate`) e le classifiche sul meteo (`getStatisticheMeteo` → `StatisticheMeteo`: pioggia dei giorni prima con soglie in mm al giorno, giorni dall'ultima pioggia di almeno 5 mm, andamento e livello della pressione, vento e temperatura nelle ore della fascia oraria, calcolati pescata per pescata con le funzioni di `vento.dart` perché le ore della fascia seguono alba e tramonto; le pescate senza meteo scaricato sono solo contate) e i fattori del voto su come si è pescato (`getFattoriVoto` → `FattoriVoto.calcola`, su tutto lo storico: ogni pescata votata si confronta con l'atteso delle pescate con la stessa categoria e le stesse specie cercate, i rapporti hanno 10 giornate neutre e *bene* e *male* si misurano rispetto a *normale*; `getMediePer` e `getStatisticheMeteo` mettono in `MediaPerGruppo.cattureCorrette` le catture × fattore, usate solo dalla stima). Lo sforzo (`SforzoPescata.peso`: *poco* 1/4, *parte* 1/2, *tutto* 1) pesa le uscite: `MediaPerGruppo.uscitePesate` (o `null` se tutte intere) entra solo nella stima e nella media generale, e `FattoriVoto.calcola` lo usa nell'atteso di ogni pescata. L'unità è la **giornata di pesca**: più spot nello stesso giorno sono un'uscita sola, senza catture solo se nessuno spot ha dato niente. Con il filtro per specie le catture sono tutte quelle della specie, mentre giornate, media per giornata e giornate senza catture contano solo le pescate in cui la specie **si cercava** (le specie cercate della pescata): un'uscita al mare non pesa sulle statistiche della trota, un cappotto in un torrente a trote sì, e un persico preso per caso mentre si cercavano lucci conta tra le catture di persico (`cattureNonCercate`) ma non ne altera media e cappotti. Le parti comuni delle query (le pescate nel filtro e le loro catture) sono scritte una volta sola nella classe privata `_PescateFiltrate`. Per gli obiettivi conta le catture fatte (`getCatturePerObiettivo`: la somma dei riepiloghi della specie, o dei dettagli della caratteristica, nelle pescate dell'anno dell'obiettivo, con una sola query; qui la regola delle specie cercate non vale, perché per un obiettivo conta ogni pesce preso).
* **`FotoService`** *(implementato)*: acquisizione dalla galleria (anche più foto insieme) o dalla fotocamera con `image_picker`, che riduce la foto a 1600 px sul lato lungo e la comprime in JPEG (qualità 85) con il codice nativo del telefono; la copia nella cartella `foto/` dei documenti dell'app (`path_provider`) con un nome unico (data, ora e quattro caratteri a caso) e crea l'anteprima da 320 px in `foto/anteprime/` con `flutter_image_compress` (se l'anteprima non si crea usa una copia della foto). Il database registra i percorsi relativi alla cartella (REQ-DES-03). La copia ridotta non conserva i metadati dell'originale (posizione GPS). `eliminaOrfane` toglie i file che nessuna riga di `Foto` usa (per esempio foto aggiunte a un modulo chiuso senza salvare); la chiama `HomeScreen` all'avvio. Galleria e fotocamera stanno dietro l'interfaccia `SorgenteImmagini`, così i test usano file finti. `ArchivioFoto` cancella i file non più usati dopo un salvataggio, risolvendo i percorsi relativi rispetto alla stessa cartella.
* **`BackupService`** *(implementato)*: backup e ripristino di tutti i dati (REQ-FUN-14, REQ-FUN-15). Il backup è un archivio ZIP con `manifesto.json` (formato `diario-pesca-backup`, versione del formato, data di creazione, versione dello schema), `diario_pesca.db` (copia coerente del database fatta con `VACUUM INTO`, o copia del file con SQLite precedente alla 3.27) e `foto/` (i file delle foto e delle anteprime, con i percorsi relativi registrati nel database). Il servizio produce e legge solo byte: la destinazione la sceglie l'utente nella finestra di sistema. `leggi` controlla il file senza toccare i dati (archivio, manifesto, versioni non più recenti dell'app, `PRAGMA integrity_check`, percorsi delle foto interni alla cartella) e restituisce un riepilogo (`ContenutoBackup`) o un `BackupNonValido` con il motivo in parole; `ripristina` sostituisce il file del database tramite `DatabaseHelper.sostituisciCon`, che lo apre applicando le migrazioni e, se l'apertura fallisce, rimette al suo posto il database precedente. Motivazioni in `scelta_architetturale_backup_e_ripristino.md`. **Il file di backup contiene dati personali: il `.gitignore` esclude `*backup*.zip`.**
* **`AltitudineService`** *(implementato, REQ-FUN-23)*: l'altitudine dello spot dal modello del terreno, calcolata nel modulo dello spot appena ci sono i punti (o, se lì non è riuscita, la prima volta che si apre la scheda) e salvata nelle colonne `altitudine`, `altitudine_min` e `altitudine_max` di `Spot` (dalla versione 12 dello schema; `salvaSpotConCoordinate` le svuota quando cambiano i punti). Lungo il tratto prende un punto ogni 50 m circa (al massimo 20) e per ognuno la quota più bassa tra il punto e quattro punti a 40 m intorno, il fondo valle dove scorre l'acqua; l'altitudine è la mediana, con minima e massima. Le fonti stanno dietro l'interfaccia `FonteAltitudine`: `FonteOpenTopoData` (EU-DEM 25 m, 100 punti in una richiesta) e, se non risponde, `FonteOpenMeteo` (Copernicus 90 m); senza rete non si prova la riserva e la scheda propone di riprovare. Nei test le fonti sono finte o usano un `MockClient`.
* **`MeteoService`** *(implementato)*: comunicazione con Open-Meteo tramite il pacchetto `http`, in due ruoli:
  * **previsioni** per un punto nei giorni e nelle ore successive (`getPrevisioni`, REQ-FUN-13), solo da mostrare, senza salvarle;
  * **scaricamento dei dati storici** delle pescate (`aggiornaStorico`, REQ-FUN-17):
    * considera solo le pescate di giorni già conclusi;
    * le raggruppa per punto e, nello stesso punto, per intervalli di date che si sovrappongono;
    * se la cella del punto è già nota e l'archivio contiene tutto, collega la pescata senza nessuna chiamata (`assegnaCella`);
    * altrimenti scarica con una sola chiamata i giorni e le ore mancanti dall'archivio delle previsioni passate (*Historical Forecast API*, modello scelto da Open-Meteo: sulle Alpi ICON-D2, circa 2 km), con un giorno di margine per lato (Open-Meteo calcola i confini delle ore con uno scarto fisso che ignora l'ora legale), e salva con `salvaDati` solo i giorni già conclusi e le ore necessarie;
    * collega una pescata alla cella solo quando i suoi dati sono completi; giorni ancora vuoti nella risposta restano mancanti e vengono richiesti al tentativo successivo;
    * un errore di rete o del servizio non interrompe l'aggiornamento: il gruppo resta da scaricare. Il risultato (`EsitoAggiornamentoMeteo`) riporta pescate completate, incomplete, errori e chiamate.

  Le richieste usano `timeformat=unixtime`, così le ore arrivano come istanti UTC esatti. La pressione media giornaliera è calcolata dalla pressione oraria, perché il nome della variabile giornaliera non è documentato. Il servizio va avviato quando c'è rete (all'apertura dell'app o dello storico) e non blocca mai la registrazione di una pescata. Dove l'app mostra i dati deve comparire `MeteoService.attribuzione` (licenza CC BY 4.0).

  La fonte è stata scelta con una prova sui 164 spot dello storico con coordinate (stagione 2025): la rianalisi storica (circa 10 km) li riduceva a 15 celle, l'archivio delle previsioni passate a 36, e arriva fino a ieri senza ritardo, così tutto lo storico ha un'unica fonte coerente con le previsioni.

  **Limiti noti:** la cella di un punto è quella della prima risposta; l'archivio delle previsioni passate è completo dalla metà del 2021: per date più vecchie mancano alcune variabili, e i giorni senza nessun valore restano mancanti (la pescata resta incompleta e viene ritentata).

### 4.5 `lib/ui/` — Presentazione *(in corso)*
La gestione dello stato usa **Riverpod 3**; motivazioni, alternative e regole d'uso sono in `scelta_architetturale_gestione_dello_stato.md`.
* **`state/`**: i provider. È l'unico punto in cui lo stato è mutabile: i modelli restano immutabili e ogni modifica confermata dall'utente passa da un repository o da un servizio.
  * `dipendenze.dart`: un provider per il database, ogni repository e ogni servizio, creati una sola volta. Nei test basta sostituire `databaseHelperProvider` con un database in memoria.
  * `spot_state.dart`: stato degli spot ed **esempio di riferimento** per le altre aree. `elencoSpotProvider` (elenco con i metodi `salva` ed `elimina`, che chiamano il repository e invalidano elenco, dettagli e pescate), `dettaglioSpotProvider` (spot con coordinate, `autoDispose`), `categorieProvider` e `ambientiProvider`. Le categorie si aggiungono solo salvando uno spot (vedi la regola sulla creazione al volo, §1.2).
  * `scheda_spot_state.dart`: `altitudineSpotProvider` (l'altitudine dello spot, salvata o calcolata; segue lo spot, così dopo una modifica dei punti si ricalcola), `pescateDelloSpotProvider` (le pescate di uno spot, prese dall'elenco delle pescate già caricato, così si aggiornano con lui senza altre query), `pescateConEscaProvider` (le pescate con un'esca: dal database solo gli id dei legami, `getIdPescateConEsca`) e `RiepilogoPescate`, il riepilogo per le schede dello spot e dell'esca.
  * `pescate_state.dart`: `elencoPescateProvider`, con `salva` ed `elimina`. Salvare una pescata ricarica anche gli spot (lo spot diventa *battuto*), le esche e le specie (quelle scritte al momento entrano nel catalogo), il dettaglio e il meteo della pescata. `totaliCattureProvider` e `pescateSenzaMeteoProvider` *dipendono* dall'elenco: si ricalcolano da soli quando l'elenco viene ricaricato, senza invalidazioni esplicite. `dettaglioPescataProvider`, `meteoPescataProvider` e `pioggiaCumulataProvider` (pioggia dei giorni precedenti, dallo `StatisticheService`) servono la scheda. `aggiornamentoMeteoProvider` scarica il meteo mancante con il `MeteoService` e ne tiene l'esito; mentre scarica è in caricamento.
  * `catalogo_state.dart`: esche, specie, caratteristiche di una specie, condizioni del modulo per un ambiente (`condizioniPerFormProvider`, che per una pescata già salvata include anche le condizioni che usa) e nomi delle condizioni per id. Gli elenchi contengono anche gli elementi nascosti: è il modulo della pescata a mostrarli solo se la pescata li usa già.
  * `cataloghi_state.dart`: i dati delle schermate dei cataloghi: condizioni con tutti i valori, ambienti di ogni condizione, tutte le caratteristiche e, per ogni elemento, il numero di pescate (o di spot, per categorie e ambienti) che lo usano; il numero di obiettivi di una specie o caratteristica si legge al momento, solo per il messaggio di conferma dell'eliminazione. Sono tutti `autoDispose`: uscendo dai cataloghi vengono scartati e alla riapertura si rileggono, così i conteggi sono aggiornati anche dopo una pescata salvata altrove; salvare o eliminare una pescata li invalida comunque, per una schermata dei cataloghi rimasta aperta. `ricaricaCataloghi` fa rileggere dopo una modifica tutto ciò che mostra nomi del catalogo (moduli, pescate, spot, mappa); `messaggioErroreCatalogo` traduce in parole gli errori (elemento in uso, nome già usato).
  * `modulo_spot_state.dart`: il modulo dello spot, nuovo o da modificare. `BozzaSpot` (nome, categoria con l'eventuale categoria nuova in sospeso, ambiente, difficoltà, accessibilità, voto, punti del tratto, lunghezza scritta a mano usata solo con meno di due punti, note e link del parcheggio) con `errori()` (che chiede almeno un punto del tratto, anche modificando uno spot che ne è rimasto senza) e `inSpot()`; `ModuloSpotNotifier` (`autoDispose`, una bozza per spot) con un metodo per ogni modifica, `salva()` ed `elimina()`. `aggiungiCategoriaNuova()` sceglie una categoria esistente con lo stesso nome o ne tiene una nuova in sospeso; `categoriaScartata()` dice se sceglierne un'altra la scarterebbe, per chiedere conferma. Se cambia l'ambiente di uno spot, `condizioniDaCollegare()` restituisce le condizioni già usate nelle sue pescate ma non previste per il nuovo ambiente, che l'utente può collegare al salvataggio. `leggiCoordinata()` riconosce un punto incollato da Google Maps: due numeri (con punto o virgola decimale), gradi-primi-secondi o un link completo; i link brevi `maps.app.goo.gl` non contengono le coordinate. `altitudineTrattoProvider` calcola l'altitudine dei punti della bozza appena ci sono (chiave `chiavePunti`), così il modulo la mostra prima di salvare; `salva()` la scrive con lo spot, salvo che i punti siano quelli di partenza (`puntiInvariati`), nel qual caso vale quella già salvata.
  * `memoria_ui.dart`: `MemoriaUi`, le scelte dell'interfaccia da ricordare anche quando Android chiude l'app in secondo piano: la sezione aperta (`HomeScreen` riparte da lì), la mappa di sfondo e la colorazione (`VistaMappaNotifier`), l'inquadratura della mappa (salvata quando la mappa si ferma). In produzione usa `shared_preferences`, caricate in `main` prima dell'avvio; nei test una versione in RAM. Non sono dati del diario: non entrano nel database né nel backup.
  * `statistiche_state.dart`: `filtroStatisticheProvider` (il `FiltroStatistiche` della schermata, con un metodo per ogni scelta: anno, ambiente, categoria, specie, *solo questa specie*, azzera; parte da tutto lo storico e resta finché l'app è aperta), `anniConPescateProvider` (gli anni del filtro) e `datiStatisticheProvider` (`DatiStatistiche`: riepilogo, confronto con l'anno prima, specie e andamento per il filtro scelto; per l'anno in corso il confronto arriva allo stesso giorno dell'anno prima). Dipendono dall'elenco delle pescate, quindi si ricalcolano da soli dopo ogni salvataggio.
  * `mappa_state.dart`: `spotSullaMappaProvider` (tutti gli spot con le loro coordinate, lette con una sola query; *dipende* dall'elenco degli spot, quindi segue da solo salvataggi, eliminazioni e pescate che rendono uno spot *battuto*), `divietiProvider` (divieti con `salva` ed `elimina`) e `vistaMappaProvider` (`VistaMappa`: colorazione, mappa di sfondo e filtri per stato, ambienti, categorie e divieti). Ambienti e categorie si filtrano per esclusione, così quelli creati dopo sono visibili senza doverli attivare. `spotDaMostrareProvider` è la richiesta, da un'altra schermata, di mostrare uno spot sulla mappa: `HomeScreen` apre la sezione Mappa e la mappa si centra sullo spot (anche se viene creata in quel momento: lo fa appena è pronta), poi azzera la richiesta. `tessereAttiveProvider` spegne le tessere di sfondo nei test, così nessuna richiesta esce in rete.
  * `bozza_non_valida.dart`: l'errore `BozzaNonValida`, comune ai moduli, con i problemi in parole per l'utente.
  * `modulo_pescata_state.dart`: il modulo della pescata, nuova o da modificare. `moduloPescataProvider` è una *family*: `null` per una pescata nuova, `(pescata: …, ambiente: …)` per modificarne una; in modifica la bozza parte dai dati salvati, comprese foto e catture memorabili. Una pescata rimasta senza spot (spot eliminato) si modifica senza doverne scegliere uno. `BozzaPescata` è la bozza immutabile (spot e ambiente, specie cercate, data, fascia oraria, valori delle condizioni, esche, catture per specie con le caratteristiche, specie nuove in sospeso, temperatura dell'acqua, note, foto e catture memorabili); `specieDisponibili()` dà le specie e le caratteristiche ancora disponibili per una cattura memorabile (una specie con 2 catture e già 2 memorabili, o una caratteristica contata una volta e già usata, non si propongono più; con `escludi` non conta la memorabile che si sta modificando); `errori()` controlla anche le memorabili, per quando si cambiano le catture dopo averle aggiunte: specie non più tra le catture, più memorabili che catture di una specie o di una caratteristica, esca non più selezionata; `errori()` restituisce i problemi in parole per l'utente, `inPescata()` la pescata da salvare. `ModuloPescataNotifier` (`autoDispose`) ha un metodo per ogni modifica e `salva()`. Cambiando lo spot verso un altro ambiente i valori delle condizioni si tolgono; cambiando la specie di una riga si tolgono le sue caratteristiche; un'esca o una specie nuova con il nome di una esistente seleziona quella. Le catture memorabili si aggiungono, si sostituiscono e si tolgono nella bozza (`aggiungiMemorabile`, `sostituisciMemorabile`, `togliMemorabile`) e si salvano con la pescata. Togliendo un'esca dalla pescata (`alternaEsca`) si toglie anche dalle memorabili che la usavano, che restano senza esca; la schermata lo dice nella richiesta di conferma. Una specie nuova resta in sospeso finché qualche riga la usa; `specieScartata()` dice se togliere o cambiare una riga la scarterebbe. Le specie cercate (almeno una per salvare) si scelgono con `alternaSpecieCercata` e `aggiungiSpecieCercataNuova`; `specieCercateProposte()` chiede al repository la proposta per lo spot e la data della bozza e `usaSpecieCercateProposte` la applica senza contarla come scelta dell'utente (`specieCercateAMano`). La schermata applica la proposta, senza chiedere, quando si sceglie lo spot di una pescata nuova (se per lo spot non c'è proposta restano le specie scelte a mano); cambiando la data la aggiorna solo se le specie non sono state scelte a mano. Le specie cercate fanno parte della firma della bozza.
* **`widgets/`**: componenti riutilizzabili. `VistaAsincrona` mostra un dato asincrono nei suoi tre stati: caricamento, errore con pulsante *Riprova*, dati; `sezioneAsincrona` è la versione compatta per una sezione di un modulo. `mostraProblemi` e `chiediConferma` sono i dialoghi comuni; `chiediNome` chiede un nome in un dialogo; `etichette.dart` contiene i testi per l'utente (fasce orarie, date in italiano). `colori.dart` raccoglie i colori con un significato, uguali in tutta l'app (fasce orarie, scale di pioggia e temperatura, sezioni, obiettivi raggiunti), e i widget `IconaSezione` e `TitoloSezione` (icona in un quadratino colorato e testo), usati dai titoli delle sezioni; la regola e le scelte sono in `scelta_architetturale_colori.md`. `icone.dart` contiene le icone (solo simboli del tempo) che l'utente può dare ai valori del Meteo (`iconeValori`; nel database si salva il nome, es. `sole`) e `tempoDaCodice`, che traduce il codice WMO del meteo scaricato in descrizione e icona; `mostraSpiegazioneMeteo` (in `spiegazione_meteo.dart`) apre il pannello che spiega in parole ogni dato meteo della scheda; lo stesso pannello, `mostraSpiegazione` (titolo e voci), spiega anche come si leggono le classifiche delle statistiche. `UscitaProtetta` (in `dialoghi.dart`) avvolge i moduli di spot, pescata e divieto: se ci sono modifiche non salvate, il tasto indietro chiede *Uscire senza salvare?*. Per spot e pescata le modifiche si riconoscono confrontando la *firma* della bozza (tutto ciò che il salvataggio scriverebbe) con quella all'apertura, così un testo scritto e poi cancellato non conta.
* **`screens/`**: le schermate.
  * `HomeScreen`: schermata iniziale, con la barra in basso che passa tra *Pescate*, *Mappa* e *Statistiche*; le sezioni restano in memoria e non perdono la posizione o l'inquadratura. La mappa e le statistiche vengono create solo alla prima apertura della loro sezione. Quando un'altra schermata chiede di mostrare uno spot (`spotDaMostrareProvider`) passa alla sezione Mappa. La sezione Spot, con l'elenco degli spot, è stata tolta: gli spot si creano disegnandoli sulla mappa, si cercano con la lente della mappa e si consultano nella loro scheda (anche dai Cataloghi). La sezione aperta si ricorda per nome (`sezioneDaMemoria`); la posizione numerica salvata dalle versioni con tre sezioni viene ancora capita (la Mappa resta la Mappa, la vecchia sezione Spot riparte dalle Pescate).
  * `StatisticheScreen` ([REQ-FUN-20]) è un menu di schede una sotto l'altra (`_VoceMenu`: icona in un quadratino colorato, titolo, cosa c'è dentro e, per Panoramica e Obiettivi, un dato nel colore della scheda): **Panoramica** (`PanoramicaScreen`: riepilogo, specie, andamento, solo dati reali; la scheda mostra giornate e catture con il filtro attivo), **Dove** (`DoveScreen`: classifiche di categorie e spot), **Quando** (`QuandoScreen`: fascia oraria, meteo e, sotto, il Meteo osservato), **Condizioni** (`CondizioniScreen`: le altre condizioni indicate nelle pescate, una alla volta scelta da un chip perché possono essere molte, con la scelta ricordata in `condizioneSceltaProvider`; i dati vengono da `StatisticheService.getStatisticheCondizioni`, con una classifica per ogni condizione usata in almeno una pescata, anche disattivata, i valori nell'ordine della scala e quante uscite del filtro la hanno indicata: le altre non contano), **Assistente** (`AssistenteScreen`) e **Obiettivi** (`ObiettiviScreen`; la scheda mostra quanti obiettivi dell'anno in corso sono raggiunti, qualunque sia il filtro). La pagina era diventata troppo lunga: divisa per domanda (come va, dove, quando) ogni pagina sta in poco spazio. Le tre pagine di statistiche sono costruite da `_PaginaStatistiche` e hanno in cima lo stesso filtro, condiviso (`filtroStatisticheProvider`): scelto in una vale nelle altre; nel menu, se c'è un filtro attivo, la riga "Filtri attivi: …" lo ricorda e *Azzera* lo toglie. Dove e Quando hanno nella barra in alto la «i» della spiegazione delle classifiche (`_InfoClassifiche`). Medie e stime si scrivono con `formattaMedia` (in `etichette.dart`): sotto 1 due decimali, perché con una cifra sola valori diversi come 0,24 e 0,16 sembrerebbero uguali, da 1 in su una. Il contenuto delle pagine: in cima una riga di chip per il filtro (periodo, ambiente, categoria, specie, anche più di una, e con una specie sola una o più sue caratteristiche, che fanno contare solo le catture con quelle caratteristiche, sommate, con un avviso quando sono più di una; le scelte multiple usano un pannello comune, `_PannelloMultiplo`; ogni chip apre un pannello in basso, *Azzera* toglie tutto); sotto il riepilogo (giornate, catture, media per giornata, giornate senza catture con la quota, pescate, catture prese mentre si cercava altro e, con un anno, il confronto con l'anno prima), le specie come barre orizzontali con le giornate e, in piccole etichette, le caratteristiche in cui la specie è stata presa (toccandone una il filtro passa a quella) e l'andamento mese per mese con `fl_chart`, una linea per anno (al massimo gli ultimi quattro, con colori ben distinti; nell'anno in corso i mesi futuri non compaiono; toccando il grafico il valore ha al massimo un decimale), in catture o in media per giornata; in Dove e Quando la «i» in alto apre in un pannello dal basso (`_spiegaClassifiche`, come la spiegazione dei dati meteo) come si leggono tutte le classifiche che seguono (cosa conta come uscita, la stima, lo sforzo, l'ordine delle voci, il dato reale sotto) e, in fondo (`_CorrezioneVoto`), il voto con l'interruttore della correzione sperimentale (`correzioneVotoProvider`, spento in partenza e ricordato nella `MemoriaUi` con `ChiaviMemoria.correzioneVoto`) e, se accesa, i fattori in uso; e le classifiche per categoria (toccandone una il filtro passa a quella), spot (i primi 10, poi *Mostra tutti*; toccandone uno si apre la sua scheda) e fascia oraria (nell'ordine della giornata), con la stima (media pesata) e sotto il dato reale; le barre hanno il colore di ciò che rappresentano (`_Classifica.coloreDi`): la categoria con i colori della mappa (anche per gli spot, che mostrano la categoria in una targhetta), la fascia oraria con `coloreFascia`, le classi del meteo e delle condizioni con la loro scala (vedi `scelta_architetturale_colori.md`). I titoli delle sezioni hanno un'icona colorata (`TitoloSezione`) e i numeri del riepilogo stanno in quattro riquadri tenui con la loro icona. Nel grafico dell'andamento l'etichetta del massimo non si scrive quando non è un multiplo del passo, perché finirebbe sopra quella vicina; infine la sezione Meteo (`_SezioneMeteo`, con un suo provider `meteoStatisticheProvider` e la scelta dei giorni di pioggia in `giorniPioggiaProvider`), con le stesse classifiche nell'ordine naturale delle classi e le soglie della pioggia scritte in mm per i giorni scelti (3, 7 o 14), seguite dai giorni dall'ultima pioggia. Con la correzione spenta `datiStatisticheProvider` e `meteoStatisticheProvider` passano `FattoriVoto.nessuno` al servizio, quindi la stima tiene conto solo dello sforzo.
  * `ElencoPescateScreen`: senza pescate mostra una `GuidaVuota` (icona, titolo, spiegazione e il pulsante *Registra la prima pescata*); al primo avvio, quando non c'è ancora nessuno spot, è un benvenuto che spiega da dove partire (lo spot si crea con la prima pescata o con *Disegna* sulla Mappa) e propone *Hai un backup? Ripristinalo*. Al posto di un tutorial al primo avvio, che quasi tutti saltano, l'aiuto compare dove e quando serve. Con le pescate: pescate dalla più recente, divise per mese e raggruppate per giorno (`GiornataDiPesca`): ogni giornata è un riquadro bianco con data, numero di tratti e catture totali, e sotto i tratti in ordine di fascia oraria, ciascuno con spot (o *Spot eliminato*), fascia preceduta da un pallino nel suo colore (`coloreFascia`) e seguita da le icone delle condizioni osservate (es. il sole per "Meteo: Sereno", da `iconeCondizioniProvider`, che dipende dall'elenco), totale delle catture (in verde se ce ne sono, in grigio se zero), l'icona dello sforzo solo per *poco* e *in parte* (`iconaSforzo` in `etichette.dart`: una clessidra, uguale per i due livelli, che si distinguono nel tooltip; la stessa icona compare nella scheda della pescata, non nel modulo), la stella se la pescata ha catture memorabili (`pescateConMemorabiliProvider`), l'icona della macchina fotografica se ha foto (`pescateConFotoProvider`) e l'icona del meteo da scaricare. Così si vede subito quando più tratti sono stati pescati lo stesso giorno. *Nuova pescata* apre il modulo; il pulsante in alto scarica il meteo mancante e ne descrive l'esito; dal menu si aprono *Cataloghi* e *Backup e ripristino*.
  * `cataloghi/` ([REQ-FUN-04], [REQ-FUN-05], [REQ-FUN-09], [REQ-FUN-16]): `CataloghiScreen` è l'indice; `EscheScreen`, `SpecieScreen` (toccando una specie si apre `CaratteristicheScreen`), `CategorieScreen` e `AmbientiScreen` mostrano ogni elemento con quante pescate o spot lo usano e un menu: *Modifica* (nome e descrizione; il nuovo nome vale anche nelle pescate), *Nascondi*/*Mostra nei moduli* ed *Elimina*, proposto solo per gli elementi mai usati. Gli elementi nascosti stanno in fondo, sotto *Nascoste*. Per le esche *Nuova esca* e *Modifica* aprono `ModuloEscaScreen`, a tutta pagina: nome, descrizione e la stessa sezione *Foto* della pescata (`SezioneFoto`); uscendo con modifiche non salvate chiede conferma. Ogni riga del catalogo delle esche mostra a sinistra la miniatura della prima foto (`MiniaturaEsca`; toccandola si aprono le foto a tutto schermo) o un'icona se non ce ne sono; toccando la riga si apre `SchedaEscaScreen`, la scheda dell'esca in sola lettura (aperta anche toccando un'esca nella scheda della pescata): nome, foto, *Le tue pescate con questa esca* (*Pescate* e *Ultima giornata*; niente catture, perché in una pescata si usano più esche e una cattura non dice con quale), descrizione ed elenco delle pescate, ognuna apribile; la matita apre il modulo. Toccando una categoria o un ambiente si apre l'elenco dei suoi spot (`SpotFiltratiScreen`, che segue l'elenco degli spot) e da lì la scheda di ciascuno. Eliminando una categoria con degli spot si sceglie dove spostarli; un nuovo ambiente può partire con le condizioni di un altro. `CondizioniScreen` elenca le condizioni con valori e ambienti, riordinabili trascinando (l'ordine è quello del modulo della pescata); `ModuloCondizioneScreen` modifica nome, stato, valori (ordine della scala trascinando, icona scelta da una griglia solo per il Meteo, che non si può rinominare né eliminare, disattivazione per quelli usati, eliminazione per quelli mai usati) e ambienti, con l'avviso per le modifiche non salvate.
  * `BackupScreen`: *Crea backup* crea il file (nome con data e ora), lo rilegge per controllarlo, ne verifica la dimensione su disco e lo consegna con la condivisione di Android ("Salva su Drive", app File, email), poi conferma data, ora e dimensione e invita a controllare il file con *Scegli un backup*. *Scegli un backup* controlla il file e ne mostra il riepilogo (data, spot, divieti, pescate, catture, foto; un avviso se viene da una versione precedente dell'app) o il motivo per cui non si può usare; *Ripristina* chiede conferma prima di sostituire i dati, poi fa rileggere il database a tutte le schermate. Se il ripristino fallisce dice che i dati sono rimasti quelli di prima.
  * `ObiettiviScreen` ([REQ-FUN-11]), aperta dalla scheda *Obiettivi* del menu delle statistiche (non una sezione della barra in basso): in cima il chip dell'anno (`annoObiettiviProvider`, all'inizio quello in corso; le scelte, in `anniObiettiviProvider`, sono il prossimo anno, quello in corso e quelli con pescate o obiettivi), poi, in un riquadro ocra con la bandierina, quanti obiettivi sono raggiunti e, per ognuno, nome (specie, con la caratteristica se c'è), catture fatte su quelle da fare, una barra (verde con la spunta se raggiunto, verde acqua pallido se in corso, così risaltano solo i raggiunti) e quante ne mancano. Per un anno concluso la riga dice "2025 concluso" e gli obiettivi non raggiunti dicono quante catture sono mancate: è il riepilogo di fine anno. Toccando un obiettivo si apre `ModuloObiettivoScreen` per modificarlo o eliminarlo (cestino in alto, con conferma); il pulsante *Obiettivo* in basso ne aggiunge uno per l'anno mostrato. Il modulo ha la specie (tra quelle del catalogo non nascoste), la caratteristica facoltativa (una sola, [REQ-DES-04]; *Nuova caratteristica* ne scrive una che entra nel catalogo salvando l'obiettivo), quante catture e l'anno; `problemiObiettivo` rifiuta una quantità sotto 1 e un secondo obiettivo per la stessa specie (o caratteristica) nello stesso anno. I dati vengono da `obiettiviAnnoProvider` (una *family* per anno, che dipende dall'elenco delle pescate e quindi si aggiorna dopo ogni salvataggio). Salvando una pescata `RegistraPescataScreen` usa `salvaControllandoObiettivi` del modulo: legge gli obiettivi già raggiunti prima di salvare e li confronta con quelli dopo (`obiettiviRaggiunti` e `obiettiviAppenaRaggiunti` in `obiettivi_state.dart`); se ce n'è di nuovi l'avviso "Pescata salvata. Obiettivo raggiunto: Trota fario, 50 nel 2026" ha il pulsante *Vedi*, che apre gli obiettivi su quell'anno. Se la lettura degli obiettivi non riesce l'avviso semplicemente non compare: non blocca mai il salvataggio.
  * `AssistenteScreen` ([REQ-FUN-22]), dalla scheda *Assistente* del menu delle statistiche: senza chiave spiega come averne una e porta a `ImpostazioniAssistenteScreen`; con la chiave c'è la casella della domanda, quattro domande d'esempio da toccare e una riga che ricorda cosa va a Google. La risposta mostra la domanda, la frase (o "nessun risultato"), le barre per classifiche e andamenti o la tabella, *Vedi tutti i dati*, *Come l'ho calcolato* con la spiegazione a parole scritta dall'AI (quali pescate, cosa ha contato, in che ordine; la query SQL è dentro, a richiesta) e *Salva richiesta*. Sotto, le richieste salvate: toccandone una si rilancia sul telefono, il cestino la elimina. `ImpostazioniAssistenteScreen` ha i passi per creare la chiave, il campo per incollarla (nascosto), *Prova e salva* (chiede a Google l'elenco dei modelli, che non conta nelle richieste) e due menu per il modello principale e quello di riserva, ricordati nella `MemoriaUi`.
  * `GalleriaScreen` ([REQ-FUN-21]), aperta dall'icona *Catture da ricordare* in alto nell'elenco delle pescate: una griglia a tre colonne con una casella per cattura da ricordare (la miniatura della prima foto, o l'icona di un pesce se non ha foto, con specie e data), dalla più recente, e il numero di catture mostrate. In cima i chip *Anno* e *Specie* (`ChipFiltro` e `scegliUno` di `filtri.dart`, gli stessi delle statistiche), con *Azzera*; le scelte sono gli anni e le specie che hanno catture da ricordare. I dati vengono da `galleriaProvider` (`PescateRepository.getGalleria`: catture con foto, data e spot della pescata, si ricalcola con l'elenco delle pescate); il filtro (`filtroGalleriaProvider`) si applica in memoria (`filtraGalleria`), perché le catture da ricordare sono poche. Toccando una casella si apre `SchedaCatturaMemorabileScreen` con `conApriPescata`: in fondo *Apri la pescata* porta alla scheda della pescata (aperta dalla pescata il pulsante non c'è).
  * `SchedaPescataScreen`: spot (toccando il nome si apre la scheda dello spot, se esiste ancora), data e fascia, catture per specie con le caratteristiche e il totale, condizioni osservate dal pescatore, temperatura dell'acqua, esche (toccandone una si apre la sua scheda), quanto si è pescato il tratto e voto su come si è pescato (se indicati), catture memorabili (toccandone una si apre `SchedaCatturaMemorabileScreen`, con foto, spot e data, esca, caratteristiche e descrizione; la matita la modifica con le stesse regole del modulo e il cestino la elimina dalla pescata, con conferma, salvando solo quella cattura: `salvaMemorabile` ed `eliminaMemorabile` di `ElencoPescateNotifier`), note, foto (anteprime; toccandone una si apre `GalleriaFotoScreen`, a tutto schermo, con scorrimento e ingrandimento) e meteo. Le due sezioni hanno titoli diversi (*Condizioni osservate* e *Meteo da Open-Meteo*), così il meteo scelto dal pescatore non si confonde con quello scaricato. Il meteo mostra lo stato: *non disponibile* (spot senza coordinate), *da scaricare* (con il pulsante per scaricarlo, solo per giornate concluse) o i dati essenziali per la pesca: pioggia del giorno e dei 3, 7 e 14 giorni precedenti, temperatura dell'aria minima e massima, vento durante la pescata (media delle ore della fascia oraria, con direzione e nome della rosa dei venti, es. "da NO (Maestrale)") e pressione durante la pescata con l'andamento rispetto alle stesse ore del giorno prima (in calo, stabile o in aumento, soglia 3 hPa). Gli altri dati scaricati (codice del tempo, vento massimo, raffiche) restano salvati per le statistiche ma non sono mostrati: il tempo lo annota il pescatore nelle condizioni. Sotto le etichette meno chiare c'è una breve nota, e il pulsante *i* accanto al titolo apre una spiegazione breve. In fondo la quota della zona e l'attribuzione richiesta da Open-Meteo. Dalla barra in alto si modifica (riapre il modulo con i dati salvati) o si elimina, con conferma.
  * `SchedaSpotScreen`: scheda di uno spot in sola lettura, per consultarlo senza rischiare di modificarlo. Mostra il nome e, in due etichette, la categoria (nel suo colore della mappa, lo stesso di Dove) e l'ambiente; subito sotto *Le tue pescate qui*, il riepilogo in tre riquadri con etichetta (*Pescate*, con le giornate diverse se nello spot ci sono più tratti lo stesso giorno; *Ultima giornata*; *Catture in tutto*, in verde: su una riga sola il totale sembrava riferito all'ultima giornata), perché è ciò che si cerca più spesso; i titoli delle sezioni hanno la loro icona colorata (`TitoloSezione`), le informazioni stanno in un riquadro bianco con le righe separate da una linea, e nell'elenco delle pescate la fascia ha il pallino nel suo colore; poi, se lo spot ha almeno un punto, una piccola mappa ferma del tratto (`MappaDelTratto`, con lo sfondo scelto per la mappa grande e i crediti delle tessere): toccandola si torna alla schermata principale, che apre la sezione Mappa centrata sullo spot; poi voto, difficoltà, accessibilità, lunghezza (o l'avviso che senza punti il meteo non è disponibile), punti complicati, note e link del parcheggio (selezionabile, con il pulsante per copiarlo); in fondo l'elenco delle pescate nello spot, ognuna apribile. *Registra pescata qui* apre il modulo con lo spot già scelto; *Modifica* apre il modulo dello spot e, al ritorno, la scheda segue un eventuale cambio di nome e si chiude se lo spot è stato eliminato.
  * `ModuloSpotScreen` (nuovo spot o modifica, aperto per nome con `ModificaSpotScreen`): nome, categoria (con una categoria nuova scritta al momento, che nasce salvando lo spot; sceglierne un'altra chiede conferma prima di scartarla), ambiente, difficoltà, accessibilità, voto, punti del tratto (disegnati sulla mappa con *Disegna sulla mappa*, oppure incollati e confermati con il pulsante *Aggiungi punto*, con riordino e rimozione; il primo è quello del meteo; un punto rimasto nel campo viene aggiunto salvando), lunghezza calcolata o scritta a mano, punti complicati, note e link del parcheggio. Cambiando l'ambiente propone di collegare le condizioni già usate nelle pescate; l'eliminazione chiede conferma. Si chiude restituendo lo spot salvato. Uno spot nuovo può partire dai punti appena disegnati sulla mappa (`puntiIniziali`).
  * `RegistraPescataScreen` ([REQ-FUN-06], [REQ-FUN-07]), per una pescata nuova o da modificare: spot scelto da un pannello con ricerca per nome, categoria o ambiente (`scegliSpot` in `widgets/scelta_spot.dart`: l'elenco costruisce solo le righe visibili, perché il menu a tendina con centinaia di spot era lento; i risultati mettono prima gli spot il cui nome inizia con il testo, poi quelli che lo contengono nel nome, poi la categoria e infine l'ambiente, con `cercaSpot`), data (non futura), fascia oraria, condizioni dell'ambiente dello spot, temperatura dell'acqua (quella dell'aria viene dal meteo), esche (con ricerca e aggiunta di un'esca nuova: *Nuova esca* apre lo stesso `ModuloEscaScreen` del catalogo, con nome, descrizione e foto, in modalità bozza, che non salva niente e restituisce l'esca al modulo della pescata), catture per specie con totale e caratteristiche (con aggiunta di una specie nuova), totale della pescata, note e foto (sezione *Foto*: anteprime con la ✕ per toglierle, da spostare tenendole premute per cambiarne l'ordine, pulsanti *Dalla galleria* e *Scatta*; `SezioneFoto` in `widgets/foto_widgets.dart`, la stessa dei moduli di esca e cattura memorabile). Le foto si salvano nell'ordine scelto e si rileggono per id, quindi nello stesso ordine: non serve una colonna in più nel database. Scelto lo spot, la proposta delle specie cercate mette nelle catture una riga per ogni specie cercata (`_allineaCatture`: aggiunge le righe mancanti e toglie quelle vuote delle specie non più cercate, mai una riga con catture o con catture da ricordare), così basta scrivere il totale; lo stesso fanno i chip toccati a mano (`alternaSpecieCercata`: aggiungendo una specie compare la sua riga, togliendola sparisce la sua riga se è ancora vuota, le altre righe non si toccano); riaprendo una pescata le specie cercate senza catture tornano come righe vuote; una riga senza catture (`BozzaCattura.vuota`) non si salva e non chiede nulla, e per quella specie la pescata resta senza catture, cioè un cappotto se era cercata. Esche e specie nuove nascono salvando la pescata; togliere un'esca nuova o l'ultima riga che usa una specie nuova chiede conferma. Salvando, i problemi vengono elencati in un dialogo. Il pulsante *Nuovo spot*, come dalla mappa, apre prima il disegno del tratto e poi il modulo dello spot con i punti disegnati, e sceglie subito lo spot creato; chiudendo il disegno senza confermare non si apre niente. Aperta dalla scheda di uno spot sulla mappa, parte con quello spot già scelto (`spotIniziale`). Sotto le catture c'è la sezione *Catture memorabili* ([REQ-FUN-08]): ogni cattura memorabile è una delle catture già contate (4 trote di cui una memorabile restano 4 trote), quindi *Aggiungi cattura memorabile* è attivo solo quando c'è ancora una cattura che non è memorabile (altrimenti un testo spiega perché). Apre `ModuloCatturaMemorabileScreen` (`cattura_memorabile_screen.dart`), a tutta pagina: specie tra quelle delle catture, esca tra quelle selezionate nella pescata (facoltativa: si tocca per sceglierla e di nuovo per toglierla, come le caratteristiche), caratteristiche tra quelle contate per quella specie e non ancora usate da altre memorabili, foto e descrizione; non salva niente, restituisce la cattura alla bozza, che la salva con la pescata. Le catture già aggiunte (`RigaCatturaMemorabile`: miniatura, specie, esca, caratteristiche) si riaprono toccandole e si tolgono con la ✕, con conferma. I controlli seguono `scelta_architetturale_controlli_dei_moduli.md`: togliere una riga di catture o cambiarne la specie chiede conferma dicendo cosa si perde (memorabili di quella specie, specie nuova, conteggi delle caratteristiche) e lo toglie; i valori sbagliati (temperatura, specie ripetuta, caratteristica più del totale, memorabili in eccesso) si vedono subito in rosso sotto il campo o la sezione; il dialogo di *Salva* resta per i campi mancanti e come ultima rete. Misura e peso non ci sono: una cattura può essere memorabile per altro, e quando contano stanno nelle caratteristiche o nella descrizione. Prima delle note, *Quanto hai pescato il tratto* (*Poco*, *In parte*, *Tutto*, con `spiegazioneSforzo`; `impostaSforzo`) e *Come hai pescato*: tre chip facoltativi (*Male*, *Normale*, *Bene*) con una riga che spiega il criterio (`spiegazioneVoto` in `etichette.dart`); toccando di nuovo quello scelto lo si toglie (`impostaVoto`).

* **`mappa/`**: la mappa ([REQ-FUN-01], [REQ-FUN-02], [REQ-FUN-03], [REQ-FUN-18]). Le parti senza widget (`colori_mappa.dart`, `tratto_in_modifica.dart`) sono separate dalle schermate, così si provano con test unitari.
  * `MappaScreen`: senza spot né divieti (primo avvio), al posto della legenda un riquadro spiega come disegnare il primo tratto con *Disegna*. Spot e divieti su una mappa stradale (OpenStreetMap, predefinita) o topografica (OpenTopoMap, con curve di livello e corsi d'acqua), con i crediti richiesti dalle licenze. Le tessere scaricate restano nella cache del telefono per 30 giorni (configurata in `main` con `configuraCacheTessere`, al posto della durata decisa dal server), quelle appena uscite dallo schermo restano in memoria (`keepBuffer`) e mentre caricano la mappa ha un fondo chiaro: le zone già viste si aprono subito e si vedono anche senza rete. Nessuna tessera viene scaricata in anticipo, per rispettare la politica d'uso dei server gratuiti; la cache non è una garanzia per l'uso offline, perché Android può svuotarla quando lo spazio scarseggia. Gli spot si colorano per **stato** (blu se ci hai pescato, bianco se no), **voto** (sei fasce di un punto: meno di 5, 5–5,5, 6–6,5, 7–7,5, 8–8,5, 9 e oltre, dal viola scuro al giallo; bianco senza voto), **ambiente**, **categoria**, **difficoltà** o **accessibilità**, con la legenda dei soli valori presenti; tutte le linee hanno un bordo scuro, così anche quelle chiare si vedono. I colori restano distinguibili per chi è daltonico: le scale ordinate (voto, difficoltà) usano la scala *viridis*, la cui luminosità cresce sempre, così si leggono anche come "più scuro / più chiaro"; categorie e ambienti usano la tavolozza di Okabe e Ito; rosso e verde non sono mai usati per "male / bene"; un valore mancante (senza voto, difficoltà non indicata) è bianco, un colore che le scale non usano. Gli ambienti di base hanno colori fissi e quelli aggiunti i colori rimasti in ordine alfabetico; le categorie ricevono i colori in ordine alfabetico, calcolati su tutti gli spot (un filtro non li cambia), quindi le prime otto hanno colori tutti diversi. I divieti sono sempre rosso scuro tratteggiati. Uno spot con un solo punto è un segnaposto. Toccando una linea si apre il pannello dello spot, un'occhiata veloce senza lasciare la mappa (*Registra pescata qui*, *Dettagli*, che apre `SchedaSpotScreen`, e *Modifica*) o del divieto (*Modifica*). *Cerca uno spot* (la lente in alto) apre lo stesso pannello di ricerca della pescata (`scegliSpot`, per nome, categoria o ambiente): scelto uno spot, la mappa ne inquadra il tratto lasciando libera la parte bassa e apre il suo pannello; se lo spot non ha punti o è nascosto dai filtri lo dice, e per i filtri offre *Togli i filtri*. *Filtri* nasconde spot per stato, ambiente o categoria e i divieti; *La mia posizione* centra la mappa sul GPS; *Disegna* crea uno spot (si disegna il tratto, poi si apre il modulo con i punti) o un divieto. Mentre i dati si ricaricano la mappa resta quella di prima, così non perde l'inquadratura.
  * `DisegnaTrattoScreen`: disegno del tratto, usato da mappa, modulo dello spot e modulo del divieto. Tocco sulla mappa: punto in fondo; trascinamento: sposta il punto (mentre si trascina la mappa resta ferma); "+" a metà di un segmento: inserisce un punto; pressione lunga: lo elimina; *Annulla* torna indietro di un'operazione (un trascinamento intero conta come una). Mostra numero di punti e lunghezza, sullo sfondo gli altri spot e i divieti più chiari, e chiede conferma prima di uscire senza salvare. Restituisce i punti con *Fatto*.
  * `ModuloDivietoScreen`: nome, note e tratto di un divieto, con salvataggio ed eliminazione (con conferma).

L'interfaccia è in italiano anche nei componenti di Flutter (calendario, dialoghi) grazie a `flutter_localizations`.

Nell'app e nei test i nuovi tentativi automatici di Riverpod sono disattivati: un errore viene mostrato subito e l'utente può riprovare.

Il manifesto Android dichiara il permesso `INTERNET`, necessario alla versione di rilascio per scaricare il meteo e le tessere della mappa (la versione di debug lo ha già), e i permessi di posizione (`ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION`) per il pulsante *La mia posizione*.

### 4.6 `test/` — Test automatici
Una suite per componente, descritte nel `registro_dei_test_automatici.md`:
`database_integrita_test.dart` (schema), `migrazioni_test.dart` (aggiornamento dello schema tra versioni), `territorio_repository_test.dart`, `pescate_repository_test.dart`, `catalogo_repository_test.dart`, `obiettivi_repository_test.dart`, `obiettivi_test.dart` (catture per obiettivo, regole, schermata), `meteo_repository_test.dart`, `meteo_service_test.dart`, `statistiche_service_test.dart`, `spot_state_test.dart`, `pescate_state_test.dart`, `modulo_pescata_test.dart` e `modulo_spot_test.dart` (stato dell'interfaccia), `home_screen_test.dart`, `elenco_pescate_screen_test.dart`, `registra_pescata_screen_test.dart` e `modulo_spot_screen_test.dart` (schermate), `backup_service_test.dart` e `backup_screen_test.dart` (backup e ripristino), `foto_service_test.dart` (foto), `scheda_spot_test.dart` (scheda dello spot), `mappa_screen_test.dart` (ricerca di uno spot sulla mappa). La risposta finta di Open-Meteo usata da più suite, le condizioni di prova (Livello, Trasparenza e Fondo, che un database nuovo non ha più) e gli strumenti per le fotografie dello schema stanno in `test/supporto/`; le fotografie in `test/schemi/`.

---

## 5. Evoluzione dello schema
Il database è alla **versione 12**: le migrazioni hanno aggiunto i divieti (versione 2), la possibilità di nascondere esche, specie e caratteristiche e il codice del tempo nel meteo (3), tolto la vecchia colonna delle icone (4), ripulito il meteo da riscaricare (5), aggiunto le icone del Meteo (6) e le specie cercate nelle pescate, ricavate per lo storico dalle specie prese in ogni spot (7), il voto facoltativo su come si è pescato, lasciato vuoto per lo storico (8) e quanto si è pescato il tratto, anche questo facoltativo e vuoto per lo storico (9); con la versione 10 un database nuovo parte con il solo Meteo tra le condizioni, e Livello, Trasparenza e Fondo si tolgono dai database esistenti solo se nessuna pescata li usa (10); la versione 11 aggiunge le richieste salvate dell'assistente e la 12 l'altitudine degli spot, vuota finché non si apre la scheda. Ogni modifica allo schema alza la versione e aggiunge in `lib/data/migrazioni.dart` il passaggio che aggiorna i database esistenti senza perdere i dati; i test di `test/migrazioni_test.dart`, con le fotografie dello schema in `test/schemi/`, segnalano una modifica a `onCreate` senza migrazione e verificano che ogni versione precedente, aggiornata, coincida con un database nuovo. Motivazioni e funzionamento sono in `scelta_architetturale_migrazioni_del_database.md`. Lo stesso numero di versione è scritto nel manifesto del backup (ed è nel database copiato): un backup di una versione precedente viene aggiornato dalle migrazioni durante il ripristino, uno di una versione più recente viene rifiutato.
