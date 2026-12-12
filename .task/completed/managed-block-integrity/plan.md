# Plan: Integrità del blocco gestito di /etc/hosts

Date: 2026-12-12
Type: bugfix

## Original prompt

> Task 2 di .task/defects.md

## Summary

La Task 2 di `.task/defects.md` raccoglie i difetti 1, 6, 8, 10, 11, 21, 26 e 43, tutti sull'integrità del blocco gestito di `/etc/hosts`. Con i marker in ordine inverso Host Flow va in crash a ogni scrittura (difetto 1). Con il solo marker di apertura la scrittura successiva cancella le righe dell'utente (difetto 6). Rinominare un profilo attivo non riscrive il blocco (difetto 8). "Pulisci /etc/hosts" senza componente scrive un blocco vuoto invece di toglierlo, e dopo "Pulisci" il blocco vuoto ricompare alla prima scrittura (difetti 10 e 11). Il file scritto dal componente prende i permessi dell'originale invece di 0644 root:wheel (difetto 21). La descrizione di "Pulisci" dice che i profili restano, ma vengono eliminati (difetto 26). Un profilo chiamato "Host Flow End" o "Host Flow Start" falsifica i marker (difetto 43). Con questa task una scrittura riconosce un blocco solo se c'è una coppia valida di marker. Con qualsiasi altra combinazione toglie le righe-marker fuori posto senza perdere altre righe e accoda un blocco nuovo. Senza profili utente attivi toglie il blocco invece di scriverlo vuoto. La rinomina di un profilo attivo riscrive il blocco. Il componente forza 0644 root:wheel. I nomi che imitano un marker vengono rifiutati in tutti i percorsi da interfaccia. La descrizione di "Pulisci" diventa vera.

## Capability: hosts-file-sync

### Requirement: Only active user profiles reach the block

Change: modified

Il blocco DEVE contenere solo i profili attivi, nell'ordine che hanno nella sidebar, scritti uno dopo l'altro. Un profilo inattivo NON DEVE produrre nessuna riga, nemmeno commentata. Il profilo Default NON DEVE essere scritto nel blocco, perché le sue voci stanno già in /etc/hosts fuori dal blocco. Quando nessun profilo utente è attivo, una scrittura DEVE togliere il blocco da /etc/hosts invece di scriverlo vuoto: le righe dal marker di apertura a quello di chiusura spariscono insieme a una riga vuota subito prima. Una scrittura NON DEVE aggiungere un blocco quando non ce n'è uno.

#### Scenario: Più profili attivi

- **DATO** i profili attivi "Dev" e "Staging", con "Dev" sopra "Staging" nella sidebar
- **QUANDO** Host Flow scrive /etc/hosts
- **ALLORA** la sezione di "Dev" viene prima di quella di "Staging" nel blocco

#### Scenario: Profilo inattivo

- **DATO** il profilo inattivo "Prod" con tre record
- **QUANDO** Host Flow scrive /etc/hosts
- **ALLORA** né `# --- Prod ---` né i record di "Prod" compaiono nel file

#### Scenario: Profilo Default

- **DATO** il profilo Default attivo
- **QUANDO** Host Flow scrive /etc/hosts
- **ALLORA** il blocco non contiene nessuna sezione per il profilo Default

#### Scenario: Nessun profilo utente attivo

- **DATO** ogni profilo utente è inattivo
- **E** /etc/hosts contiene un blocco gestito preceduto da una riga vuota
- **QUANDO** Host Flow scrive /etc/hosts
- **ALLORA** il blocco e la riga vuota prima di esso non ci sono più
- **E** ogni altra riga di /etc/hosts resta com'era

#### Scenario: Nessun profilo attivo e nessun blocco

- **DATO** ogni profilo utente è inattivo e /etc/hosts non contiene nessun blocco gestito
- **QUANDO** Host Flow scrive /etc/hosts
- **ALLORA** /etc/hosts continua a non contenere nessun blocco gestito

