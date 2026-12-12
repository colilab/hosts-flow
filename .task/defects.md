# Difetti noti — Host Flow

Difetti emersi durante la costruzione della documentazione viva (lettura del codice, non esecuzione). Ognuno è materiale per una `/task`; quelli marcati **da verificare** vanno prima confermati eseguendo l'app. I comportamenti osservabili sono già descritti come scenari "di oggi" nella capability indicata: correggerli è un `Change: modified` su quella capability.

Riferimenti al codice relativi a `HostFlow/` salvo dove indicato.

## Piano delle task

I difetti aperti sono raggruppati in 8 task, ognuna su un'area di codice e una capability, da fare in quest'ordine. Ogni task parte con `/task` citando il proprio numero, ad esempio `/task Task 1 di .task/defects.md`. Nella loro task, i difetti **da verificare** si confermano per primi eseguendo l'app: uno che non si riproduce esce dalla task.

| # | Task | Difetti | Capability | Tipo | Da verificare | Stato |
|---|---|---|---|---|---|---|
| 1 | **Import JSON sicuro e completo** — validazione di IP e hostname, riscrittura di `/etc/hosts` dopo Sostituisci, plurale del conteggio | 2, 9, 24 | import-export | bugfix | — | risolta |
| 2 | **Integrità del blocco gestito** — marker invertiti, marker di apertura orfano, nome di profilo che imita un marker, rinomina senza riscrittura, "Pulisci" con helper mancante, blocco vuoto che ricompare, descrizione falsa di "Pulisci", permessi del file | 1, 6, 8, 10, 11, 21, 26, 43 | hosts-file-sync | bugfix | 1, 21 | risolta |
| 3 | **Onboarding senza perdite** — hostname non valido, righe aggiunte a wizard aperto, duplicati senza helper, commenti che iniziano con un IP, messaggio di "Inizia da zero", nome "Default", anteprima delle voci di sistema | 3, 4, 5, 7, 27, 30, 32 | first-run-onboarding | bugfix | — | risolta |
| 4 | **Componente di sistema** — rifiuto del chiamante invisibile, helper non aggiornato, servizio fantasma, risorsa mancante, testo della richiesta admin, timeout XPC, install sincrono | 14–20 | privileged-helper | bugfix | 20 | risolta |
| 5 | **Lavoro d'avvio fuori dalla finestra** — task d'avvio, watcher, flush all'uscita e alert fuori da `ContentView`; eco basata sull'mtime; ⌘Q e ⌘, | 12, 13, 34, 35 | hosts-file-sync, menu-bar | bugfix (con refactor) | 34, 35 | risolta |
| 6 | **Lingua dell'app ovunque** — `String(localized:)` che segue la lingua scelta, errori nel catalogo, voci non tradotte, errore dell'avvio al login | 22, 23, 25, 28 | app-settings | bugfix | — | risolta |
| 7 | **Profili nella sidebar** — rinomina duplicata senza messaggio, selezione dopo un'eliminazione, stato di ricerca e ordinamento al cambio di profilo | 29, 31, 33 | profile-management | bugfix | 33 | da fare |
| 8 | **Pulizia repo** — script e release (suggerimento di `publish.sh`, messaggio di `full-release.sh`, "CDHash" nei commenti, hardened runtime, commento del cask, `*.key` in `.gitignore`) e codice morto | 36–42 | — | chore | 39 | da fare |

**Note:**
- **Le task 1, 2 e 3 vengono prima:** la 1 chiude l'iniezione di righe in `/etc/hosts`, la 2 e la 3 i crash e le perdite di dati.
- **Il difetto 23** (errori fuori dal catalogo) sta tutto nella task 6, anche se in parte riguarda l'helper: la task 4 cambia il comportamento, la 6 i testi.
- **La task 5 viene dopo la 2:** sposta la sequenza d'avvio e tocca la stessa logica di scrittura.
- **Il difetto 0** è già risolto e non ha una task.

## Critici — crash, sicurezza, perdita di dati

