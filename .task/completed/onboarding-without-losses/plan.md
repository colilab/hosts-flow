# Plan: Onboarding di primo avvio senza perdite

Date: 2026-12-12
Type: bugfix

## Original prompt

> Task 3 di .task/defects.md

## Summary

La Task 3 di `.task/defects.md` raccoglie i difetti 3, 4, 5, 7, 27, 30 e 32 del wizard di primo avvio. Oggi, dopo l'adozione, la rimozione rilegge /etc/hosts e cancella ogni riga fuori dal blocco che inizia con un IP valido: si perdono le righe con hostname non validi (3) e quelle aggiunte a wizard aperto (4). Un commento in prosa che inizia con un IP diventa record disattivati e viene cancellato (7). Se all'adozione il componente di sistema manca, o la scrittura fallisce e si usa Riprova, l'onboarding è già completato e le scritture successive lasciano i record due volte in /etc/hosts (5). Il messaggio di "Start from scratch" promette record visibili nel Default che non ci sono (27), il nome del profilo adottato può duplicare "Default" (30) e l'anteprima mostra le tre voci di sistema canoniche invece di quelle del file (32). Con questa task la rimozione toglie solo le coppie IP/hostname adottate, resta in sospeso in modo persistente finché una scrittura non riesce, un commento conta come record solo se tutte le sue parole dopo l'IP sono hostname con un punto o di sistema, il messaggio dice il vero, il nome viene confrontato con i profili esistenti e l'anteprima mostra le voci di sistema davvero presenti.

## Capability: first-run-onboarding

### Requirement: When the wizard is offered

Change: modified

Ogni volta che la finestra principale si apre, Host Flow DEVE mostrare il wizard di primo avvio come foglio sopra di essa solo quando valgono tutte queste condizioni: il wizard non è mai stato completato (il default utente `hostflow.onboarding.firstRun.completed` non è impostato), non esiste nessun profilo oltre al Default in sola lettura, e la parte di /etc/hosts fuori dal blocco gestito contiene almeno un record personalizzato. Un record personalizzato è una coppia IP e hostname, presa da una riga attiva o commentata, che supera la stessa validazione della modifica dei record e che non è una delle voci di sistema del profilo Default (capability profile-management); una riga con più hostname dà un record per ogni hostname valido. Una riga commentata DEVE dare record solo quando ogni parola dopo l'IP, fino a un eventuale secondo `#`, è un hostname valido che contiene almeno un punto oppure è `localhost` o `broadcasthost`; altrimenti è un commento e NON DEVE dare record. I record dentro il blocco gestito NON DEVONO contare, e quando /etc/hosts non si può leggere o i suoi marker sono malformati il wizard NON DEVE comparire. Uscire da Host Flow senza scegliere DEVE lasciare il wizard in sospeso; una volta completato, il wizard NON DEVE più comparire, qualunque cosa accada poi ai profili o al file.

#### Scenario: Prima installazione con un record personalizzato

- **DATO** Host Flow non ha mai completato il wizard e ha solo il profilo Default
- **E** /etc/hosts contiene `10.0.0.5 api.local` fuori dal blocco gestito
- **QUANDO** si apre la finestra principale
- **ALLORA** il wizard compare sul passo di benvenuto

#### Scenario: Solo voci di sistema fuori dal blocco

- **DATO** Host Flow non ha mai completato il wizard e ha solo il profilo Default
- **E** fuori dal blocco gestito /etc/hosts contiene solo voci di sistema, commenti e righe vuote
- **QUANDO** si apre la finestra principale
- **ALLORA** nessun wizard compare

#### Scenario: Record personalizzati solo dentro il blocco

- **DATO** Host Flow non ha mai completato il wizard e ha solo il profilo Default
- **E** `10.0.0.5 api.local` compare solo dentro il blocco gestito
- **QUANDO** si apre la finestra principale
- **ALLORA** nessun wizard compare

#### Scenario: Un record commentato conta

- **DATO** Host Flow non ha mai completato il wizard e ha solo il profilo Default
- **E** l'unica riga non di sistema fuori dal blocco gestito è `# 10.0.0.5 api.local`
- **QUANDO** si apre la finestra principale
- **ALLORA** il wizard compare e conta 1 record

#### Scenario: Un commento in prosa non conta

- **DATO** Host Flow non ha mai completato il wizard e ha solo il profilo Default
- **E** l'unica riga non di sistema fuori dal blocco gestito è `# 10.0.0.1 is my router`
- **QUANDO** si apre la finestra principale
- **ALLORA** nessun wizard compare

