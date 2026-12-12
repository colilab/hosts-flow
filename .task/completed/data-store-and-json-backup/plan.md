# Plan: Database dedicato e copie JSON automatiche dei profili

Date: 2026-12-12
Type: bugfix

## Original prompt

> Risolvere il difetto 0 di .task/defects.md: capita che spariscano tutti gli host configurati. Causa probabile: il ModelContainer SwiftData usa la configurazione di default e, con l'app non sandboxed, il database finisce nel file generico ~/Library/Application Support/default.store, condiviso con altre app e con le build Debug. Per sicurezza: dare a SwiftData un file dedicato (con migrazione dal vecchio default.store) e salvare una copia dei profili in un JSON locale, con possibilità di ripristino.

## Summary

I profili spariscono perché SwiftData salva in `~/Library/Application Support/default.store`, un file generico che qualsiasi altra app non sandboxed (e ogni build Debug) può riscrivere o ricreare; all'avvio successivo Host Flow trova il database vuoto e riscrive anche il blocco di `/etc/hosts` vuoto. Il database passa a un file riservato a Host Flow, separato tra build Debug e app installata; dopo ogni salvataggio viene scritta una copia JSON dei profili utente, nel formato dell'export, con rotazione delle ultime 10; all'avvio, se il database non ha profili utente ma l'ultima copia sì, i profili vengono ricreati da quella copia in silenzio. Per scelta non c'è migrazione dal vecchio `default.store`: chi aggiorna riparte senza profili utente e deve reimportare un export JSON.

## Capability: profile-persistence

### Requirement: Database riservato a Host Flow

I profili e i loro record DEVONO essere salvati in un database riservato a Host Flow, che nessun'altra app usa per default, così che un'altra app che crea o ricrea il proprio database non possa cancellarli. Le build Debug DEVONO usare un database e una cartella di copie separati da quelli dell'app installata, così che sviluppare non tocchi i profili veri. I profili salvati dalle versioni precedenti nel database condiviso NON DEVONO essere letti né modificati: dopo l'aggiornamento Host Flow riparte con il solo profilo Default.

#### Scenario: Un'altra app ricrea il database condiviso

- **DATO** i profili utente "Dev" e "Prod" salvati da Host Flow
- **QUANDO** un'altra app non sandboxed ricrea il proprio database con la configurazione di default di SwiftData
- **E** l'utente riavvia Host Flow
- **ALLORA** "Dev" e "Prod" sono ancora presenti con i loro record e il loro stato attivo

#### Scenario: Build Debug e app installata

- **DATO** l'app installata con i profili utente "Dev" e "Prod"
- **QUANDO** una build Debug di Host Flow viene avviata e l'utente vi crea il profilo "Test"
- **ALLORA** la build Debug non mostra "Dev" né "Prod"
- **E** l'app installata, riavviata, non mostra "Test"

#### Scenario: Aggiornamento da una versione precedente

- **DATO** profili utente salvati da una versione precedente di Host Flow nel database condiviso
- **QUANDO** l'utente avvia per la prima volta la versione aggiornata
- **ALLORA** la sidebar mostra solo il profilo Default
- **E** il database condiviso resta com'era

### Requirement: Copie automatiche dei profili

Dopo ogni salvataggio dei profili, Host Flow DEVE scrivere entro circa 2 secondi una copia JSON di tutti i profili utente, nel formato dell'archivio di export (versione 1, senza stato attivo né profilo Default), in una cartella riservata a Host Flow. Più salvataggi ravvicinati DEVONO produrre una sola copia. Una copia identica all'ultima scritta NON DEVE essere scritta. Host Flow DEVE conservare le 10 copie più recenti ed eliminare le più vecchie; l'ordine delle copie DEVE essere quello in cui sono state scritte, anche quando l'orologio di sistema viene spostato indietro. Una copia ancora in attesa DEVE essere scritta quando l'utente chiude Host Flow. Una copia DEVE poter essere importata da Impostazioni con l'import JSON esistente.

#### Scenario: Copia dopo una modifica

- **DATO** il profilo utente "Dev" con un record
- **QUANDO** l'utente rinomina "Dev" in "Develop"
- **ALLORA** entro circa 2 secondi compare una nuova copia che contiene il profilo "Develop" con il suo record

#### Scenario: Modifiche ravvicinate

