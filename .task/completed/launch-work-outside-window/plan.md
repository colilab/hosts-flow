# Plan: Lavoro d'avvio fuori dalla finestra principale

Date: 2026-12-12
Type: bugfix

## Original prompt

> Task 5 di .task/defects.md

## Summary

La Task 5 di `.task/defects.md` raccoglie i difetti 12, 13, 34 e 35: la scrittura d'avvio di /etc/hosts, il watcher e il flush all'uscita vivono nel `.task` e negli `onReceive` di `ContentView`, quindi si fermano a finestra chiusa e ripartono a ogni riapertura; la scrittura pianificata all'uscita viene avviata ma non attesa; una modifica esterna entro 2 s da una scrittura propria viene ignorata per la soppressione dell'eco basata sull'mtime; l'alert d'errore di scrittura e i fogli del componente di sistema non compaiono a finestra chiusa; ⌘, non apre le Impostazioni con la finestra in primo piano (verificato dall'utente: ⌘Q funziona, ⌘, no). Il lavoro d'avvio e l'uscita passano a un `NSApplicationDelegate` che vive quanto l'app, la soppressione dell'eco viene tolta perché la riconciliazione del profilo Default è idempotente, alert e fogli aprono la finestra principale quando è chiusa e ⌘, diventa un comando di scena.

## Capability: hosts-file-sync

### Requirement: Scrittura all'avvio

Change: renamed from Write when the main window opens

A ogni avvio, una sola volta, Host Flow DEVE riscrivere il blocco dai profili salvati quando il componente di sistema è installato, che la finestra principale sia aperta o no, così che /etc/hosts corrisponda ai profili anche se è cambiato mentre Host Flow non era in esecuzione. Riaprire la finestra principale NON DEVE scrivere /etc/hosts. Quando il componente manca, questa scrittura DEVE essere saltata senza mostrare la richiesta d'installazione.

#### Scenario: Avvio con il componente installato

- **DATO** il componente di sistema installato
- **E** il blocco di /etc/hosts modificato a mano mentre Host Flow non era in esecuzione
- **QUANDO** Host Flow si avvia
- **ALLORA** il blocco viene riscritto dai profili salvati

#### Scenario: Avvio senza componente

- **DATO** il componente di sistema non installato
- **QUANDO** Host Flow si avvia
- **ALLORA** /etc/hosts non viene scritto
- **E** non compare nessuna richiesta d'installazione

#### Scenario: Finestra riaperta

- **DATO** Host Flow in esecuzione con la finestra principale chiusa
- **E** il blocco di /etc/hosts modificato a mano dopo l'avvio
- **QUANDO** l'utente riapre la finestra principale
- **ALLORA** /etc/hosts non viene scritto e il blocco resta come modificato a mano

### Requirement: Pending write at quit

Change: modified

Quando Host Flow esce con una scrittura pianificata o in corso, a finestra principale aperta o chiusa, DEVE avviare subito la scrittura pianificata e DEVE attendere la fine di quella e di qualunque scrittura in corso prima di terminare il processo, al più per il tempo massimo di risposta del componente di sistema. Quando il componente manca o la scrittura fallisce, Host Flow DEVE uscire senza mostrare la richiesta d'installazione né l'alert d'errore.

#### Scenario: Uscita subito dopo una modifica

- **DATO** il componente di sistema installato e la finestra principale chiusa
- **E** l'utente ha attivato un profilo dalla menu bar meno di 500 ms fa
- **QUANDO** l'utente sceglie Esci
- **ALLORA** i record del profilo sono in /etc/hosts prima che il processo termini

#### Scenario: Uscita senza componente

- **DATO** il componente di sistema non installato
- **E** l'utente ha attivato un profilo meno di 500 ms fa
- **QUANDO** l'utente esce da Host Flow
- **ALLORA** Host Flow termina senza mostrare la richiesta d'installazione
- **E** /etc/hosts non viene scritto

### Requirement: Default profile follows external edits

Change: modified

Finché Host Flow è in esecuzione, a finestra principale aperta o chiusa, DEVE sorvegliare /etc/hosts e, circa 300 ms dopo l'ultima modifica, DEVE riconciliare i record del profilo Default con le voci di sistema standard di macOS trovate fuori dal blocco gestito: una voce che manca nel profilo Default viene aggiunta, una voce commentata o decommentata fuori dal blocco cambia lo stato abilitato del record, e un record del Default la cui voce non compare più fuori dal blocco viene rimosso. Le righe personalizzate aggiunte fuori dal blocco NON DEVONO cambiare nessun profilo. Le modifiche fatte dentro il blocco NON DEVONO essere rilette: la scrittura successiva le sovrascrive. La sorveglianza DEVE continuare quando un editor salva /etc/hosts sostituendo il file.