#### Scenario: Un hostname non valido non conta

- **DATO** Host Flow non ha mai completato il wizard e ha solo il profilo Default
- **E** l'unica riga non di sistema fuori dal blocco gestito è `10.0.0.7 my_service.local`
- **QUANDO** si apre la finestra principale
- **ALLORA** nessun wizard compare

#### Scenario: Esiste già un profilo utente

- **DATO** Host Flow non ha mai completato il wizard
- **E** esiste un profilo oltre a Default
- **E** /etc/hosts contiene `10.0.0.5 api.local` fuori dal blocco gestito
- **QUANDO** si apre la finestra principale
- **ALLORA** nessun wizard compare

#### Scenario: Marker malformati

- **DATO** Host Flow non ha mai completato il wizard e ha solo il profilo Default
- **E** /etc/hosts contiene `10.0.0.5 api.local` e il marker di apertura del blocco gestito senza quello di chiusura
- **QUANDO** si apre la finestra principale
- **ALLORA** nessun wizard compare

#### Scenario: Uscita senza scegliere

- **DATO** il wizard è aperto su un passo qualsiasi
- **QUANDO** l'utente esce da Host Flow e lo riapre
- **ALLORA** il wizard ricompare sul passo di benvenuto quando si apre la finestra principale

#### Scenario: Un wizard completato non torna

- **DATO** il wizard è stato completato
- **E** in seguito tutti i profili utente sono stati eliminati
- **E** /etc/hosts contiene `10.0.0.5 api.local` fuori dal blocco gestito
- **QUANDO** si apre la finestra principale
- **ALLORA** nessun wizard compare

### Requirement: Start from scratch

Change: modified

"Start from scratch" DEVE chiedere conferma con il titolo "Start from scratch?", il messaggio "Your /etc/hosts file will not be modified. The existing records stay in the file and keep working, but they won't appear in any Host Flow profile; you can rebuild your setup from scratch." e i pulsanti "Cancel" e "Start empty". "Start empty" DEVE completare il wizard e chiuderlo senza cambiare /etc/hosts né i profili; "Cancel" DEVE lasciare il wizard aperto sul passo di benvenuto. Le righe personalizzate DEVONO restare fuori dal blocco gestito, dove le scritture normali le conservano: continuano a valere e non compaiono in nessun profilo, come dice il messaggio.

#### Scenario: Start empty confermato

- **DATO** il wizard è sul passo di benvenuto
- **QUANDO** l'utente sceglie "Start from scratch" e conferma con "Start empty"
- **ALLORA** il wizard si chiude ed è completato
- **E** /etc/hosts non cambia e Default è l'unico profilo

#### Scenario: Start from scratch annullato

- **DATO** il wizard è sul passo di benvenuto
- **QUANDO** l'utente sceglie "Start from scratch" e poi "Cancel"
- **ALLORA** il wizard resta sul passo di benvenuto e non è completato

#### Scenario: Il messaggio descrive cosa succede ai record

- **DATO** /etc/hosts contiene `10.0.0.5 api.local` fuori dal blocco gestito
- **QUANDO** l'utente sceglie "Start from scratch"
- **ALLORA** la conferma dice che i record esistenti restano nel file e continuano a funzionare ma non compaiono in nessun profilo di Host Flow
- **E** dopo "Start empty" il profilo Default elenca solo le voci di sistema e `10.0.0.5 api.local` resta in /etc/hosts fuori dal blocco gestito

### Requirement: Preview step

Change: modified

"Continue" sul passo di benvenuto DEVE aprire l'anteprima con il campo "Profile name" impostato a "Imported", i record personalizzati in ordine di file, quelli commentati nel file attenuati con l'etichetta "disabled", e un elenco chiuso "System records (Default)". Il "Continue" dell'anteprima DEVE essere disabilitato finché il nome è vuoto o fatto solo di spazi. "Back" DEVE tornare al passo di benvenuto, e riaprire l'anteprima DEVE riportare il nome a "Imported". L'elenco "System records (Default)" DEVE mostrare le voci di sistema trovate fuori dal blocco gestito quando il wizard si è aperto, in ordine di file, con quelle commentate attenuate e con l'etichetta "disabled"; quando non ce n'è nessuna DEVE mostrare "No system records in /etc/hosts.".

#### Scenario: Contenuto dell'anteprima