### Requirement: Placement of the block in /etc/hosts

Change: modified

Un marker conta solo come riga intera identica al marker. /etc/hosts contiene un blocco valido quando ha esattamente una riga di apertura e una di chiusura, con l'apertura prima della chiusura. Una scrittura DEVE sostituire con il nuovo blocco le righe dal marker di apertura a quello di chiusura di un blocco valido. NON DEVE cambiare nessun'altra riga di /etc/hosts. Senza nessuna riga-marker, il nuovo blocco DEVE essere accodato alla fine del file dopo una riga vuota. Con qualsiasi altra combinazione di marker, la scrittura DEVE togliere ogni riga-marker e DEVE trasformare in commento ogni record attivo che segue un'intestazione di profilo `# --- <nome> ---`, fino alla prima riga vuota o riga-marker, così che i record del blocco rotto smettano di valere; ogni altra riga DEVE restare com'è. Poi DEVE accodare il nuovo blocco dopo una riga vuota, quando c'è un blocco da scrivere. Le combinazioni sono: chiusura prima dell'apertura, un marker senza l'altro, più di un'apertura o più di una chiusura. In nessuno di questi casi Host Flow DEVE terminare o eliminare righe che non sono marker.

#### Scenario: Blocco già presente

- **DATO** /etc/hosts contiene le voci di sistema, la riga personalizzata `192.168.1.10 nas.home` e un blocco gestito valido
- **QUANDO** Host Flow scrive /etc/hosts
- **ALLORA** cambiano solo le righe dal marker di apertura a quello di chiusura
- **E** le voci di sistema e `192.168.1.10 nas.home` restano dov'erano

#### Scenario: Nessun blocco

- **DATO** /etc/hosts non contiene nessuna riga-marker
- **E** almeno un profilo utente è attivo
- **QUANDO** Host Flow scrive /etc/hosts
- **ALLORA** una riga vuota e il nuovo blocco vengono accodati alla fine del file

#### Scenario: Marker non su una riga esatta

- **DATO** la riga del marker di apertura di /etc/hosts ha degli spazi in coda e la riga di chiusura è esatta
- **E** almeno un profilo utente è attivo
- **QUANDO** Host Flow scrive /etc/hosts
- **ALLORA** la riga con gli spazi resta com'è e la riga di chiusura viene tolta
- **E** un nuovo blocco viene accodato alla fine del file

#### Scenario: Marker in ordine inverso

- **DATO** in /etc/hosts il marker di chiusura compare prima di quello di apertura, con la riga `192.168.1.10 nas.home` tra i due
- **E** almeno un profilo utente è attivo
- **QUANDO** Host Flow scrive /etc/hosts
- **ALLORA** Host Flow resta in esecuzione
- **E** le due righe-marker vengono tolte, `192.168.1.10 nas.home` resta e un nuovo blocco viene accodato alla fine del file

#### Scenario: Solo il marker di apertura

- **DATO** /etc/hosts contiene il marker di apertura seguito dalla riga `192.168.1.10 nas.home` e nessun marker di chiusura
- **E** almeno un profilo utente è attivo
- **QUANDO** Host Flow scrive /etc/hosts due volte di seguito
- **ALLORA** dopo entrambe le scritture `192.168.1.10 nas.home` è ancora nel file
- **E** il file contiene un solo blocco gestito, alla fine

#### Scenario: Due blocchi

- **DATO** /etc/hosts contiene due blocchi gestiti completi
- **E** almeno un profilo utente è attivo
- **QUANDO** Host Flow scrive /etc/hosts
- **ALLORA** il file contiene un solo marker di apertura e un solo marker di chiusura, con il nuovo blocco alla fine
- **E** i record che stavano dentro i vecchi blocchi restano nel file fuori dal blocco gestito, trasformati in commenti

#### Scenario: Record di un blocco rotto disattivati