0. ~~**Capita che spariscano tutti gli host configurati**~~ — **risolto**: database in un file riservato a Host Flow (separato per le build Debug), copie JSON automatiche delle ultime 10 versioni dei profili e ripristino silenzioso all'avvio; vedi capability `profile-persistence`. Senza migrazione dal vecchio `default.store`. Analisi originale (segnalato dall'utente, causa non confermata): Tutti i profili utente e i loro record scompaiono.
   - **Causa probabile:** il `ModelContainer` usa una `ModelConfiguration` senza URL né nome (`App/HostFlowApp.swift:7-13`). L'app non è in sandbox, quindi il database SwiftData finisce nel file generico `~/Library/Application Support/default.store`, verificato su questa macchina.
     - Lo stesso percorso è il default di qualsiasi altra app non in sandbox che usa SwiftData o Core Data senza configurazione esplicita: altri progetti in sviluppo, build Debug lanciate da Xcode, tool di terze parti.
     - Un'app con uno schema diverso può migrare o ricreare quel file, e i dati di Host Flow vanno persi.
     - Le build Debug e quella installata condividono lo stesso database.
   - **Altre cause da escludere:**
     - "Pulisci /etc/hosts", che elimina tutti i profili utente e ha una descrizione falsa (vedi 26);
     - l'import JSON in modalità Sostituisci;
     - il `fatalError` se il container non si carica: un file corrotto blocca l'avvio invece di essere recuperato.
   - **Proposta, da decidere nella `/task`:**
     - **Database dedicato:** `ModelConfiguration` con un URL proprio, per esempio `~/Library/Application Support/com.colilab.hostflow/HostFlow.store`, e migrazione una tantum dal vecchio `default.store` se contiene dati di Host Flow.
     - **Copia di sicurezza in JSON locale:** un archivio nel formato di export già esistente (`ExportPayload`, versione 1), scritto a ogni modifica, insieme alla scrittura con attesa, o almeno all'avvio e all'uscita. Va in una cartella dell'app, con rotazione di qualche copia datata, e serve un'azione "Ripristina dall'ultima copia" e/o il ripristino automatico quando il database risulta vuoto ma esiste una copia.
     - Un ORM come Sequelize non si applica: è una libreria Node.js. SwiftData è già un database SQLite. Il punto è dargli un file suo e affiancargli una copia JSON indipendente.
   - Non c'è ancora uno scenario: quando la causa è confermata, va aggiunto alla capability `profile-management`, o in una nuova capability sulla persistenza dei dati.

1. ~~**Marker in ordine inverso → crash a ogni scrittura** (da verificare). Se in `/etc/hosts` il marker di chiusura precede quello di apertura, `HostsFileManager.replaceBlock` costruisce un range `start...end` con `start > end` e va in trap, anche alla scrittura d'avvio. Solo `parse()` lancia `malformedBlock`~~ — **risolto** (Task 2). — `Helpers/HostsFileManager.swift` (`replaceBlock`) · capability `hosts-file-sync`
2. ~~**Import JSON senza validazione → righe iniettabili in `/etc/hosts`.**~~ — **risolto** (Task 1). Nomi, IP e hostname dell'archivio sono presi così come sono: un hostname con un a capo o con il marker di chiusura aggiunge righe arbitrarie al blocco gestito o lo rompe; un IP non valido arriva in `/etc/hosts` appena il profilo viene attivato. — `Helpers/ImportJSONService.swift`, `Stores/ProfileStore.swift` (`applyImport`) · `import-export`
3. ~~**Onboarding: righe con hostname non valido perse.** Una riga come `10.0.0.7 my_service.local` non viene importata (hostname non valido) ma il prune la cancella da `/etc/hosts`.~~ — **risolto** (Task 3). — `Helpers/HostsFileParser.swift`, `Helpers/HostsFileManager.swift` (`pruneUnmanagedKeepingSystem`) · `first-run-onboarding`
4. ~~**Onboarding: righe aggiunte a wizard aperto perse.** Il prune rilegge il file al momento della scrittura, ma il profilo è costruito dai record trovati all'apertura: una riga aggiunta nel frattempo viene rimossa e non finisce da nessuna parte.~~ — **risolto** (Task 3). — `HostsFileManager.swift` (`pruneAndWrite` path), `ProfileStore.swift` · `first-run-onboarding`
5. ~~**Onboarding senza helper → record duplicati.** Se il componente di sistema manca all'applicazione, compare il prompt di installazione e il prune non gira; l'onboarding però è già segnato completato (`markFirstRunOnboardingCompleted` prima di `pruneAndWrite`), quindi la scrittura successiva lascia le righe custom fuori dal blocco **e** le scrive dentro. Stesso esito con **Riprova** dopo una scrittura fallita subito dopo l'adozione (Riprova fa una scrittura normale, senza prune).~~ — **risolto** (Task 3). — `Stores/ProfileStore.swift` (~184-200), `App/ContentView.swift` · `first-run-onboarding`, `privileged-helper`
6. ~~**Solo marker di apertura presente → righe utente perse.** Viene accodato un secondo blocco; alla scrittura successiva tutto ciò che sta tra il marker orfano e il nuovo marker di chiusura viene sostituito~~ — **risolto** (Task 2). — `HostsFileManager.swift` (`replaceBlock`) · `hosts-file-sync` (non scritto come scenario)
7. ~~**Onboarding: commenti in prosa che iniziano con un IP.** Un commento come `# 10.0.0.1 is my router` diventa i record disabilitati `is`, `my`, `router` e poi viene rimosso dal prune.~~ — **risolto** (Task 3). — `HostsFileParser.swift` · `first-run-onboarding` (non scritto come scenario)