- **DATO** fuori dal blocco gestito /etc/hosts contiene `10.0.0.5 api.local` e `# 10.0.0.6 old.local`
- **QUANDO** l'utente sceglie "Continue" sul passo di benvenuto
- **ALLORA** il campo del nome contiene "Imported"
- **E** l'elenco mostra `10.0.0.5 api.local` e `10.0.0.6 old.local`, il secondo attenuato e con l'etichetta "disabled"

#### Scenario: Nome vuoto

- **DATO** il wizard è sul passo di anteprima
- **QUANDO** l'utente svuota il campo del nome o ci lascia solo spazi
- **ALLORA** "Continue" è disabilitato

#### Scenario: Back reimposta il nome

- **DATO** l'utente ha scritto "Work" nel campo del nome dell'anteprima
- **QUANDO** l'utente sceglie "Back" e poi "Continue" sul passo di benvenuto
- **ALLORA** il campo del nome contiene di nuovo "Imported"

#### Scenario: Elenco di sistema preso dal file

- **DATO** fuori dal blocco gestito /etc/hosts contiene `127.0.0.1 localhost` e `# ::1 localhost` e nessuna riga `broadcasthost`
- **QUANDO** l'utente apre "System records (Default)" nell'anteprima
- **ALLORA** l'elenco mostra `127.0.0.1 localhost` e `::1 localhost`, il secondo attenuato e con l'etichetta "disabled"
- **E** `255.255.255.255 broadcasthost` non compare

#### Scenario: Nessuna voce di sistema nel file

- **DATO** fuori dal blocco gestito /etc/hosts non contiene nessuna voce di sistema
- **QUANDO** l'utente apre "System records (Default)" nell'anteprima
- **ALLORA** il gruppo mostra "No system records in /etc/hosts."

### Requirement: Adopting the custom records

Change: modified

"Continue" sull'anteprima DEVE creare un nuovo profilo, attivo e posto dopo Default, con il nome del campo senza spazi iniziali e finali e con un record per ogni record personalizzato dell'anteprima, con il suo IP, hostname e stato attivo; il profilo Default DEVE tenere solo le voci di sistema. Il wizard DEVE poi essere segnato completato, chiudersi e scrivere subito /etc/hosts, togliendo i record adottati da fuori dal blocco gestito. Il nome NON DEVE coincidere, senza distinguere maiuscole e minuscole, con quello di un profilo esistente, Default compreso: con un nome già usato il campo DEVE mostrare sotto di sé "A profile with this name already exists." e "Continue" DEVE restare disabilitato.

#### Scenario: Profilo creato dai record personalizzati

- **DATO** l'anteprima elenca `10.0.0.5 api.local` e `10.0.0.6 old.local` con l'etichetta "disabled"
- **E** il componente di sistema è installato
- **QUANDO** l'utente scrive "  Work  " come nome e sceglie "Continue"
- **ALLORA** il wizard si chiude ed è completato
- **E** un profilo attivo "Work" segue Default, con `10.0.0.5 api.local` attivo e `10.0.0.6 old.local` disattivato

#### Scenario: Nome uguale al profilo Default

- **DATO** il wizard è sul passo di anteprima
- **QUANDO** l'utente scrive "default" come nome
- **ALLORA** sotto il campo compare "A profile with this name already exists."
- **E** "Continue" è disabilitato

### Requirement: Removing custom lines from outside the block

Change: modified

La scrittura che segue l'adozione DEVE riscrivere il blocco gestito dai profili attivi e, fuori dal blocco, DEVE togliere solo i record adottati. Da ogni riga che dà record secondo la regola del wizard DEVONO sparire gli hostname che, con l'IP della riga e il suo stato attivo o commentato, corrispondono a un record adottato. Una riga che resta senza hostname DEVE essere tolta; una riga a cui restano hostname DEVE conservarli nel loro ordine, insieme al segno di commento e al commento finale. Gli hostname non adottati, perché non validi, di sistema o comparsi nel file dopo l'apertura del wizard, NON DEVONO essere tolti, e i commenti, le righe vuote, le righe che non danno record e le righe dentro il blocco NON DEVONO essere toccati.

#### Scenario: Le righe personalizzate passano nel blocco

- **DATO** fuori dal blocco gestito /etc/hosts contiene una riga di commento, `127.0.0.1 localhost`, una riga vuota, `10.0.0.5 api.local` e `# 10.0.0.6 old.local`
- **E** il componente di sistema è installato
- **QUANDO** l'utente adotta i record come profilo "Imported"
- **ALLORA** `10.0.0.5 api.local` e `# 10.0.0.6 old.local` non compaiono più fuori dal blocco gestito
- **E** la riga di commento, `127.0.0.1 localhost` e la riga vuota restano dov'erano
- **E** il blocco gestito contiene il profilo "Imported" con `10.0.0.5 api.local` e `# 10.0.0.6 old.local`