- **DATO** /etc/hosts contiene il marker di apertura, `# --- Dev ---`, `10.0.0.5 api.local`, una riga vuota e poi `192.168.1.10 nas.home`, senza marker di chiusura
- **QUANDO** Host Flow scrive /etc/hosts
- **ALLORA** la riga `10.0.0.5 api.local` diventa `# 10.0.0.5 api.local`
- **E** `192.168.1.10 nas.home` resta attiva

#### Scenario: Marker rotti senza profili attivi

- **DATO** /etc/hosts contiene solo il marker di chiusura
- **E** ogni profilo utente è inattivo
- **QUANDO** Host Flow scrive /etc/hosts
- **ALLORA** la riga del marker di chiusura viene tolta e nessun blocco viene accodato

### Requirement: Clean /etc/hosts

Change: modified

Settings → Advanced DEVE offrire "Clean /etc/hosts" con la descrizione "Deletes all Host Flow profiles and removes the managed block from /etc/hosts." e un pulsante Clean. Il pulsante DEVE essere disattivato quando /etc/hosts non contiene un blocco gestito e mentre è in corso una scrittura. Clean DEVE chiedere conferma con il messaggio "All Host Flow profiles and their records will be removed. The managed block will be removed from /etc/hosts. This action is irreversible." e i pulsanti Cancel e Remove. Remove DEVE eliminare ogni profilo utente con i suoi record, rendere attivo il profilo Default e annullare ogni scrittura in programma. DEVE poi togliere il blocco da /etc/hosts come una scrittura senza profili utente attivi. Quando il componente di sistema manca, i profili DEVONO essere eliminati comunque e DEVE comparire la richiesta d'installazione al posto della rimozione. Una volta installato il componente, la scrittura che segue DEVE togliere il blocco. Dopo Clean, nessuna scrittura DEVE rimettere il blocco in /etc/hosts finché un profilo utente non viene attivato.

#### Scenario: Pulizia confermata

- **DATO** /etc/hosts contiene un blocco gestito preceduto da una riga vuota
- **E** i profili utente "Dev" e "Staging"
- **QUANDO** l'utente sceglie Clean e poi Remove
- **ALLORA** "Dev" e "Staging" non esistono più e il profilo Default è attivo
- **E** il blocco e la riga vuota prima di esso non sono più in /etc/hosts

#### Scenario: Pulizia annullata

- **QUANDO** l'utente sceglie Clean e poi Cancel
- **ALLORA** né i profili né /etc/hosts cambiano

#### Scenario: Nessun blocco da pulire

- **DATO** /etc/hosts non contiene nessun blocco gestito
- **QUANDO** l'utente apre Settings
- **ALLORA** il pulsante Clean è disattivato

#### Scenario: Pulizia senza componente

- **DATO** il componente di sistema non è installato
- **QUANDO** l'utente conferma Clean
- **ALLORA** ogni profilo utente viene eliminato
- **E** compare la richiesta d'installazione
- **E** una volta installato il componente, il blocco e la riga vuota prima di esso spariscono da /etc/hosts

#### Scenario: Il blocco non ricompare dopo la pulizia

- **DATO** l'utente ha pulito /etc/hosts
- **QUANDO** la finestra principale si riapre o l'utente crea un profilo senza attivarlo
- **ALLORA** /etc/hosts continua a non contenere nessun blocco gestito

#### Scenario: Descrizione della sezione

- **QUANDO** l'utente apre Settings → Advanced
- **ALLORA** sotto "Clean /etc/hosts" compare "Deletes all Host Flow profiles and removes the managed block from /etc/hosts."

## Capability: privileged-helper

### Requirement: Atomic write with a single backup

Change: modified