#### Scenario: Voce di sistema commentata a mano

- **DATO** la riga `255.255.255.255 broadcasthost` fuori dal blocco
- **QUANDO** un altro programma la commenta come `# 255.255.255.255 broadcasthost`
- **ALLORA** il record corrispondente del profilo Default diventa disabilitato

#### Scenario: Voce di sistema rimossa a mano

- **QUANDO** un altro programma cancella la riga `::1 localhost` fuori dal blocco
- **ALLORA** il record `::1 localhost` sparisce dal profilo Default

#### Scenario: Riga personalizzata aggiunta fuori dal blocco

- **QUANDO** un altro programma aggiunge `192.168.1.10 nas.home` fuori dal blocco
- **ALLORA** nessun profilo cambia

#### Scenario: Modifica dentro il blocco

- **DATO** il profilo attivo "Dev" con il record abilitato `127.0.0.1 app.local`
- **QUANDO** un altro programma commenta quel record dentro il blocco
- **ALLORA** "Dev" non cambia
- **E** la scrittura successiva ripristina `127.0.0.1 app.local`

#### Scenario: File sostituito da un editor

- **QUANDO** un editor salva /etc/hosts sostituendo il file, con una voce di sistema commentata
- **ALLORA** il record corrispondente del profilo Default diventa disabilitato

#### Scenario: Finestra principale chiusa

- **DATO** Host Flow in esecuzione con la finestra principale chiusa
- **QUANDO** un altro programma commenta `255.255.255.255 broadcasthost` fuori dal blocco
- **ALLORA** il record corrispondente del profilo Default diventa disabilitato
- **E** lo è già quando l'utente riapre la finestra principale

### Requirement: Riconciliazione anche subito dopo una scrittura propria

Change: renamed from Own writes are not treated as external edits

Host Flow DEVE riconciliare il profilo Default dopo ogni modifica di /etc/hosts, anche quando arriva durante una scrittura propria o subito dopo. La riconciliazione che segue una scrittura propria NON DEVE cambiare nessun profilo, perché una scrittura propria non tocca le voci di sistema fuori dal blocco gestito.

#### Scenario: Scrittura propria

- **QUANDO** Host Flow scrive /etc/hosts
- **ALLORA** nessun profilo cambia per effetto di quella scrittura

#### Scenario: Modifica esterna subito dopo una scrittura propria

- **DATO** Host Flow ha scritto /etc/hosts meno di 2 secondi fa
- **QUANDO** un altro programma commenta una voce di sistema fuori dal blocco
- **ALLORA** circa 300 ms dopo il record corrispondente del profilo Default diventa disabilitato

### Requirement: Avvisi di scrittura a finestra chiusa

Quando deve comparire l'alert "Failed to write /etc/hosts", il foglio "Install the system component" o il foglio "Update the system component" e la finestra principale è chiusa, Host Flow DEVE aprire la finestra principale in primo piano e mostrarvi l'alert o il foglio, invece di aspettare che l'utente la riapra.

#### Scenario: Scrittura fallita dalla menu bar

- **DATO** la finestra principale chiusa
- **E** /etc/hosts che non si può scrivere
- **QUANDO** l'utente attiva un profilo dalla menu bar
- **ALLORA** la finestra principale si apre in primo piano con l'alert "Failed to write /etc/hosts"

#### Scenario: Componente mancante dalla menu bar

- **DATO** la finestra principale chiusa
- **E** il componente di sistema non installato
- **QUANDO** l'utente attiva un profilo dalla menu bar
- **ALLORA** la finestra principale si apre in primo piano con il foglio "Install the system component"

## Capability: first-run-onboarding

### Requirement: Adoption when the write does not go through

Change: modified

Il nuovo profilo DEVE essere creato e la procedura guidata segnata come completata prima che la scrittura venga tentata, e i record adottati DEVONO restare in attesa di rimozione, anche attraverso un'uscita da Host Flow, finché una scrittura di /etc/hosts non riesce. Quando all'adozione manca il componente di sistema, Host Flow DEVE chiedere di installarlo ([privileged-helper](privileged-helper.md)) e NON DEVE toccare /etc/hosts. La prima scrittura riuscita dopo l'adozione, che sia quella che segue l'installazione, quella avviata da Retry nell'alert d'errore di scrittura, quella all'avvio di Host Flow o quella dopo una modifica, DEVE rimuovere i record in attesa come fa la scrittura che segue l'adozione; le scritture successive sono scritture normali ([hosts-file-sync](hosts-file-sync.md)). "Clean /etc/hosts" DEVE scartare la rimozione in attesa, perché elimina i profili che contengono i record adottati, che quindi restano nel file fuori dal blocco.