#### Scenario: Una riga mista conserva l'hostname di sistema

- **DATO** fuori dal blocco gestito /etc/hosts contiene `127.0.0.1 localhost myapp.local # dev`
- **E** il componente di sistema è installato
- **QUANDO** l'utente adotta i record
- **ALLORA** la riga diventa `127.0.0.1 localhost # dev`
- **E** `127.0.0.1 myapp.local` è nel nuovo profilo e nel blocco gestito

#### Scenario: Una riga con hostname non valido resta nel file

- **DATO** fuori dal blocco gestito /etc/hosts contiene `10.0.0.5 api.local` e `10.0.0.7 my_service.local`
- **E** il componente di sistema è installato
- **QUANDO** l'utente adotta i record
- **ALLORA** il nuovo profilo contiene solo `10.0.0.5 api.local`
- **E** la riga `10.0.0.7 my_service.local` resta in /etc/hosts fuori dal blocco gestito

#### Scenario: Una riga mista conserva l'hostname non valido

- **DATO** fuori dal blocco gestito /etc/hosts contiene `10.0.0.5 api.local my_service.local`
- **E** il componente di sistema è installato
- **QUANDO** l'utente adotta i record
- **ALLORA** la riga diventa `10.0.0.5 my_service.local`
- **E** `10.0.0.5 api.local` è nel nuovo profilo e nel blocco gestito

#### Scenario: Una riga aggiunta a wizard aperto resta nel file

- **DATO** il wizard si è aperto quando /etc/hosts conteneva `10.0.0.5 api.local` fuori dal blocco gestito
- **E** `10.0.0.8 late.local` è stata aggiunta fuori dal blocco mentre il wizard era aperto
- **E** il componente di sistema è installato
- **QUANDO** l'utente adotta i record
- **ALLORA** il nuovo profilo contiene solo `10.0.0.5 api.local`
- **E** la riga `10.0.0.8 late.local` resta in /etc/hosts fuori dal blocco gestito

#### Scenario: Un commento in prosa resta nel file

- **DATO** fuori dal blocco gestito /etc/hosts contiene `10.0.0.5 api.local` e `# 10.0.0.1 is my router`
- **E** il componente di sistema è installato
- **QUANDO** l'utente adotta i record
- **ALLORA** il nuovo profilo contiene solo `10.0.0.5 api.local`
- **E** la riga `# 10.0.0.1 is my router` resta in /etc/hosts così com'era

### Requirement: Adoption when the write does not go through

Change: modified

Il nuovo profilo DEVE essere creato e il wizard segnato completato prima del tentativo di scrittura, e i record adottati DEVONO restare in attesa di rimozione, anche attraverso una chiusura di Host Flow, finché una scrittura di /etc/hosts non va a buon fine. Quando all'adozione il componente di sistema manca, Host Flow DEVE chiedere di installarlo (capability privileged-helper) e NON DEVE toccare /etc/hosts. La prima scrittura riuscita dopo l'adozione, che sia quella che segue l'installazione, quella di Retry nell'alert di errore, quella all'apertura della finestra principale o quella dopo una modifica, DEVE togliere i record in attesa come la scrittura che segue l'adozione; le scritture successive sono scritture normali. "Clean /etc/hosts" DEVE scartare la rimozione in attesa, perché elimina i profili che contengono i record adottati, che così restano nel file fuori dal blocco.

#### Scenario: Componente di sistema mancante all'adozione

- **DATO** il componente di sistema non è installato
- **E** /etc/hosts contiene `10.0.0.5 api.local` fuori dal blocco gestito
- **QUANDO** l'utente sceglie "Continue" sull'anteprima
- **ALLORA** il wizard si chiude ed è completato, con il nuovo profilo creato
- **E** Host Flow chiede di installare il componente di sistema
- **E** /etc/hosts non cambia

#### Scenario: Rimozione dopo l'installazione del componente

- **DATO** i record sono stati adottati mentre il componente di sistema mancava
- **E** /etc/hosts contiene `10.0.0.5 api.local` fuori dal blocco gestito
- **QUANDO** l'utente installa il componente di sistema dalla richiesta
- **ALLORA** `10.0.0.5 api.local` non compare più fuori dal blocco gestito
- **E** il blocco gestito contiene `10.0.0.5 api.local` sotto il nuovo profilo