- **QUANDO** l'utente disattiva tre record a meno di un secondo l'uno dall'altro
- **ALLORA** viene scritta una sola nuova copia, con i tre record disattivati

#### Scenario: Nessun cambiamento

- **DATO** l'ultima copia che corrisponde ai profili attuali
- **QUANDO** un salvataggio non cambia nessun profilo né record utente
- **ALLORA** non viene scritta nessuna nuova copia

#### Scenario: Rotazione

- **DATO** 10 copie già presenti
- **QUANDO** viene scritta una nuova copia
- **ALLORA** la copia più vecchia viene eliminata e ne restano 10

#### Scenario: Orologio spostato indietro

- **DATO** copie già presenti
- **QUANDO** l'orologio di sistema viene spostato indietro di un'ora
- **E** viene scritta una nuova copia
- **ALLORA** la nuova copia è la più recente per il confronto, la rotazione e il ripristino

#### Scenario: Chiusura subito dopo una modifica

- **DATO** l'utente che elimina l'ultimo profilo utente
- **QUANDO** l'utente chiude Host Flow meno di 2 secondi dopo
- **E** lo riavvia
- **ALLORA** nessun profilo viene ripristinato

#### Scenario: Copia importata a mano

- **QUANDO** l'utente importa una copia da Impostazioni con "Import from JSON…"
- **ALLORA** l'import la accetta come un archivio di export

### Requirement: Ripristino automatico all'avvio

All'avvio, prima di creare il profilo Default e prima della scrittura d'avvio di /etc/hosts, se il database non contiene profili utente e l'ultima copia leggibile ne contiene almeno uno, Host Flow DEVE ricreare i profili da quella copia senza chiedere nulla e senza mostrare messaggi. Una copia illeggibile DEVE essere saltata a favore di quella precedente. I profili ripristinati DEVONO arrivare inattivi, nell'ordine della copia, dopo il profilo Default. Le copie NON DEVONO essere scritte prima che questo controllo sia concluso, così che un database svuotato non sovrascriva l'ultima copia buona.

#### Scenario: Profili spariti

- **DATO** l'ultima copia con i profili "Dev" e "Prod"
- **E** il database senza profili utente
- **QUANDO** l'utente avvia Host Flow
- **ALLORA** "Dev" e "Prod" ricompaiono con i loro record, inattivi, dopo il profilo Default
- **E** non compare nessun messaggio

#### Scenario: Tutti i profili eliminati di proposito

- **DATO** l'utente che ha eliminato tutti i profili utente, così che l'ultima copia non ne contiene nessuno
- **QUANDO** l'utente riavvia Host Flow
- **ALLORA** nessun profilo viene ripristinato

#### Scenario: Ultima copia illeggibile

- **DATO** la copia più recente illeggibile e quella precedente con il profilo "Dev"
- **E** il database senza profili utente
- **QUANDO** l'utente avvia Host Flow
- **ALLORA** "Dev" ricompare con i suoi record, inattivo

#### Scenario: Nessuna copia

- **DATO** nessuna copia presente
- **QUANDO** l'utente avvia Host Flow con il database senza profili utente
- **ALLORA** nessun profilo viene ripristinato e l'avvio procede come oggi

## Design