#### Scenario: Componente mancante all'adozione

- **DATO** il componente di sistema non installato
- **E** /etc/hosts contiene `10.0.0.5 api.local` fuori dal blocco gestito
- **QUANDO** l'utente sceglie "Continue" nell'anteprima
- **ALLORA** la procedura guidata si chiude ed è completata, con il nuovo profilo creato
- **E** Host Flow chiede di installare il componente di sistema
- **E** /etc/hosts non cambia

#### Scenario: Rimozione dopo l'installazione del componente

- **DATO** i record adottati mentre il componente di sistema mancava
- **E** /etc/hosts contiene `10.0.0.5 api.local` fuori dal blocco gestito
- **QUANDO** l'utente installa il componente di sistema dalla richiesta
- **ALLORA** `10.0.0.5 api.local` non compare più fuori dal blocco gestito
- **E** il blocco gestito contiene `10.0.0.5 api.local` sotto il nuovo profilo

#### Scenario: Rimozione dopo Retry

- **DATO** la scrittura che ha seguito l'adozione è fallita e l'alert d'errore di scrittura è mostrato
- **E** /etc/hosts contiene `10.0.0.5 api.local` fuori dal blocco gestito
- **QUANDO** l'utente sceglie Retry e la scrittura riesce
- **ALLORA** `10.0.0.5 api.local` non compare più fuori dal blocco gestito
- **E** il blocco gestito contiene `10.0.0.5 api.local` sotto il nuovo profilo

#### Scenario: Rimozione in attesa dopo un riavvio

- **DATO** i record adottati mentre il componente di sistema mancava e la richiesta d'installazione annullata
- **E** l'utente è uscito da Host Flow e ha installato il componente di sistema dalle Impostazioni in un'altra sessione senza che nessuna scrittura riuscisse
- **QUANDO** Host Flow si avvia e la sua scrittura d'avvio riesce
- **ALLORA** `10.0.0.5 api.local` non compare più fuori dal blocco gestito
- **E** il blocco gestito contiene `10.0.0.5 api.local` sotto il nuovo profilo

#### Scenario: Clean scarta la rimozione in attesa

- **DATO** i record adottati mentre il componente di sistema mancava e la richiesta d'installazione annullata
- **QUANDO** l'utente sceglie "Clean /etc/hosts" e installa il componente di sistema dalla richiesta
- **ALLORA** `10.0.0.5 api.local` resta in /etc/hosts fuori dal blocco gestito
- **E** /etc/hosts non contiene nessun blocco gestito

## Capability: menu-bar

### Requirement: Scorciatoie da tastiera con la finestra in primo piano

Con una finestra di Host Flow in primo piano, ⌘, DEVE aprire la finestra delle Impostazioni portandola davanti e ⌘Q DEVE far uscire Host Flow, anche se Host Flow non mostra il proprio menu nella barra dei menu di sistema.

#### Scenario: ⌘, dalla finestra principale

- **DATO** la finestra principale di Host Flow in primo piano
- **QUANDO** l'utente preme ⌘,
- **ALLORA** la finestra delle Impostazioni si apre davanti alla finestra principale

#### Scenario: ⌘Q dalla finestra principale

- **DATO** la finestra principale di Host Flow in primo piano
- **QUANDO** l'utente preme ⌘Q
- **ALLORA** Host Flow esce e la sua icona lascia la barra dei menu

## Design