#### Scenario: Rimozione dopo Retry

- **DATO** la scrittura che ha seguito l'adozione è fallita e l'alert di errore di scrittura è visibile
- **E** /etc/hosts contiene `10.0.0.5 api.local` fuori dal blocco gestito
- **QUANDO** l'utente sceglie Retry e la scrittura riesce
- **ALLORA** `10.0.0.5 api.local` non compare più fuori dal blocco gestito
- **E** il blocco gestito contiene `10.0.0.5 api.local` sotto il nuovo profilo

#### Scenario: Rimozione in attesa dopo un riavvio

- **DATO** i record sono stati adottati mentre il componente di sistema mancava e la richiesta di installazione è stata annullata
- **E** l'utente è uscito da Host Flow e ha installato il componente di sistema dalle Impostazioni in un'altra sessione senza che nessuna scrittura riuscisse
- **QUANDO** si apre la finestra principale e la scrittura d'apertura riesce
- **ALLORA** `10.0.0.5 api.local` non compare più fuori dal blocco gestito
- **E** il blocco gestito contiene `10.0.0.5 api.local` sotto il nuovo profilo

#### Scenario: Clean scarta la rimozione in attesa

- **DATO** i record sono stati adottati mentre il componente di sistema mancava e la richiesta di installazione è stata annullata
- **QUANDO** l'utente sceglie "Clean /etc/hosts" e installa il componente di sistema dalla richiesta
- **ALLORA** `10.0.0.5 api.local` resta in /etc/hosts fuori dal blocco gestito
- **E** /etc/hosts non contiene il blocco gestito

## Design

