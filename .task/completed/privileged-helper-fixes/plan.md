# Plan: Componente di sistema affidabile e diagnosticabile

Date: 2026-12-12
Type: bugfix

## Original prompt

> Task 4 di .task/defects.md

## Summary

Chiude i difetti 14–20 di `.task/defects.md` sul componente di sistema (capability `privileged-helper`). Quando una scrittura fallisce per una connessione rifiutata o interrotta, l'app capisce il perché senza cambiare l'helper: un servizio non registrato fa comparire il foglio d'installazione, un helper di un'altra versione un nuovo foglio "Update the system component", un rifiuto con l'helper giusto un alert chiaro. Le chiamate XPC scadono dopo 10 secondi. Installazione, disinstallazione e controllo dello stato girano fuori dal main thread, così spinner e pulsanti disabilitati si vedono davvero. La risorsa mancante dal bundle porta lo stato a Error. Lo script privilegiato arriva a `osascript` come argomento; il testo personalizzato del dialogo di amministratore, che macOS 27 ignora, viene tolto con le sue chiavi.

## Capability: privileged-helper

### Requirement: Install prompt when a write finds no component

Change: modified

Il componente di sistema è formato da due file, `/Library/PrivilegedHelperTools/com.colilab.hostflow.helper` e `/Library/LaunchDaemons/com.colilab.hostflow.helper.plist`. Ogni volta che Host Flow sta per scrivere /etc/hosts (dopo una modifica, con Retry nell'alert di errore di scrittura, con "Clean /etc/hosts", quando si applica il wizard del primo avvio) e uno dei due file manca, NON DEVE scrivere nulla e DEVE mostrare nella finestra principale il foglio "Install the system component", che spiega che la password di amministratore serve una sola volta, con i pulsanti Cancel e Install…. Cancel DEVE chiudere il foglio e lasciare /etc/hosts com'è; la modifica resta in Host Flow e il tentativo di scrittura successivo mostra di nuovo il foglio. La scrittura eseguita all'avvio NON DEVE mostrare il foglio quando i file mancano: viene saltata in silenzio. Prima di una scrittura si controlla solo la presenza dei due file; un servizio non registrato si riconosce dopo che la scrittura è fallita.

#### Scenario: Modifica senza il componente

- **DATO** il componente di sistema non è installato
- **QUANDO** l'utente attiva un profilo
- **ALLORA** /etc/hosts non cambia
- **E** nella finestra principale compare il foglio "Install the system component"

#### Scenario: Foglio annullato

- **DATO** il foglio "Install the system component" è aperto
- **QUANDO** l'utente clicca Cancel
- **ALLORA** il foglio si chiude e /etc/hosts non cambia
- **E** la modifica successiva a un profilo o a un record mostra di nuovo il foglio

#### Scenario: Avvio senza il componente

- **DATO** il componente di sistema non è installato
- **QUANDO** Host Flow si avvia
- **ALLORA** non compare nessun foglio e /etc/hosts non cambia

### Requirement: Diagnosi quando il componente non accetta la richiesta

Quando una scrittura di /etc/hosts, compresa quella d'avvio, fallisce perché la connessione al componente di sistema viene rifiutata o interrotta, Host Flow DEVE controllare, senza bloccare l'interfaccia, se il servizio `com.colilab.hostflow.helper` è registrato presso il sistema e se il componente installato è identico a quello incluso nell'app in esecuzione. Con il servizio non registrato DEVE mostrare il foglio "Install the system component"; con un componente installato diverso da quello dell'app DEVE mostrare il foglio "Update the system component"; negli altri casi DEVE mostrare l'alert di errore di scrittura con il messaggio "The system component refused the request from Host Flow. Reinstall it from Settings.". In tutti e tre i casi /etc/hosts NON DEVE cambiare.

#### Scenario: File presenti ma servizio non registrato

- **DATO** entrambi i file del componente esistono ma nessun servizio `com.colilab.hostflow.helper` è registrato presso il sistema
- **QUANDO** l'utente attiva un profilo
- **ALLORA** /etc/hosts non cambia
- **E** compare il foglio "Install the system component" al posto dell'alert di errore di scrittura

#### Scenario: Componente di un'altra versione

- **DATO** il componente installato è diverso da quello incluso nell'app e ne rifiuta la connessione
- **QUANDO** l'utente attiva un profilo
- **ALLORA** /etc/hosts non cambia
- **E** compare il foglio "Update the system component"

#### Scenario: Rifiuto con il componente dell'app

- **DATO** il componente installato è registrato, identico a quello incluso nell'app, e rifiuta la connessione
- **QUANDO** l'utente attiva un profilo
- **ALLORA** /etc/hosts non cambia
- **E** compare l'alert di errore di scrittura con il messaggio "The system component refused the request from Host Flow. Reinstall it from Settings."

#### Scenario: Componente di un'altra versione all'avvio

- **DATO** il componente installato è diverso da quello incluso nell'app e ne rifiuta la connessione
- **QUANDO** Host Flow si avvia
- **ALLORA** compare il foglio "Update the system component"

### Requirement: Tempo massimo di risposta del componente

Una richiesta di scrittura al componente di sistema che non riceve risposta entro 10 secondi DEVE essere considerata fallita: Host Flow DEVE chiudere la connessione, smettere di indicare una scrittura in corso e mostrare l'alert di errore di scrittura con il messaggio "The system component did not respond within 10 seconds.".

#### Scenario: Componente bloccato

- **DATO** il componente di sistema accetta la connessione ma non risponde
- **QUANDO** l'utente attiva un profilo
- **ALLORA** dopo 10 secondi l'indicatore di scrittura in corso sparisce
- **E** compare l'alert di errore di scrittura con il messaggio "The system component did not respond within 10 seconds."

### Requirement: Install from the prompt, then write

Change: modified

Install… nel foglio "Install the system component" e Update… nel foglio "Update the system component" DEVONO chiedere la password di amministratore tramite il dialogo di autenticazione standard di macOS. Il foglio "Update the system component" spiega che il componente installato appartiene a un'altra versione di Host Flow e ne rifiuta le richieste, e che per aggiornarlo serve la password di amministratore, con i pulsanti Cancel e Update…; Cancel lo chiude lasciando /etc/hosts com'è. Mentre l'operazione è in corso i pulsanti del foglio DEVONO essere disabilitati con uno spinner accanto, e l'app DEVE restare reattiva. Quando l'installazione riesce, il foglio DEVE chiudersi e Host Flow DEVE scrivere subito /etc/hosts dai profili correnti, con la normale scrittura dei profili attivi, qualunque operazione abbia fatto comparire il foglio; come ogni scrittura, toglie anche da fuori del blocco i record che un'adozione del primo avvio ha lasciato in attesa ([first-run-onboarding](first-run-onboarding.md)). Quando l'installazione fallisce, anche perché l'utente annulla il dialogo di autenticazione, il foglio DEVE restare aperto con il messaggio d'errore sotto la descrizione e NON DEVE essere scritto nulla.

#### Scenario: Installazione riuscita

- **DATO** il foglio d'installazione è comparso attivando un profilo
- **QUANDO** l'utente clicca Install… e inserisce una password di amministratore
- **ALLORA** il foglio si chiude
- **E** /etc/hosts è scritto con il blocco gestito dei profili attivi

#### Scenario: Autenticazione annullata

- **DATO** il foglio d'installazione è aperto
- **QUANDO** l'utente clicca Install… e annulla il dialogo di autenticazione di macOS
- **ALLORA** il foglio resta aperto e mostra il messaggio d'errore in rosso
- **E** /etc/hosts non cambia

#### Scenario: Foglio aperto da Clean /etc/hosts

- **DATO** il componente di sistema non è installato
- **E** l'utente ha eseguito "Clean /etc/hosts", che ha fatto comparire il foglio d'installazione
- **QUANDO** l'installazione riesce
- **ALLORA** il blocco gestito e la riga vuota che lo precede spariscono da /etc/hosts

#### Scenario: Foglio aperto dal wizard del primo avvio

- **DATO** il componente di sistema non è installato
- **E** l'applicazione del wizard del primo avvio ha fatto comparire il foglio d'installazione
- **QUANDO** l'installazione riesce
- **ALLORA** /etc/hosts è scritto con il blocco gestito del nuovo profilo
- **E** le righe personalizzate adottate non compaiono più fuori dal blocco

#### Scenario: Aggiornamento riuscito

- **DATO** il foglio "Update the system component" è comparso attivando un profilo
- **QUANDO** l'utente clicca Update… e inserisce una password di amministratore
- **ALLORA** il foglio si chiude
- **E** /etc/hosts è scritto con il blocco gestito dei profili attivi

#### Scenario: App reattiva durante l'installazione

- **DATO** il foglio d'installazione è aperto
- **QUANDO** l'utente clicca Install… e il dialogo di autenticazione di macOS è aperto
- **ALLORA** i pulsanti del foglio sono disabilitati e lo spinner è visibile
- **E** il main thread di Host Flow non resta bloccato in attesa del dialogo

### Requirement: Installation replaces any previous registration

Change: modified

L'installazione DEVE prima fermare e deregistrare qualsiasi servizio già registrato con l'etichetta `com.colilab.hostflow.helper`, compresa una registrazione rimasta quando l'app è stata eliminata senza disinstallare il componente (per esempio da una disinstallazione Homebrew), poi mettere il componente incluso nell'app in esecuzione al posto di quello installato, di proprietà di root, e registrarlo. L'installazione DEVE fallire con un errore, e lo stato del componente DEVE diventare Error, quando al termine il servizio non risulta registrato o quando l'app in esecuzione non contiene il componente; in quest'ultimo caso il dialogo di autenticazione NON DEVE comparire.

#### Scenario: Registrazione rimasta

- **DATO** un servizio `com.colilab.hostflow.helper` è ancora registrato ma i suoi file sono stati rimossi
- **QUANDO** l'utente installa il componente
- **ALLORA** l'installazione riesce e il componente al suo posto è quello incluso nell'app in esecuzione

#### Scenario: Servizio non registrato dopo l'installazione

- **DATO** il sistema rifiuta di registrare il servizio
- **QUANDO** l'utente installa il componente
- **ALLORA** l'installazione fallisce con un messaggio d'errore che contiene "service not registered after bootstrap"

#### Scenario: Componente mancante dall'app

- **DATO** l'app in esecuzione non contiene il componente
- **QUANDO** l'utente clicca Install… in Impostazioni
- **ALLORA** non compare nessun dialogo di autenticazione
- **E** sotto il pulsante compare l'errore "Helper resource not found in app bundle:" seguito dal percorso mancante
- **E** lo stato diventa Error

### Requirement: An app update leaves the installed component in place

Change: modified

Il componente installato DEVE essere sostituito solo da un'installazione o da un aggiornamento avviati da Host Flow; aggiornare l'app NON DEVE sostituirlo, e il componente continua ad accettare solo le build che autorizza. Quando una release dell'app è autorizzata con una chiave diversa da quella di cui si fida il componente installato, la prima scrittura che fallisce DEVE far comparire il foglio "Update the system component", e dopo l'aggiornamento le scritture DEVONO riuscire.

#### Scenario: Release autorizzata con una chiave nuova

- **DATO** il componente installato si fida della chiave di autorizzazione di una release precedente
- **E** Host Flow è stato aggiornato a una release autorizzata con una chiave nuova
- **QUANDO** l'utente attiva un profilo
- **ALLORA** /etc/hosts non cambia e compare il foglio "Update the system component"
- **E** dopo Update… e la password di amministratore /etc/hosts è scritto con il blocco gestito dei profili attivi

### Requirement: System component section in Settings

Change: modified

Impostazioni DEVE mostrare una sezione "System component" con una riga Status: Installed in colore secondario, Not installed o Error in rosso. Lo stato DEVE essere controllato presso il sistema ogni volta che la sezione compare, senza bloccare l'interfaccia: Installed solo quando entrambi i file del componente esistono e il servizio è registrato, Not installed altrimenti. La sezione DEVE mostrare Uninstall… quando lo stato è Installed e Install… altrimenti; mentre un'operazione è in corso il pulsante DEVE essere disabilitato con uno spinner accanto, e Impostazioni DEVE restare reattiva. Un errore dell'ultima operazione è mostrato in rosso sotto il pulsante, e un'installazione o una disinstallazione fallita porta lo stato a Error. Installare da Impostazioni NON DEVE scrivere /etc/hosts.

#### Scenario: Stato controllato all'apertura

- **DATO** entrambi i file del componente esistono ma il servizio non è registrato
- **QUANDO** l'utente apre Impostazioni
- **ALLORA** lo stato è Not installed ed è mostrato il pulsante Install…

#### Scenario: Installazione da Impostazioni fallita

- **DATO** lo stato è Not installed
- **QUANDO** l'utente clicca Install… e annulla il dialogo di autenticazione
- **ALLORA** lo stato diventa Error e il messaggio d'errore compare sotto il pulsante

#### Scenario: Installazione da Impostazioni riuscita

- **DATO** lo stato è Not installed e una modifica a un profilo non è mai stata scritta
- **QUANDO** l'utente clicca Install… e inserisce una password di amministratore
- **ALLORA** lo stato diventa Installed ed è mostrato Uninstall…
- **E** /etc/hosts non viene scritto fino al tentativo di scrittura successivo

#### Scenario: Spinner durante l'operazione

- **DATO** lo stato è Not installed
- **QUANDO** l'utente clicca Install… e il dialogo di autenticazione di macOS è aperto
- **ALLORA** il pulsante è disabilitato e lo spinner è visibile accanto
- **E** il main thread di Host Flow non resta bloccato in attesa del dialogo

## Capability: menu-bar

### Requirement: Icon colour

Change: modified

L'icona della menu bar DEVE essere rossa finché l'ultima scrittura di `/etc/hosts` è fallita, fino a quando il suo errore viene chiuso o parte una nuova scrittura; una scrittura che la diagnosi del componente di sistema trasforma nel foglio d'installazione o d'aggiornamento conta come fallita finché il foglio non viene chiuso. Altrimenti DEVE avere il colore d'accento di sistema quando almeno un profilo utente è attivo, e il colore secondario quando nessuno lo è. Il profilo Default NON DEVE contare come profilo attivo, così l'icona dice se gli host dell'utente sono in vigore.

#### Scenario: Un profilo utente attivo

- **DATO** l'ultima scrittura di `/etc/hosts` è riuscita
- **QUANDO** l'utente attiva un profilo diverso da Default
- **ALLORA** l'icona prende il colore d'accento di sistema

#### Scenario: Solo Default attivo

- **DATO** l'ultima scrittura di `/etc/hosts` è riuscita
- **E** nessun profilo diverso da Default è attivo
- **QUANDO** l'utente guarda la menu bar
- **ALLORA** l'icona ha il colore secondario

#### Scenario: Scrittura fallita

- **DATO** uno o più profili utente sono attivi
- **QUANDO** una scrittura di `/etc/hosts` fallisce
- **ALLORA** l'icona diventa rossa

#### Scenario: Scrittura rifiutata da un componente di un'altra versione

- **DATO** il componente installato è diverso da quello incluso nell'app e ne rifiuta la connessione
- **E** la finestra principale è chiusa
- **QUANDO** l'utente attiva un profilo dalla menu bar
- **ALLORA** l'icona diventa rossa e il tooltip è "Host Flow — Failed to write /etc/hosts"

#### Scenario: Errore di scrittura chiuso

- **DATO** l'icona è rossa dopo una scrittura fallita
- **QUANDO** l'utente chiude l'errore di scrittura o il foglio del componente, oppure parte una nuova scrittura di `/etc/hosts`
- **ALLORA** l'icona torna al colore d'accento o secondario, secondo i profili utente attivi

## Design

- **Diagnosi al fallimento, helper invariato (difetti 14, 15, 16).** L'helper non cambia: rifiuta ancora la connessione e scrive il motivo nel log di sistema. Lato app, `HostsXPCClient` traduce gli errori di connessione (`NSCocoaErrorDomain` 4097 interrupted, 4099 invalid, e il proxy mancante) in `HostFlowClientError.connectionFailed`; gli errori restituiti dall'helper passano così come sono. Su `connectionFailed`, `ProfileStore` chiama `HelperInstaller.diagnose() async`, che controlla i file e `launchctl print` (fuori dal main thread) e confronta l'helper installato con quello del bundle (`FileManager.contentsEqual(atPath:andPath:)`). Esiti: `.notRegistered` → foglio d'installazione, `.outdated` → foglio di aggiornamento, `.refused` → `lastWriteError` con il messaggio di rifiuto (anche quando il componente non è nel bundle). Il confronto si fa solo dopo un fallimento, perché il binario dell'helper cambia quasi a ogni build (la firma ha un timestamp): usarlo prima chiederebbe la password a ogni aggiornamento. Il percorso di scrittura resta con il solo controllo dei file prima di scrivere, come vuole la convenzione: `launchctl` gira solo dopo un fallimento, mai sul percorso normale. `isWritingHosts` resta `true` finché la diagnosi non finisce. La diagnosi vale per tutte le scritture: `startWrite` (modifiche, Riprova, wizard, avvio) e la rimozione del blocco di `resetManagedBlock`. Le due condividono un unico metodo privato che esegue l'operazione e gestisce errore e diagnosi.
- **Foglio unico a due varianti.** `ProfileStore.helperMissing: Bool` diventa `helperPrompt: HelperPrompt?` (`enum HelperPrompt: Identifiable { case install, update }`). `ContentView` usa `.sheet(item:)` e passa la variante a `HelperOnboardingSheet`, che sceglie titolo, descrizione e pulsante (`Install…` / `Update…`) e mostra un `ProgressView` piccolo accanto ai pulsanti durante l'operazione. Dopo un'installazione riuscita resta la scrittura normale (`store.writeHosts`), che senza profili attivi rimuove anche il blocco (caso "Clean").
- **Timeout di 10 s (difetto 19).** In `writeHosts` un `Task` parallelo dorme 10 s, poi, tramite `ResumeOnce`, riprende la continuation con `HostFlowClientError.timedOut` e invalida la connessione; la risposta dell'helper cancella il task. Al timeout non c'è diagnosi: il servizio risponde alla connessione ma è bloccato.
- **Install, uninstall e verifica dello stato asincroni (difetto 20, confermato dal codice).** Con l'SDK di Xcode 27 `View` è `@MainActor`: il `Task {}` di `runInstall()` eredita il main actor e `waitUntilExit()` lo blocca per tutto il dialogo. `install()`, `uninstall()` e `refreshStatusVerified()` diventano `async`. I processi (`osascript`, `launchctl`) si avviano con un helper `runProcess` che attende la fine tramite `terminationHandler` e `withCheckedThrowingContinuation`, quindi senza bloccare un thread; `status` si aggiorna sul main actor. `refreshStatus()` (solo controllo dei file) resta sincrono.
- **Risorsa mancante → Error (difetto 17).** I `guard` sui file del bundle si spostano dentro il `do/catch` di `install()`.
- **Niente prompt personalizzato, script via argv (difetto 18).** Durante la prova degli scenari è emerso che su macOS 27 il dialogo di amministratore ignora `with prompt` (verificato anche con un `osascript` minimo): mostra il proprio testo, che già nomina l'app che avvia lo script. Deciso con l'utente: si tolgono il parametro `prompt` e le chiavi `helper.install.prompt` / `helper.uninstall.prompt`, e il requisito sul testo del dialogo esce dal piano. Lo script resta passato come argomento: `osascript -e 'on run argv' -e 'do shell script (item 1 of argv) with administrator privileges' -e 'end run' <script>`. Arriva come dato e non come codice AppleScript, quindi non serve escaping.
- **Altezza del foglio.** Durante la prova, con l'errore visibile, la descrizione del foglio veniva troncata dall'altezza fissa di 220 pt: il foglio ora ha una larghezza fissa e un'altezza minima, e i testi vanno a capo.
- **Testi.** Le chiavi nuove vanno in `Localizable.xcstrings` con `en` e `it`: `onboarding.helper.update.title` ("Update the system component" / "Aggiorna il componente di sistema"), `onboarding.helper.update.description` ("The installed system component belongs to a different version of Host Flow and refuses its requests. Updating it requires the administrator password." / "Il componente di sistema installato appartiene a un'altra versione di Host Flow e rifiuta le sue richieste. Per aggiornarlo serve la password di amministratore."), `common.button.update` ("Update…" / "Aggiorna…"), `error.client.refused` ("The system component refused the request from Host Flow. Reinstall it from Settings." / "Il componente di sistema ha rifiutato la richiesta di Host Flow. Reinstallalo da Impostazioni."), `error.client.timeout` ("The system component did not respond within 10 seconds." / "Il componente di sistema non ha risposto entro 10 secondi."). I testi letterali già esistenti di `HostFlowClientError` restano alla Task 6 (difetto 23).
- **Icona della menu bar dopo la diagnosi (rilievo della code review).** Un fallimento che la diagnosi trasforma in foglio non imposta `lastWriteError`, e con la finestra chiusa non si vedeva nulla: `ProfileStore.writeFailedOnHelper` resta vero finché il foglio non si chiude o non parte una nuova scrittura, e la menu bar legge `hasWriteFailure` (`lastWriteError` o quel flag). Il caso "file mancanti", in cui nessuna scrittura parte, resta senza icona rossa. Che il foglio compaia solo con la finestra aperta è il difetto 34 (Task 5).
- **Scrittura scaduta completata in ritardo (rilievo della code review, non corretto).** Dopo il timeout l'helper può ancora completare la richiesta e sovrascrivere una scrittura più recente: chiuderlo richiede un numero di sequenza lato helper o la serializzazione delle scritture, quindi è annotato come follow-up sul difetto 45.
- **Documentazione contraddetta dal codice.** Lo scenario di oggi "Prompt raised by Clean /etc/hosts" dice che i marker restano; il codice (dalla Task 2) rimuove il blocco. Il blocco `modified` descrive il comportamento reale.
- **Note per provare gli scenari.** Su questa macchina c'è un helper Release installato (21 maggio 2026). L'app Debug non ha il manifest firmato, quindi quell'helper la rifiuta, e il suo binario è diverso dall'helper Debug del bundle: è il caso "Componente di un'altra versione". L'aggiornamento installa l'helper Debug, che accetta tutti. Per il caso "Rifiuto con il componente dell'app" serve una build Release locale senza manifest firmato, con il suo helper installato. Il caso "non registrato" richiede `sudo launchctl bootout system/com.colilab.hostflow.helper`, il timeout `sudo kill -STOP` sul processo dell'helper: comandi che lancia l'utente. Alla fine l'utente reinstalla l'helper dall'app in `/Applications` (Impostazioni → Disinstalla → Installa).

## Steps

1. [x] Timeout di 10 s, traduzione degli errori di connessione XPC in `connectionFailed` e nuovi casi `timedOut` / `refused` con messaggi dal catalogo — `HostFlow/Helpers/HostsXPCClient.swift`
2. [x] `install()`, `uninstall()` e `refreshStatusVerified()` asincroni con processi attesi fuori dal main thread, `guard` del bundle dentro il `do/catch`, `osascript` con lo script in argv e senza prompt personalizzato, nuovo `diagnose() async` (non registrato / diverso dal bundle / rifiutato) — `HostFlow/Helpers/HelperInstaller.swift`
3. [x] `helperPrompt: HelperPrompt?` al posto di `helperMissing`, metodo unico di scrittura che su `connectionFailed` lancia la diagnosi e apre il foglio giusto o l'alert di rifiuto, usato da `startWrite` e da `resetManagedBlock` — `HostFlow/Stores/ProfileStore.swift`
4. [x] Foglio con variante install/update, spinner, altezza adattata al contenuto e chiamata `async` all'installer; binding `.sheet(item:)` su `helperPrompt` — `HostFlow/Views/Onboarding/HelperOnboardingSheet.swift`, `HostFlow/App/ContentView.swift`
5. [x] Sezione helper di Impostazioni con install, uninstall e verifica dello stato `async` — `HostFlow/Views/Settings/HelperSettingsSection.swift`
6. [x] Chiavi nuove in `en` e `it`, chiavi del prompt tolte — `HostFlow/Resources/Localizable.xcstrings`
7. [x] Difetti 14–20 segnati come risolti e Task 4 come risolta — `.task/defects.md`
8. [x] Icona rossa e tooltip d'errore della menu bar anche per una scrittura fallita che ha aperto il foglio del componente — `HostFlow/Stores/ProfileStore.swift`, `HostFlow/Views/MenuBar/MenuBarView.swift`

## Out of scope

- Cambiare l'helper per mandare all'app il motivo preciso del rifiuto: resta nel log di sistema.
- Uno stato "da aggiornare" mostrato in anticipo in Impostazioni o all'avvio, prima che una scrittura fallisca.
- Tradurre i testi letterali già esistenti di `HostsFileError`, `HostFlowClientError` e `HelperError`, e la lingua di `String(localized:)` (Task 6, difetti 22–23).
- Il codice morto `import ServiceManagement`, `HelperInstallerError.authorizationFailed` e `HostFlowClientError.helperNotInstalled` (Task 8, difetto 42).
- La serializzazione delle scritture di `/etc/hosts` (difetto 45).

---

Completed: 2026-12-12
Resolution: Connection failures to the system component are diagnosed into an install sheet, an update sheet or a refusal alert, XPC writes time out after 10 s, install/uninstall no longer block the main thread, a missing bundled component sets Error, and the unusable custom admin prompt was removed.