Per ogni scrittura il componente DEVE prima copiare /etc/hosts com'è in /etc/hosts.hostflow.bak, sostituendo la copia precedente. Così esiste un solo punto di ripristino: il file com'era prima della scrittura più recente. Poi DEVE sostituire /etc/hosts con il contenuto inviato da Host Flow in un solo passo atomico, così che chi legge /etc/hosts veda il file vecchio o quello nuovo e mai uno parziale. Il file nuovo DEVE appartenere a root, gruppo wheel, con permessi 0644, qualunque fossero proprietario e permessi del file che sostituisce. Quando la scrittura fallisce, /etc/hosts DEVE restare com'era e l'errore DEVE tornare a Host Flow, che mostra l'alert d'errore di scrittura.

#### Scenario: Scrittura riuscita

- **DATO** /etc/hosts appartiene a root:wheel con permessi 0644
- **QUANDO** Host Flow scrive un contenuto nuovo
- **ALLORA** /etc/hosts.hostflow.bak contiene il contenuto precedente di /etc/hosts
- **E** /etc/hosts contiene il contenuto nuovo, di root:wheel con permessi 0644

#### Scenario: Permessi diversi sul file precedente

- **DATO** /etc/hosts ha permessi 0600
- **QUANDO** Host Flow scrive un contenuto nuovo
- **ALLORA** /etc/hosts contiene il contenuto nuovo, di root:wheel con permessi 0644

#### Scenario: Due scritture di seguito

- **DATO** Host Flow ha già scritto /etc/hosts una volta
- **QUANDO** Host Flow lo scrive di nuovo
- **ALLORA** /etc/hosts.hostflow.bak contiene il risultato della prima scrittura, non il file com'era prima che Host Flow lo scrivesse la prima volta

#### Scenario: Scrittura fallita

- **QUANDO** il componente non riesce a sostituire /etc/hosts
- **ALLORA** /etc/hosts mantiene il contenuto precedente
- **E** Host Flow mostra l'alert d'errore di scrittura con il messaggio dell'errore

## Capability: profile-management

### Requirement: Inline profile rename

Change: modified

Rename nel menu contestuale di un profilo modificabile DEVE trasformare la sua riga nella sidebar in un campo di testo con il nome attuale. Invio, o lo spostamento del focus, DEVE confermare il nome senza gli spazi iniziali e finali; Esc DEVE annullare. Un nome vuoto, o uguale al nome attuale, DEVE lasciare il profilo com'è. Un nome che differisce da quello attuale solo per maiuscole e minuscole DEVE essere accettato. Un nome uguale al nome di un altro profilo, ignorando maiuscole e minuscole, NON DEVE essere applicato: la modifica viene annullata senza messaggio. Lo stesso vale per un nome che imita un marker del blocco gestito. La rinomina di un profilo attivo DEVE riscrivere /etc/hosts con la scrittura ritardata che segue ogni modifica, così che il blocco riporti il nome nuovo. La rinomina di un profilo inattivo NON DEVE scrivere /etc/hosts.

#### Scenario: Rinomina confermata

- **DATO** un profilo "Dev"
- **QUANDO** l'utente sceglie Rename, scrive `Development` e preme Invio
- **ALLORA** la sidebar mostra "Development"

#### Scenario: Rinomina annullata con Esc

- **DATO** un profilo "Dev" in rinomina come `Development`
- **QUANDO** l'utente preme Esc
- **ALLORA** la sidebar mostra "Dev"

#### Scenario: Nome vuoto

- **DATO** un profilo "Dev" in rinomina
- **QUANDO** l'utente svuota il campo e preme Invio
- **ALLORA** la sidebar mostra "Dev"

#### Scenario: Solo maiuscole e minuscole

- **DATO** un profilo "dev"
- **QUANDO** l'utente lo rinomina `Dev`
- **ALLORA** la sidebar mostra "Dev"

#### Scenario: Nome di un altro profilo

- **DATO** i profili "Dev" e "Staging"
- **QUANDO** l'utente rinomina "Staging" in `dev` e preme Invio
- **ALLORA** la sidebar mostra "Staging"
- **E** nessun messaggio dice all'utente perché il nome è stato rifiutato

#### Scenario: Nome che imita un marker