- **Rimozione delle sole coppie adottate (difetti 3, 4, 7).** `pruneUnmanagedKeepingSystem(profiles:)` e `pruneAndWrite` spariscono. `HostsFileManager.write(profiles:)` riceve un parametro opzionale con i record adottati (`Set<ParsedHostRecord>`) e, se presente, prima di sostituire il blocco applica una trasformazione pura `static func removingAdopted(_ content: String, adopted:) -> String` (statica e interna, così si può provare da sola). Per ogni riga fuori dal blocco che il parser d'onboarding considera un record (stessa regola dei commenti), toglie gli hostname la cui terna (IP, hostname, `isEnabled = !commentata`) è in `adopted`; riga senza hostname → tolta, altrimenti ricostruita con `# ` se commentata, IP, hostname rimasti e commento finale. Ogni altra riga resta byte per byte. Motivo: scelto nel grilling; non serve più rileggere il file per decidere cosa adottare, e niente che l'utente non abbia visto in anteprima viene cancellato.
- **Regola dei commenti in prosa solo per l'onboarding (difetto 7).** `ParsedHostRecord` diventa `Hashable, Codable`. `HostsFileParser.parse` riceve un'opzione (es. `strictComments: Bool = false`): con `true` una riga commentata dà record solo se ogni parola dopo l'IP (prima di un altro `#`) è un hostname valido con almeno un punto, o `localhost`/`broadcasthost`. `parseSystemHostsClassified` (usato da onboarding) passa `true`; seed, watcher del Default e import da file hosts (`ImportService`) restano invariati. Motivo: scelto nel grilling; l'import da file hosts ha già un'anteprima e resta fuori scope.
- **Rimozione in sospeso persistente (difetto 5).** `ProfileStore` salva i record adottati come JSON in `UserDefaults` sotto `hostflow.onboarding.firstRun.pendingRemoval`. `completeOnboardingImporting` crea il profilo, segna completato, salva la rimozione in sospeso e chiama `writeHosts(context:)` (percorso normale: prompt d'installazione se il componente manca). `writeHostsImmediate` e `applyOnLaunch` passano la rimozione in sospeso a `HostsFileManager.write` e la azzerano solo dopo una scrittura riuscita; `resetManagedBlock` la azzera subito. Motivo: scelto nel grilling; sopravvive alla chiusura dell'app e copre installazione, Retry, avvio e qualunque modifica senza percorsi speciali.
- **Anteprima con le voci di sistema reali (difetto 32).** `discoverOnboardingCustoms` diventa `discoverOnboardingHosts() -> ClassifiedHosts?` (nil se il file non si legge o è malformato); `ContentView` tiene `ClassifiedHosts?` e lo passa al foglio, che usa `.custom` per benvenuto/anteprima/adozione e `.system` per l'elenco di sistema, attenuato come i custom. Con elenco vuoto compare la nuova chiave `onboarding.first_run.preview.system.empty`. `SystemHostEntries.canonicalEntries` resta senza chiamanti e viene tolto.
- **Nome univoco (difetto 30).** Il foglio legge i nomi dei profili con `@Query` e li passa a `FirstRunPreviewView`, che come `AddProfileSheet` confronta il nome ripulito in minuscolo e mostra `profile.add.error.duplicate` (chiave esistente) prima del controllo `profile.name.error.reserved`; "Continue" disabilitato con un errore.
- **Messaggio vero (difetto 27).** Si cambia solo il testo `onboarding.first_run.start_empty.confirm.message` (en/it), con i testi approvati nel grilling.
- **Verifica.** Il repo non ha test: gli scenari sul file (riconoscimento, rimozione, righe miste, prosa, righe tardive, hostname non validi) si provano con un harness Swift usa e getta nello scratchpad che compila `HostsFileParser`, `HostValidator`, `SystemHostEntries` e la trasformazione `removingAdopted` su stringhe di esempio; gli scenari di interfaccia e di scrittura reale si provano lanciando la build Debug con /etc/hosts preparato, previo consenso dell'utente a modificare /etc/hosts, altrimenti si segnalano come verificati per lettura del codice.

## Steps

1. [x] Rendi `ParsedHostRecord` `Hashable, Codable` e aggiungi a `parse` la regola dei commenti in prosa, attiva solo per `parseSystemHostsClassified` — `HostFlow/Helpers/HostsFileParser.swift`
2. [x] Sostituisci `pruneUnmanagedKeepingSystem`/`pruneUnmanaged`/`sanitizeUnmanagedLine` con il parametro `adopted` di `write(profiles:)` e la trasformazione statica `removingAdopted` — `HostFlow/Helpers/HostsFileManager.swift`
3. [x] Aggiungi la rimozione in sospeso persistente, usala in `writeHostsImmediate` e `applyOnLaunch`, azzerala dopo una scrittura riuscita e in `resetManagedBlock`, togli `pruneAndWrite` e fai restituire `ClassifiedHosts?` alla scoperta d'onboarding — `HostFlow/Stores/ProfileStore.swift`
4. [x] Passa `ClassifiedHosts` al foglio di primo avvio — `HostFlow/App/ContentView.swift`
5. [x] Usa `.custom`/`.system` nel foglio, passa i nomi dei profili esistenti all'anteprima — `HostFlow/Views/Onboarding/FirstRunOnboardingSheet.swift`
6. [x] Aggiungi il controllo del nome duplicato e l'elenco di sistema reale con stato vuoto e voci commentate attenuate — `HostFlow/Views/Onboarding/FirstRunPreviewView.swift`
7. [x] Togli `canonicalEntries` rimasto senza chiamanti — `HostFlow/Helpers/SystemHostEntries.swift`
8. [x] Aggiorna `onboarding.first_run.start_empty.confirm.message` e aggiungi `onboarding.first_run.preview.system.empty` con en e it — `HostFlow/Resources/Localizable.xcstrings`
9. [x] Segna la Task 3 come risolta e barra i difetti 3, 4, 5, 7, 27, 30, 32 — `.task/defects.md`

## i18n keys

- `onboarding.first_run.preview.system.empty` — nuova: en "No system records in /etc/hosts.", it "Nessun record di sistema in /etc/hosts."
- `onboarding.first_run.start_empty.confirm.message` — testo corretto: en "Your /etc/hosts file will not be modified. The existing records stay in the file and keep working, but they won't appear in any Host Flow profile; you can rebuild your setup from scratch.", it "Il tuo /etc/hosts non verrà modificato. I record esistenti restano nel file e continuano a funzionare, ma non compariranno in nessun profilo di Host Flow; potrai ricostruire la tua configurazione da zero."

## Out of scope

- La regola dei commenti in prosa per l'import da file hosts in Impostazioni (capability import-export).
- Un avviso in anteprima sulle righe che non verranno importate.
- Il difetto 44 (copie di sicurezza con nomi che imitano un marker), non assegnato a questa task.

---

Completed: 2026-12-12
Resolution: rimozione dei soli record adottati, in sospeso persistente fino alla prima scrittura riuscita; regola rigida per i commenti nel wizard; messaggio, nome univoco e voci di sistema reali in anteprima; marker ripetuti trattati come malformati.