## Scritture mancanti o sbagliate

8. ~~**Rinomina profilo non riscrive `/etc/hosts`.** Un profilo attivo rinominato tiene `# --- vecchio nome ---` nel blocco fino alla prossima scrittura~~ — **risolto** (Task 2). — `Views/Sidebar/SidebarView.swift` (`commit()`) · `profile-management`
9. ~~**Import JSON in Sostituisci non riscrive `/etc/hosts`.**~~ — **risolto** (Task 1). I profili attivi eliminati restano nel blocco fino alla prossima modifica. — `ProfileStore.swift` (`applyImport`), chiamanti `Views/Settings/SettingsView.swift`, `Views/Onboarding/FirstRunOnboardingSheet.swift` · `import-export`
10. ~~**"Pulisci /etc/hosts" con helper mancante.** Dopo l'installazione il foglio chiama la scrittura normale: il blocco viene scritto vuoto invece di essere rimosso~~ — **risolto** (Task 2). — `ProfileStore.resetManagedBlock`, `Views/Onboarding/HelperOnboardingSheet.swift` · `hosts-file-sync`, `privileged-helper`
11. ~~**Dopo "Pulisci", il blocco vuoto ricompare** alla prossima modifica o alla prossima apertura della finestra principale~~ — **risolto** (Task 2). — `hosts-file-sync`
12. ~~**Flush all'uscita non atteso.** La scrittura pendente viene avviata ma non attesa: può non arrivare su disco prima della chiusura~~ — **risolto** (Task 5). — `ContentView.swift`, `ProfileStore.swift` · `hosts-file-sync`
13. ~~**Modifica esterna entro 2 s da una scrittura propria ignorata** (soppressione dell'eco basata sull'mtime)~~ — **risolto** (Task 5). — `Helpers/HostsFileWatcher.swift`, `ProfileStore.swift` · `hosts-file-sync`

## Componente di sistema (helper)