- **Posizione dei file.** Database in `~/Library/Application Support/com.colilab.hostflow/HostFlow.store` (build Debug: `HostFlow-Debug.store`), copie in `~/Library/Application Support/com.colilab.hostflow/Backups/` (Debug: `Backups-Debug/`), con nomi `profiles-<sequenza a 6 cifre>-<yyyyMMdd-HHmmss UTC>.json`: l'ordine viene dalla sequenza, mai dall'orario, così che un orologio spostato indietro non scambi le copie (correzione dalla review); la cartella viene creata se manca. Motivo: un nome e una cartella propri tolgono la collisione con il `default.store` generico; la separazione Debug evita che sviluppare tocchi i profili veri (risposta 2).
- **Nessuna migrazione dal vecchio `default.store`** (risposte 1 e 5): il file non viene né letto né toccato, perché può appartenere ad altre app. Conseguenza accettata: chi aggiorna riparte con il solo Default e, alla prima scrittura d'avvio, il blocco di `/etc/hosts` si svuota. La voce di changelog lo dice in modo esplicito (esportare in JSON prima di aggiornare, reimportare dopo).
- **Quando si scrive la copia** (risposta 3): si osserva `ModelContext.didSave` sul `ModelContainer` condiviso, con un'attesa di 2 s che raggruppa i salvataggi; così sono coperte anche rinomina e import, che oggi non riscrivono `/etc/hosts`. Il contenuto è prodotto da `ExportService.exportAll(profiles:)` (`HostFlow/Helpers/ExportService.swift`), che già esclude Default e ordina per `order`; si confrontano i byte con l'ultima copia per saltare le copie identiche. Anche una copia senza profili viene scritta: così, dopo un'eliminazione voluta, l'ultima copia è vuota e il ripristino non scatta.
- **Formato** (risposta 6): identico all'export, senza `isActive`. Conseguenza accettata: dopo un ripristino i profili sono inattivi e `/etc/hosts` resta senza host finché l'utente non li riattiva.
- **Ripristino** (risposte 4 e 7): solo automatico e silenzioso, nessuna voce manuale in Impostazioni; una copia più vecchia si recupera importandola con l'import JSON esistente. Il ripristino legge l'ultima copia con la stessa decodifica di `ImportJSONService` (aggiungendo una variante che parte da `Data`) e inserisce i profili con `ProfileStore.applyImport(_:mode: .merge, context:)` (`HostFlow/Stores/ProfileStore.swift`): con il database senza profili utente, unire equivale a sostituire.
- **Chiusura dell'app** (correzione dalla review): alla `NSApplication.willTerminateNotification` la copia in attesa viene scritta subito, altrimenti un'eliminazione fatta appena prima di ⌘Q lascerebbe i profili nell'ultima copia e il ripristino li riporterebbe indietro.
- **Copia illeggibile** (correzione dalla review): il ripristino scorre le copie dalla più recente e usa la prima leggibile; una copia vuota ma leggibile ferma la ricerca, perché registra un'eliminazione voluta.
- **Dove gira il ripristino.** In `HostFlowApp.init`, subito dopo la creazione del container e prima che qualunque scena compaia: non dipende dall'apertura della finestra principale e precede la scrittura d'avvio di `ContentView`. Nell'ordine: `seedIfNeeded` (così Default prende `order` 0 e i profili ripristinati vengono dopo), controllo e ripristino, poi attivazione dell'osservazione per le copie. Il `seedIfNeeded` già chiamato da `ContentView` diventa un no-op.
- **Nessuna protezione extra della scrittura d'avvio** (risposta 8): resta il comportamento attuale.

## Steps

1. [x] Creare il `ModelContainer` su un file dedicato in Application Support/com.colilab.hostflow (`HostFlow.store`, `HostFlow-Debug.store` in Debug), creando la cartella se manca — `HostFlow/App/HostFlowApp.swift`
2. [x] Aggiungere a `ImportJSONService` la decodifica di un archivio a partire da `Data`, riusata dal file selezionato e dalle copie — `HostFlow/Helpers/ImportJSONService.swift`
3. [x] Creare il servizio delle copie: osservazione di `ModelContext.didSave` con attesa di 2 s, scrittura con `ExportService.exportAll`, salto delle copie identiche, rotazione delle ultime 10, cartella `Backups`/`Backups-Debug`, lettura dell'ultima copia — `HostFlow/Helpers/ProfileBackupService.swift`
4. [x] In `HostFlowApp.init` eseguire seed, ripristino silenzioso dall'ultima copia quando non ci sono profili utente, poi attivare le copie automatiche — `HostFlow/App/HostFlowApp.swift`, `HostFlow/Helpers/ProfileBackupService.swift`
5. [x] Rigenerare il progetto Xcode con `xcodegen generate` per includere il nuovo file — `HostFlow/HostFlow.xcodeproj/project.pbxproj`
6. [x] Segnare il difetto 0 come risolto, con il rimando alla nuova capability — `.task/defects.md`

## Out of scope

- Migrazione dei profili dal vecchio `default.store`.
- Ripristino manuale da Impostazioni e scelta tra le copie.
- Stato attivo dei profili nelle copie.
- Messaggio all'utente dopo un ripristino automatico.
- Protezione della scrittura d'avvio quando il database è vuoto.
- Gestione del `fatalError` quando il container non si carica.

---

Completed: 2026-12-12
Resolution: SwiftData store moved to a dedicated file (separate in Debug), JSON copies of the profiles after every save with rotation of 10, flush on quit and sequence-ordered names, silent restore from the latest readable copy at launch; no migration from default.store.
