@echo off
setlocal
set PKG=com.example.diario_pesca
set DB_NAME=diario_pesca.db
rem Destinazione: la cartella in cui si trova questo script (diario_pesca),
rem qualunque sia il disco o il percorso del progetto.
set DEST=%~dp0

rem adb: prima nell'Android SDK di questo PC (flutter doctor -v), poi nei posti abituali, poi nel PATH (per
rem esempio quello che arriva con scrcpy).
set ADB=
if exist "D:\Android\Sdk\platform-tools\adb.exe" set ADB="D:\Android\Sdk\platform-tools\adb.exe"
if not defined ADB if exist "%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe" set ADB="%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe"
if not defined ADB if defined ANDROID_HOME if exist "%ANDROID_HOME%\platform-tools\adb.exe" set ADB="%ANDROID_HOME%\platform-tools\adb.exe"
if not defined ADB if defined ANDROID_SDK_ROOT if exist "%ANDROID_SDK_ROOT%\platform-tools\adb.exe" set ADB="%ANDROID_SDK_ROOT%\platform-tools\adb.exe"
if not defined ADB for /f "delims=" %%A in ('where adb 2^>nul') do if not defined ADB set ADB="%%A"
if not defined ADB (
  echo adb non trovato. Cercalo con "flutter doctor -v" ^(riga "Android SDK at ..."^)
  echo e aggiungi la sua cartella platform-tools al PATH, oppure scrivi il percorso qui sotto in ADB.
  pause
  exit /b 1
)
echo Uso adb: %ADB%

echo [1/4] Chiusura app per salvare eventuali modifiche pendenti...
%ADB% shell am force-stop %PKG% || goto errore

echo [2/4] Controllo file sul telefono...
%ADB% shell "run-as %PKG% ls -la databases" || goto errore

echo [3/4] Estrazione database...
%ADB% shell "run-as %PKG% cat databases/%DB_NAME% > /data/local/tmp/%DB_NAME%" || goto errore

echo [4/4] Copia sul PC...
%ADB% pull /data/local/tmp/%DB_NAME% "%DEST%%DB_NAME%" || goto errore

echo.
echo Operazione completata! Premi F5 in DBeaver per aggiornare i dati.
pause
exit /b 0

:errore
echo.
echo Qualcosa non ha funzionato: controlla che il telefono sia collegato con il debug USB
echo attivo e che l'app sia installata da "flutter run" ^(la versione di debug^).
pause
exit /b 1