14. ~~**Rifiuto del chiamante invisibile all'app.** `unauthorizedCaller` / `manifestMissing` / `manifestInvalid` restano nel log di sistema: l'app riceve un errore XPC generico.~~ — **risolto** (Task 4). — `Helper/HelperListenerDelegate.swift` · `privileged-helper`
15. ~~**Aggiornare l'app non aggiorna l'helper.** Con una nuova chiave di autorizzazione ogni scrittura fallisce finché l'utente non fa Disinstalla → Installa; nessun avviso guida l'utente.~~ — **risolto** (Task 4). — `Helpers/HelperInstaller.swift` · `privileged-helper`
16. ~~**Prompt d'installazione basato solo sulla presenza dei file.** File presenti ma servizio non registrato → nessun prompt, la scrittura fallisce con l'alert generico.~~ — **risolto** (Task 4). — `HelperInstaller.refreshStatus` · `privileged-helper`
17. ~~**Risorsa mancante nel bundle non porta lo stato a Errore.** `bundleResourceMissing` è lanciato fuori dal `do/catch`.~~ — **risolto** (Task 4). — `HelperInstaller.swift` (~93-98) · `privileged-helper`
18. ~~**Testo personalizzato della richiesta di amministratore mai mostrato.** `runPrivileged(script:prompt:)` ignora `prompt` (niente `with prompt`): le chiavi `helper.install.prompt` / `helper.uninstall.prompt` sono morte.~~ — **risolto** (Task 4). — `HelperInstaller.swift` (~157-159)
19. ~~**Client XPC senza timeout.** Se l'helper non risponde, `isWritingHosts` resta `true` e lo spinner non si ferma.~~ — **risolto** (Task 4). — `Helpers/HostsXPCClient.swift`
20. ~~**Install/disinstalla sincroni sul main actor** (da verificare): spinner e stati disabilitati potrebbero non comparire mai.~~ — **risolto** (Task 4). — `HelperInstaller.swift`, `Views/Settings/HelperSettingsSection.swift`
21. ~~**Permessi di `/etc/hosts` dopo la scrittura** (da verificare): `replaceItemAt` con opzioni di default conserva i metadati dell'originale, quindi il risultato è `0644 root:wheel` solo se l'originale lo era~~ — **risolto** (Task 2). — `Helper/HelperService.swift`

## Lingua e testi

22. ~~**La lingua scelta nell'app non vale per i testi costruiti nel codice.** `String(localized:)` / `NSLocalizedString` seguono la lingua di macOS: suffisso "(copy)", errori di validazione e import, titoli degli alert di avvio al login, titolo di conferma eliminazione profilo, tooltip di sola lettura e della menu bar. Il selettore imposta solo `.environment(\.locale)`.~~ — **risolto** (Task 6). — `Stores/AppSettings.swift`, `App/HostFlowApp.swift`, `ProfileStore.swift`, `SidebarView.swift`, `SettingsView.swift` · `app-settings`
23. ~~**Errori fuori dal catalogo.** `HostsFileError` hardcoded in italiano; `HostFlowClientError` e `HelperError` in inglese (e `HelperError` dice ancora "CDHash manifest"); le chiavi `error.helper.*` del catalogo non sono usate.~~ — **risolto** (Task 6). — `Helpers/HostsFileManager.swift` (16-18), `Helpers/HostsXPCClient.swift`, `Helper/HelperError.swift`
24. ~~**"1 profiles"**~~ — **risolto** (Task 1). La chiave `import.json.count` non ha forma plurale. — `Resources/Localizable.xcstrings` · `import-export`
25. ~~**Voci non tradotte**: `127.0.0.1` ed `example.local` in `Localizable.xcstrings`; "Host Flow Record" in `InfoPlist.xcstrings`.~~ — **risolto** (Task 6).
26. ~~**Descrizione di "Pulisci" falsa**: dice che i profili non vengono eliminati, ma vengono eliminati (`settings.advanced.reset.description`)~~ — **risolto** (Task 2). · `hosts-file-sync`
27. ~~**Messaggio di "Inizia da zero" falso**: promette che i record esistenti restano visibili nel profilo Default, che invece contiene solo le voci di sistema (`onboarding.first_run.start_empty.confirm.message`).~~ — **risolto** (Task 3). · `first-run-onboarding`
28. ~~**Errore sull'avvio al login dice "Could not enable…"** anche quando fallisce la disattivazione.~~ — **risolto** (Task 6). — `AppSettings.swift` (`applyLaunchAtLogin`) · `app-settings`

## Profili, record, interfaccia

