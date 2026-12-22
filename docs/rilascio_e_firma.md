# Rilascio e firma dell'app

Come si prepara una versione installabile di *Diario di pesca* (un file APK) da mandare a chi la usa, e come si aggiorna.

## Identità dell'app

| Cosa | Valore | Si può cambiare? |
|---|---|---|
| Identificativo (`applicationId`) | `it.locacele.diariopesca` | **No**: con un identificativo diverso il telefono la vede come un'altra app, accanto alla vecchia, e i dati restano nella vecchia |
| Nome sotto l'icona (`android:label`) | Diario Pesca | Sì, in qualsiasi momento (corto perché ci stia intero sotto l'icona) |
| Nome dell'app (titolo, tesi) | Diario di pesca | Sì |
| Versione (`version` in `pubspec.yaml`) | `1.0.0+4` | A ogni rilascio: la parte prima del `+` è quella che vede l'utente, il numero dopo il `+` deve **sempre crescere**, o il telefono rifiuta l'aggiornamento |

## La chiave di firma

Android installa un aggiornamento sopra la versione già installata (tenendo i dati) solo se ha **lo stesso identificativo e la stessa firma**. La firma si fa con una chiave personale, creata una volta sola.

* Durante lo sviluppo (`flutter run`) l'app è firmata con una chiave di prova che Flutter crea sul PC: va bene per provare, non per distribuire.
* Per il rilascio si usa la chiave definitiva, che **non va mai su GitHub** e **non va persa**: senza di lei non si possono più pubblicare aggiornamenti per chi ha già installato l'app. Va tenuta in un posto sicuro con una copia (una chiavetta, un cloud personale).

### Creare la chiave (una volta sola)

Dal Prompt dei comandi, in una cartella **fuori dal progetto** (es. `D:\Chiavi`):

```
keytool -genkey -v -keystore D:\Chiavi\diario_pesca.jks -keyalg RSA -keysize 2048 -validity 10000 -alias diariopesca
```

`keytool` è nel JDK di Android Studio (es. `C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe`, se il comando non si trova). Chiede due password (quella del file e quella della chiave, possono essere uguali) e alcuni dati (nome, città): bastano quelli veri o anche solo il nome.

### Dire a Gradle dove sta la chiave

Creare il file `diario_pesca/android/key.properties` (escluso da Git: vedi `android/.gitignore`):

```
storePassword=la_password_del_file
keyPassword=la_password_della_chiave
keyAlias=diariopesca
storeFile=D:/Chiavi/diario_pesca.jks
```

Nel percorso si usano le barre `/`. `android/app/build.gradle.kts` legge questo file; se manca, la versione di rilascio viene firmata con la chiave di prova e Gradle stampa un avviso.

## Creare l'APK

Dalla cartella `diario_pesca`:

```
flutter test
flutter build apk --release
```

Il file è `build/app/outputs/flutter-apk/app-release.apk`: si manda così com'è (WhatsApp, email, Drive). Sul telefono va permessa l'installazione da origini sconosciute per l'app con cui lo si apre.

## Il backup

Il backup automatico di Android (sul Google Drive dell'utente e nel passaggio diretto a un telefono nuovo) è **spento** (`android:allowBackup="false"` e `res/xml/regole_backup.xml`):

* copierebbe di nascosto il database con i dati personali;
* la chiave di Gemini è cifrata con una chiave che resta nel telefono: su un altro telefono sarebbe un dato illeggibile.

Il modo per salvare e spostare i dati è il backup dell'app (*Backup e ripristino*), che crea un file ZIP sotto il controllo dell'utente; la chiave di Gemini non c'è e va reinserita.

## Passaggio alla 1.0.0

Fino alla versione 0.2.0 l'identificativo era quello provvisorio di Flutter (`com.example.diario_pesca`), quindi la 1.0.0 si installa come app nuova:

1. nella vecchia app: *Backup e ripristino* → *Crea backup*, e salvare il file;
2. installare la 1.0.0 (compare accanto alla vecchia);
3. nella nuova app: *Hai un backup? Ripristinalo* (o dal menu *Backup e ripristino*) e scegliere il file;
4. reinserire la chiave di Gemini nelle impostazioni dell'assistente;
5. controllato che ci sia tutto, disinstallare la vecchia app.

## Aggiornamenti successivi

1. Aumentare la versione in `pubspec.yaml` (es. `1.0.1+5`: il numero dopo il `+` sempre più alto);
2. `flutter test` e `flutter build apk --release` (con `key.properties` al suo posto);
3. mandare il nuovo APK: installandolo sopra il vecchio, i dati restano.