- **DATO** un profilo "Dev"
- **QUANDO** l'utente lo rinomina `host flow end` e preme Invio
- **ALLORA** la sidebar mostra "Dev"

#### Scenario: Rinomina di un profilo attivo

- **DATO** un profilo attivo "Dev" scritto nel blocco gestito di /etc/hosts
- **QUANDO** l'utente lo rinomina `Development`
- **ALLORA** dopo la scrittura ritardata il blocco contiene `# --- Development ---` e non più `# --- Dev ---`

#### Scenario: Rinomina di un profilo inattivo

- **DATO** un profilo inattivo "Prod"
- **QUANDO** l'utente lo rinomina `Production`
- **ALLORA** /etc/hosts non viene scritto

### Requirement: Nomi che imitano un marker

Un nome di profilo NON DEVE essere accettato quando la sua riga d'intestazione nel blocco gestito, `# --- <nome> ---`, coinciderebbe con un marker del blocco ignorando maiuscole e minuscole, cioè quando il nome è "Host Flow Start" o "Host Flow End" scritto in qualsiasi modo. Il foglio "New profile", il foglio d'import da un file hosts e il campo "Profile name" del passo d'anteprima del wizard della prima esecuzione DEVONO mostrare sotto il campo "This name is reserved by Host Flow.". Con quel nome il pulsante di conferma DEVE restare disattivato. Un nome che contiene quelle parole ma non coincide con un marker DEVE essere accettato.

#### Scenario: Nuovo profilo

- **QUANDO** l'utente scrive `Host Flow End` nel foglio "New profile"
- **ALLORA** il foglio mostra "This name is reserved by Host Flow."
- **E** Create è disattivato

#### Scenario: Import da un file hosts

- **QUANDO** l'utente scrive `host flow start` come nome nel foglio d'import da un file hosts
- **ALLORA** il foglio mostra "This name is reserved by Host Flow."
- **E** Import è disattivato

#### Scenario: Wizard della prima esecuzione

- **QUANDO** l'utente scrive `Host Flow End` in "Profile name" nel passo d'anteprima del wizard
- **ALLORA** il passo mostra "This name is reserved by Host Flow."
- **E** Continue è disattivato

#### Scenario: Nome simile

- **QUANDO** l'utente scrive `Host Flow Ending` nel foglio "New profile"
- **ALLORA** nessun messaggio compare e Create è attivo

## Design

- **Coppia valida o riparazione** (risposta 1): `HostsFileManager` (`HostFlow/Helpers/HostsFileManager.swift`) raccoglie gli indici delle righe uguali a ciascun marker. Con una sola apertura e una sola chiusura, nell'ordine giusto, sostituisce l'intervallo come oggi. Senza marker accoda. In ogni altro caso toglie tutte le righe-marker e accoda. `replaceBlock` e `stripBlock` usano la stessa analisi, così che la scrittura normale, il prune dell'onboarding e "Pulisci" si comportino allo stesso modo. Le righe di un blocco rotto restano nel file fuori dal blocco; dopo la code review (strada B) i record che seguono un'intestazione `# --- <nome> ---`, fino a una riga vuota o a un marker, diventano commenti, così non restano attivi senza che Host Flow possa più toglierli. Rischio accettato: una riga scritta dall'utente subito sotto un'intestazione del genere viene commentata anche lei.
- **Niente blocco se vuoto** (risposta 2): `buildBlock` restituisce `nil` quando nessun profilo utente è attivo, e la scrittura toglie il blocco come fa "Pulisci". Questo chiude i difetti 10 e 11 senza nuovo stato: dopo "Pulisci" non resta nessun profilo utente, quindi la scrittura dopo l'installazione e quella all'apertura della finestra tolgono il blocco o non lo aggiungono. `resetManagedBlock` non cambia.
- **Permessi forzati** (risposta 3): `HelperService.performWrite` (`HostFlow/Helper/HelperService.swift`) passa `options: .usingNewMetadataOnly` a `replaceItemAt`, così il file nuovo tiene i metadati del file temporaneo, già impostati a 0644 root:wheel. Il componente si aggiorna solo reinstallandolo da Settings (requisito "An app update leaves the installed component in place"): lo dirà la voce del changelog.
- **Nomi riservati** (risposta 4): si riusa `HostsFileManager.profileNameCollidesWithMarker`. Il messaggio usa una chiave nuova, `profile.name.error.reserved`, nello stesso stile di `profile.add.error.duplicate`. La rinomina in sidebar annulla senza messaggio, come per i duplicati: i messaggi della rinomina sono nella Task 7. La duplicazione non può produrre un nome del genere, perché aggiunge sempre "(copy)". Il nome di default dell'onboarding è localizzato e non collide.
- **La rinomina riscrive** (difetto 8): `commit()` di `ProfileRowView` (`HostFlow/Views/Sidebar/SidebarView.swift`) chiama `store.scheduleWrite(context:)` dopo il salvataggio quando il profilo è attivo, come le altre modifiche.
- **Descrizione di Pulisci** (difetto 26): cambia solo il testo di `settings.advanced.reset.description` in `en` e `it`.
- **Verifica**: senza avviare l'app installata, che gestisce il vero `/etc/hosts`. Si usa un harness `swiftc` sui sorgenti veri: `HostsFileManager` legge un file di prova e il client XPC finto cattura il contenuto inviato. Il componente si prova su un file temporaneo, senza il cambio di proprietario, che richiede root. Le stringhe si leggono dal bundle Debug.