29. **Rinomina con nome duplicato annullata senza messaggio.** — `SidebarView.swift` · `profile-management`
30. ~~**Nome del profilo d'onboarding non controllato**: digitando "Default" si crea un secondo profilo modificabile con quel nome.~~ — **risolto** (Task 3). — `ProfileStore.swift` (~161-167) · `first-run-onboarding`
31. **Eliminare un profilo non selezionato sposta comunque la selezione** sul vicino del profilo eliminato. — `SidebarView.swift` (`deleteProfile`) · `profile-management`
32. ~~**Anteprima d'onboarding mostra le 3 voci di sistema canoniche**, non quelle davvero presenti nel file.~~ — **risolto** (Task 3). — `Views/Onboarding/FirstRunOnboardingSheet.swift` · `first-run-onboarding`
33. **Ricerca, ordinamento e selezione potrebbero restare passando a un altro profilo** (da verificare): `ProfileDetailView` non ha `.id` per profilo. — `App/ContentView.swift`
34. ~~**Comportamento legato alla finestra principale** (da verificare): task d'avvio, watcher, flush all'uscita, foglio dell'helper e alert d'errore vivono in `ContentView`. Con la finestra chiusa (es. toggle dalla menu bar) prompt e alert compaiono solo alla riapertura, e il task d'avvio potrebbe rieseguire a ogni riapertura.~~ — **risolto** (Task 5).
35. ~~**⌘Q e ⌘, con la finestra in primo piano** (da verificare): il README dice che funzionano, ma il codice dichiara solo ⌘Q sulla voce Esci della menu bar~~ — **risolto** (Task 5): verificato che solo ⌘, non funzionava.

## Script, release, repo