- **`AppDelegate` con `@NSApplicationDelegateAdaptor`** (scelta dell'utente): vive quanto l'app, non quanto la finestra. `HostFlowApp.init` gli passa `ProfileStore` e `ModelContainer` dopo seed e restore; in `applicationDidFinishLaunching` avvia la scrittura d'avvio (`applyOnLaunch`) e il watcher, che diventa una proprietà del delegate e non più uno `@State` di `ContentView`. È l'unico punto da cui si può attendere una scrittura all'uscita, con `applicationShouldTerminate` → `.terminateLater`.
- **Scrittura d'avvio una volta per avvio** (scelta dell'utente): riaprire la finestra non riscrive più /etc/hosts. Lo scenario "The block does not come back after Clean" resta vero.
- **Flush all'uscita atteso** (scelta dell'utente): `ProfileStore` tiene il `Task` della scrittura in corso; un nuovo metodo asincrono per l'uscita avvia la scrittura pianificata senza richiesta d'installazione quando il componente manca, poi attende la scrittura in corso. Il limite di tempo è il timeout XPC di 10 s già presente (Task 4); errori e componente mancante non mostrano nulla, l'app esce comunque. Il `flushPendingWrite` attuale viene sostituito.
- **Nessuna soppressione dell'eco** (scelta dell'utente): `syncDefaultFromFile` è idempotente e le scritture proprie non toccano le voci di sistema fuori dal blocco (la rimozione d'onboarding riguarda solo record non di sistema), quindi si tolgono sia il filtro sull'mtime sia quello su `isWritingHosts`. `lastWriteAt` resta perché lo usa `SettingsView`.
- **Alert e fogli aprono la finestra** (scelta dell'utente): `MenuBarLabel`, sempre presente nella barra dei menu, osserva `store.lastWriteError` e `store.helperPrompt` e, quando uno dei due compare, chiama `NSApp.activate` e `openWindow(id: "main")`, che porta avanti la finestra esistente o la apre. Alert e fogli restano in `ContentView`, dove vengono mostrati appena la finestra c'è.
- **Wizard di primo avvio** (scelta dell'utente): il controllo resta a ogni apertura della finestra, nel `.task` di `ContentView`, che perde la scrittura d'avvio, il seed ridondante, il watcher e il flush all'uscita.
- **⌘, come comando di scena** (scelta dell'utente): `.commands { CommandGroup(replacing: .appSettings) { … } }` in `HostFlowApp` con un pulsante `.keyboardShortcut(",")` che attiva l'app e chiama `openSettings` (macOS 14). Il menu resta invisibile per `LSUIElement`, ma le sue scorciatoie funzionano, come già ⌘Q. Il testo del pulsante usa una chiave localizzata esistente se c'è (`menubar.item.settings`), altrimenti una nuova in `Localizable.xcstrings` con `en` e `it`.
- **Difetti verificati**: 35 confermato dall'utente (solo ⌘, non funziona); 34 confermato dalla lettura del codice (`.task`, `@State` del watcher e `onReceive` legati alla gerarchia della finestra), ricontrollato eseguendo l'app durante la prova degli scenari.

## Steps

1. [x] Creare `AppDelegate` con scrittura d'avvio, watcher e uscita con `.terminateLater`, collegarlo in `HostFlowApp` con `@NSApplicationDelegateAdaptor` e aggiungere il comando ⌘, per le Impostazioni — `HostFlow/App/AppDelegate.swift`, `HostFlow/App/HostFlowApp.swift`
2. [x] Tenere il `Task` della scrittura in corso e sostituire `flushPendingWrite` con un flush asincrono per l'uscita, senza richiesta d'installazione né alert — `HostFlow/Stores/ProfileStore.swift`
3. [x] Togliere la soppressione dell'eco su mtime e `isWritingHosts` dal watcher — `HostFlow/Helpers/HostsFileWatcher.swift`
4. [x] Lasciare in `ContentView` solo il controllo del wizard, togliendo scrittura d'avvio, seed, watcher e flush all'uscita — `HostFlow/App/ContentView.swift`
5. [x] Aprire la finestra principale da `MenuBarLabel` quando compaiono l'errore di scrittura o la richiesta del componente — `HostFlow/Views/MenuBar/MenuBarView.swift`
6. [x] Aggiungere la chiave del comando Impostazioni se non ne esiste una riusabile e rigenerare il progetto — `HostFlow/Resources/Localizable.xcstrings`, `HostFlow/project.yml`
7. [x] Segnare risolti i difetti 12, 13, 34, 35 e la Task 5 — `.task/defects.md`

## Out of scope

- Serializzazione delle scritture di /etc/hosts e scritture scadute completate dopo (difetto 45).
- Lingua dei testi costruiti nel codice e errori fuori dal catalogo (Task 6).
- Codice morto come `HostsFileWatcher.stop` e `ProfileStore.toggleProfile` (Task 8).
- Correzione della riga del README sulle scorciatoie, che dopo questa task torna vera.

---

Completed: 2026-12-12
Resolution: lavoro d'avvio, watcher e uscita spostati in AppDelegate con attesa delle scritture all'uscita, soppressione dell'eco rimossa, alert e fogli che aprono la finestra principale, ⌘, come comando di scena.