## Steps

1. [x] Analisi della coppia di marker, riparazione dei marker rotti e rimozione del blocco quando nessun profilo utente è attivo — `HostFlow/Helpers/HostsFileManager.swift`
2. [x] Il componente scrive il file nuovo con i propri metadati (0644 root:wheel) — `HostFlow/Helper/HelperService.swift`
3. [x] Rinomina: rifiutare i nomi che imitano un marker e programmare la scrittura quando il profilo è attivo — `HostFlow/Views/Sidebar/SidebarView.swift`
4. [x] Messaggio "nome riservato" con conferma disattivata nei fogli Nuovo profilo e Importa profilo e nel passo d'anteprima del wizard — `HostFlow/Views/Sidebar/AddProfileSheet.swift`, `HostFlow/Views/Settings/ImportProfileSheet.swift`, `HostFlow/Views/Onboarding/FirstRunPreviewView.swift`
5. [x] Nuova chiave `profile.name.error.reserved` e nuovo testo di `settings.advanced.reset.description`, in `en` e `it` — `HostFlow/Resources/Localizable.xcstrings`
6. [x] Aggiornare lo stato della Task 2 e dei difetti 1, 6, 8, 10, 11, 21, 26 e 43 — `.task/defects.md`

## i18n keys

- `profile.name.error.reserved` — nuova: "This name is reserved by Host Flow." / "Questo nome è riservato a Host Flow."
- `settings.advanced.reset.description` — esistente, nuovo testo: "Deletes all Host Flow profiles and removes the managed block from /etc/hosts." / "Elimina tutti i profili di Host Flow e rimuove il blocco gestito da /etc/hosts."

## Out of scope

- Profili già salvati con un nome che imita un marker: non vengono rinominati né filtrati alla scrittura, coerente con la scelta della Task 1 sui dati salvati.
- Il nome del wizard uguale a quello di un profilo esistente, e i messaggi d'errore della rinomina (Task 7).
- Gli altri difetti dell'onboarding (3, 4, 5, 7) e il flush all'uscita (12).
- Le altre task di `.task/defects.md`.

---

Completed: 2026-12-12
Resolution: Block placement trusts only a valid marker pair and disarms broken blocks (markers dropped, records commented out), the block is removed when no user profile is active, renaming an active profile rewrites it, marker-like names are rejected on the UI paths, the helper forces 0644 root:wheel, and the Clean description is true.