36. **`Scripts/publish.sh` suggerisce `Scripts/release.sh -v patch`**, che aumenta di nuovo `MARKETING_VERSION` (il tag non corrisponde più alla draft) e non aumenta `CURRENT_PROJECT_VERSION`.
37. **Messaggio finale di `Scripts/full-release.sh`** elenca 2 job della workflow e omette `update-cask`.
38. **"CDHash" ancora nei commenti** di `Scripts/build-release.sh`, `Scripts/make-keys.sh`, `Scripts/make-sparkle-keys.sh` (lo schema attuale è l'hash della regione firmata).
39. **Hardened runtime forse perso** (da verificare): `Scripts/sign-manifest.sh` rifirma con `--force` senza `--options runtime`, mentre `project.yml` ha `ENABLE_HARDENED_RUNTIME: YES`.
40. **Commento in `.github/workflows/release.yml` (82-83)** dice che il bump del cask fa ripescare il DMG a `brew upgrade`, in contrasto con `auto_updates true`.
41. **`.gitignore` non copre `*.key`** (la chiave privata di Sparkle è esportata fuori dal repo, quindi nessuna esposizione di default).

## Trovati durante le task

43. ~~**Un profilo chiamato "Host Flow End" o "Host Flow Start" falsifica i marker.** La sua riga d'intestazione `# --- <nome> ---` coincide con un marker, e le scritture successive tagliano il blocco nel punto sbagliato: i record restano fuori e si accumulano a ogni scrittura. L'import JSON rifiuta già questi nomi (Task 1); aggiunta, rinomina, duplicazione, import da file hosts e nome del profilo d'onboarding no~~ — **risolto** (Task 2). — `Views/Sidebar/SidebarView.swift`, `Views/Sidebar/AddProfileSheet.swift`, `Views/Settings/ImportProfileSheet.swift`, `ProfileStore.swift`; il controllo da riusare è `HostsFileManager.profileNameCollidesWithMarker` · `hosts-file-sync`
44. **Un profilo già salvato con un nome che imita un marker rende illeggibili le copie di sicurezza.** `ImportJSONService.sanitize` rifiuta l'intero archivio quando un nome coincide con un marker (Task 1), e le copie di sicurezza sono esportate così come sono dall'archivio dati. Un profilo "Host Flow End" creato prima di quel controllo fa scartare al ripristino automatico ogni copia che lo contiene, perdendo anche gli altri profili, e rende non reimportabile l'export dell'utente. Stesso esito con un nome rimasto vuoto da un import precedente (rilievo lasciato aperto nella Task 1). Correzione possibile: rinominare il profilo o saltarlo contandolo, invece di rifiutare l'archivio. Non ancora assegnato a una task. — `Helpers/ImportJSONService.swift` (`sanitize`), `Helpers/ProfileBackupService.swift` · `import-export`, `profile-persistence`

45. **Scritture di `/etc/hosts` non serializzate.** Ogni scrittura legge il file e poi lo scrive via XPC in un `Task` proprio: due scritture sovrapposte (es. quella d'avvio ancora in corso e quella dell'adozione del wizard) possono far atterrare per ultima quella letta prima, rimettendo righe già tolte; la rimozione in attesa dell'onboarding risulta allora già azzerata. Stesso esito con una scrittura scaduta (timeout XPC di 10 s, Task 4): il client la dà per fallita, ma l'helper può completarla dopo una scrittura più recente e rimettere il contenuto vecchio; chiuderlo davvero richiede un numero di sequenza lato helper o la serializzazione. Non ancora assegnato a una task. — `Stores/ProfileStore.swift` (`startWrite`), `Helpers/HostsFileManager.swift` · `hosts-file-sync`
46. **`disarmBrokenBlock` commenta righe scritte a mano fuori dal blocco.** Con un blocco rotto ogni riga `# --- X ---` del file, anche fuori dai marker, è trattata come intestazione di profilo e le righe attive che la seguono vengono commentate (es. `# --- Work VPN ---` seguito da `10.1.2.3 git.corp`). Correzione possibile: disarmare solo tra il primo e l'ultimo marker. Non ancora assegnato a una task. — `Helpers/HostsFileManager.swift` (`disarmBrokenBlock`) · `hosts-file-sync`
47. **Il ripristino da copia di sicurezza toglie il blocco gestito.** Le copie JSON non salvano `isActive` e l'import crea profili inattivi: dopo `restoreIfNeeded` la scrittura d'avvio non trova profili attivi e rimuove il blocco, quindi gli host gestiti smettono di risolvere finché l'utente non riattiva i profili. Non ancora assegnato a una task. — `Helpers/ProfileBackupService.swift`, `Stores/ProfileStore.swift` (`applyImport`, `applyOnLaunch`) · `profile-persistence`
48. **Nomi di profilo con a capo o caratteri di controllo accettati fuori dall'import JSON** (da verificare). Rinomina, aggiunta, import da file hosts e nome del profilo d'onboarding tolgono solo gli spazi e confrontano il nome con i marker, mentre `ImportJSONService` rifiuta anche a capo e caratteri di controllo: un nome incollato con un a capo seguito da `# --- Host Flow End ---` scriverebbe un marker nel blocco e farebbe fallire le scritture successive. Trovato dalla code review della Task 5. Non ancora assegnato a una task. — `Views/Sidebar/SidebarView.swift`, `Views/Sidebar/AddProfileSheet.swift`, `Views/Settings/ImportProfileSheet.swift`, `Views/Onboarding/FirstRunPreviewView.swift`, `HostsFileManager.profileNameCollidesWithMarker` · `hosts-file-sync`
49. **Percorsi del bundle tra doppi apici nello script d'installazione eseguito come root.** `HelperInstaller` scrive i percorsi dell'helper e del plist del bundle dentro lo script shell (`cp "<percorso>" …`): un nome di cartella con `"`, `$` o backtick nel percorso dell'app rompe l'installazione o esegue il comando che contiene, come root (serve comunque la password di amministratore). Correzione possibile: passare i percorsi come parametri posizionali (`sh -c '…' _ "$path"`) o tra apici singoli con escape. Trovato dalla code review della Task 6, preesistente. Non ancora assegnato a una task. — `Helpers/HelperInstaller.swift` (script di install/update) · `privileged-helper`

## Codice morto

42. Mai usati: `ProfileStore.toggleProfile`, `ProfileStore.canEdit`, `HostFlowClientError.helperNotInstalled`, `HelperInstallerError.authorizationFailed` (e la chiave `error.installer.authorization_failed`), `HostsFileWatcher.stop`, il callback `onBeginEdit` della riga di sidebar; `import ServiceManagement` inutilizzato in `Helpers/HelperInstaller.swift`.
