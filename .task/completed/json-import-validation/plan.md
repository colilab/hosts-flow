# Plan: Import JSON sicuro e completo

Date: 2026-12-12
Type: bugfix

## Original prompt

> Task 1 di .task/defects.md

## Summary

La Task 1 di `.task/defects.md` raccoglie i difetti 2, 9 e 24 dell'import JSON. Oggi l'archivio entra così com'è: un IP non valido, o un hostname o un nome di profilo con un a capo, finiscono nel blocco gestito di `/etc/hosts` e possono aggiungervi righe a piacere o romperne i marker (difetto 2). L'import in modalità Sostituisci elimina profili attivi senza riscrivere `/etc/hosts`, che resta con le loro righe (difetto 9). Il riepilogo del foglio d'import dice "1 profiles" (difetto 24). Con questa task la lettura dell'archivio toglie gli spazi agli estremi di IP e hostname, salta i record non validi secondo le regole dell'inserimento a mano e li conta nel foglio d'import, e ripulisce i nomi dei profili dai caratteri di controllo, rifiutando l'archivio quando un nome resta vuoto. Sostituisci riscrive il blocco quando elimina almeno un profilo attivo. I conteggi del foglio e della conferma di Sostituisci usano i plurali corretti. Il primo passo è un prototipo del foglio d'import, da approvare prima del resto.

## Capability: import-export

### Requirement: Contenuto dell'archivio validato all'import

Change: renamed from Archive content taken as it is

La lettura di un archivio JSON DEVE togliere gli spazi iniziali e finali dall'IP e dall'hostname di ogni record e DEVE scartare ogni record il cui IP o hostname non supera la validazione applicata a un record aggiunto a mano ([host-records](host-records.md)). I record scartati NON DEVONO entrare in Host Flow e il foglio d'import DEVE dirne il numero. Un profilo che resta senza record DEVE essere importato comunque, vuoto. Nel nome di ogni profilo, a capo, tabulazioni e ogni altro carattere di controllo DEVONO diventare uno spazio e gli spazi iniziali e finali DEVONO essere tolti; un nome che resta vuoto, o la cui riga d'intestazione nel blocco gestito coinciderebbe, senza distinguere maiuscole e minuscole, con un marker del blocco (per esempio "Host Flow End"), DEVE far rifiutare l'archivio con il messaggio "Invalid JSON file.". I record ripetuti NON DEVONO essere rimossi e ogni record valido DEVE mantenere il suo `isEnabled`.

#### Scenario: IP non valido scartato

- **DATO** un archivio con il profilo "Dev" che contiene i record `"ip": "not-an-ip"`, `"hostname": "x.local"` e `"ip": "10.0.0.1"`, `"hostname": "ok.local"`
- **QUANDO** l'utente lo sceglie e lo importa
- **ALLORA** il foglio d'import mostra "1 profile, 1 record" e "1 invalid record will be skipped"
- **E** il profilo importato "Dev" contiene solo `10.0.0.1 ok.local`

#### Scenario: Hostname con un a capo

- **DATO** un archivio con un record il cui hostname è `"x.local\n# --- Host Flow End ---"`
- **QUANDO** l'utente lo importa e attiva il profilo
- **ALLORA** il record non viene importato
- **E** il blocco gestito di `/etc/hosts` non contiene nessuna riga in più

#### Scenario: Nome del profilo con un a capo

- **DATO** un archivio con il profilo `"Dev\n10.6.6.6 evil.local"`
- **QUANDO** l'utente lo importa
- **ALLORA** il profilo importato si chiama "Dev 10.6.6.6 evil.local"
- **E** attivandolo, la riga d'intestazione del profilo nel blocco gestito è una sola

#### Scenario: Nome del profilo vuoto

- **QUANDO** l'utente sceglie un archivio con un profilo il cui nome è `"  \n "`
- **ALLORA** l'alert "Failed to import" mostra "Invalid JSON file."

#### Scenario: Nome che imita un marker

- **QUANDO** l'utente sceglie un archivio con un profilo chiamato "Host Flow End"
- **ALLORA** l'alert "Failed to import" mostra "Invalid JSON file."

#### Scenario: Spazi agli estremi

- **DATO** un record con `"ip": " 10.0.0.1 "` e `"hostname": " api.local "`
- **QUANDO** l'utente lo importa
- **ALLORA** il record importato è `10.0.0.1 api.local`

#### Scenario: Profilo con tutti i record non validi

- **DATO** un archivio con il profilo "Broken" i cui due record hanno IP non validi
- **QUANDO** l'utente lo importa
- **ALLORA** "Broken" viene importato senza record

### Requirement: Read a JSON archive for import

Change: modified

Settings → Advanced → "Import…" → "From JSON…" DEVE far scegliere solo file JSON; il wizard della prima esecuzione offre lo stesso import ([first-run-onboarding](first-run-onboarding.md)). Un file che non si può leggere DEVE mostrare l'alert "Failed to import" con "Could not read file: <reason>"; un archivio che non si può decodificare, a cui manca una chiave, con una `version` sotto 1 o con un nome di profilo vuoto o che imita un marker del blocco gestito DEVE mostrarlo con "Invalid JSON file."; una `version` sopra quella supportata DEVE mostrarlo con "Unsupported version: <found> (max supported: 1).". Un archivio valido DEVE aprire "Import profiles from JSON" con il numero di profili e di record che verranno importati, al singolare o al plurale secondo il numero, e, solo quando dei record vengono scartati, una riga d'avviso con il loro numero; poi la scelta della modalità, Merge, selezionata per default, o Replace, ognuna con la sua descrizione, più "Cancel", che non importa nulla, e "Import". In Settings, un import completato, Merge o Replace, DEVE mostrare "Imported" per 1,5 secondi.

#### Scenario: Non è un archivio

- **QUANDO** l'utente sceglie un file JSON senza la chiave `profiles`
- **ALLORA** l'alert "Failed to import" mostra "Invalid JSON file."

#### Scenario: Versione più recente

- **QUANDO** l'utente sceglie un archivio con `"version": 2`
- **ALLORA** l'alert "Failed to import" mostra "Unsupported version: 2 (max supported: 1)."

#### Scenario: Riepilogo di un archivio valido

- **DATO** un archivio con due profili che contengono in tutto cinque record validi
- **QUANDO** l'utente lo sceglie
- **ALLORA** il foglio mostra "2 profiles, 5 records"
- **E** non mostra nessuna riga d'avviso
- **E** Merge è selezionato

#### Scenario: Un profilo e un record

- **QUANDO** l'utente sceglie un archivio con un profilo che contiene un solo record valido
- **ALLORA** il foglio mostra "1 profile, 1 record"

#### Scenario: Record scartati nel riepilogo

- **DATO** un archivio con un profilo, tre record validi e due non validi
- **QUANDO** l'utente lo sceglie
- **ALLORA** il foglio mostra "1 profile, 3 records" e la riga d'avviso "2 invalid records will be skipped"

### Requirement: Replace with a JSON archive

Change: modified

Scegliere Replace e "Import" DEVE chiedere "Replace all user profiles?" con "<n> existing profile(s) will be deleted. This action cannot be undone.", al singolare o al plurale secondo il numero, e i pulsanti "Cancel" e "Delete and import"; "Cancel" DEVE tornare al foglio d'import senza cambiare nulla. "Delete and import" DEVE eliminare ogni profilo utente con i suoi record, NON DEVE toccare il profilo Default in sola lettura e DEVE aggiungere i profili dell'archivio dopo Default nell'ordine della lista dell'archivio.

#### Scenario: Sostituzione confermata

- **DATO** i profili utente "Dev" e "QA"
- **QUANDO** l'utente importa con Replace un archivio che contiene "Prod" e conferma "Delete and import"
- **ALLORA** la sidebar mostra Default e poi "Prod"
- **E** "Dev" e "QA" non ci sono più, con i loro record

#### Scenario: Sostituzione annullata

- **DATO** due profili utente
- **QUANDO** l'utente sceglie Replace, fa clic su "Import" e poi su "Cancel" nella conferma
- **ALLORA** la conferma dice "2 existing profiles will be deleted. This action cannot be undone."
- **E** il foglio d'import resta aperto senza nessun profilo cambiato

#### Scenario: Un solo profilo da eliminare

- **DATO** un solo profilo utente
- **QUANDO** l'utente sceglie Replace e fa clic su "Import"
- **ALLORA** la conferma dice "1 existing profile will be deleted. This action cannot be undone."

### Requirement: Import e /etc/hosts

Change: renamed from Imports leave /etc/hosts alone

Un import da file hosts e un import JSON in Merge NON DEVONO scrivere `/etc/hosts`, perché i profili importati arrivano inattivi e non aggiungono nulla al blocco gestito. Un import JSON in Replace che elimina almeno un profilo utente attivo DEVE riscrivere il blocco gestito, così che le righe di quel profilo lascino `/etc/hosts`; un Replace che non elimina nessun profilo attivo NON DEVE scrivere `/etc/hosts`.

#### Scenario: Unisci non tocca il file

- **QUANDO** l'utente unisce un archivio
- **ALLORA** `/etc/hosts` non viene scritto

#### Scenario: Sostituisci con un profilo utente attivo

- **DATO** il profilo attivo "Dev" il cui record `127.0.0.1 api.local` è nel blocco gestito
- **QUANDO** l'utente importa un archivio con Replace e conferma
- **ALLORA** "Dev" sparisce dalla sidebar
- **E** il blocco gestito viene riscritto senza `127.0.0.1 api.local`

#### Scenario: Replace senza profili attivi

- **DATO** profili utente tutti inattivi
- **QUANDO** l'utente importa un archivio con Replace e conferma
- **ALLORA** `/etc/hosts` non viene scritto

### Requirement: JSON format help

Change: modified

Un pulsante "?", con il tooltip "JSON format reference", DEVE stare accanto al menu "Import…" in Settings e accanto a "Import from JSON…" nel wizard della prima esecuzione, e DEVE aprire il popover "JSON import format". Il popover DEVE dire che Host Flow importa solo il proprio formato, quello esportato da Settings, e non i formati di altre app; DEVE mostrare un archivio d'esempio e un pulsante "Download sample". "Download sample" DEVE proporre di salvare l'esempio come `hostflow-example.json` e DEVE chiudere il popover a salvataggio avvenuto; un salvataggio fallito DEVE mostrare l'alert "Could not save sample file" con il motivo del sistema.

#### Scenario: Scaricare l'esempio

- **QUANDO** l'utente fa clic su "Download sample" nel popover e salva
- **ALLORA** il file salvato contiene l'esempio mostrato: `version` 1 e il profilo "Development" con un record attivo e uno disattivato
- **E** il popover si chiude

#### Scenario: Esempio importabile

- **DATO** il file scaricato `hostflow-example.json`
- **QUANDO** l'utente lo sceglie in "From JSON…"
- **ALLORA** il foglio mostra "1 profile, 2 records"

## Design

- **Record non validi saltati e contati** (risposta 1): si usano le regole di `HostValidator.validateRecord` (`HostFlow/Helpers/HostValidator.swift`) dopo il trim, come per l'inserimento a mano. È coerente con l'import da file hosts, che salta le voci non valide.
- **Nomi ripuliti** (risposta 2): ogni carattere di `CharacterSet.controlCharacters` e `.newlines` diventa uno spazio, poi si fa il trim. Un nome vuoto rende l'archivio non valido con l'errore esistente `invalidFormat` ("Invalid JSON file."): non serve una chiave nuova.
- **Validazione solo all'import** (risposta 3): niente filtro alla scrittura di `/etc/hosts`. Conseguenza accettata: i dati non validi già salvati da import passati continuano ad arrivare nel blocco finché l'utente non li corregge. La validazione sta nella decodifica, `ImportJSONService.parse(data:)` (`HostFlow/Helpers/ImportJSONService.swift`), che restituisce il payload ripulito e il numero di record scartati. Così passano dagli stessi controlli anche il wizard e il ripristino automatico dalle copie, che usano la stessa funzione.
- **Profilo vuoto importato** (risposta 5).
- **Nomi che imitano un marker** (correzione dalla review): la riga d'intestazione `# --- <nome> ---` di un profilo chiamato "Host Flow End" o "Host Flow Start" coinciderebbe con un marker, e le scritture successive taglierebbero il blocco nel punto sbagliato. Il confronto è in `HostsFileManager.profileNameCollidesWithMarker`, accanto ai marker. Aggiunta e rinomina da interfaccia hanno lo stesso buco: va nella task 2 come difetto 43.
- **Log del ripristino** (correzione dalla review): il ripristino dalle copie scrive nel log quanti record non validi ha scartato.
- **Sostituisci riscrive solo se serve** (risposta 4): `ProfileStore.applyImport` (`HostFlow/Stores/ProfileStore.swift`) conta i profili utente attivi che elimina e, se ce n'è almeno uno, chiama `scheduleWrite(context:)` dopo il salvataggio, come vuole la convenzione sulla scrittura di `/etc/hosts`. Unisci non scrive, e quindi nemmeno il ripristino dalle copie, che usa Unisci.
- **Plurali:** le chiavi `import.json.count` e `import.json.replace.confirm.message` diventano varianti plurali nel catalogo (`en` e `it`). Il riepilogo conta i record che verranno importati davvero. La riga d'avviso usa una chiave nuova, `import.json.skipped`, con plurali, in colore di avviso (`.orange`, consentito dalle convenzioni per i segnali di stato) e con un SF Symbol.
- **Prototipo** (scelta UI): il passo 1 è un prototipo del foglio d'import con `/en-wf:prototype`. L'esecuzione si ferma per la tua revisione prima dei passi successivi.

## Steps

1. [x] Prototipo UI del foglio d'import (conteggio al plurale e riga d'avviso dei record scartati) con `/en-wf:prototype`, poi stop per la revisione — `.task/json-import-validation/prototype/`
2. [x] Validare l'archivio nella decodifica: trim e validazione di IP e hostname, record non validi scartati e contati, nomi ripuliti, nome vuoto rifiutato come archivio non valido — `HostFlow/Helpers/ImportJSONService.swift`
3. [x] In Sostituisci contare i profili utente attivi eliminati e, se ce n'è almeno uno, programmare la riscrittura di `/etc/hosts` — `HostFlow/Stores/ProfileStore.swift`
4. [x] Foglio d'import: conteggi al plurale, riga d'avviso dei record scartati e conferma di Sostituisci al plurale — `HostFlow/Views/Settings/ImportJSONSheet.swift`
5. [x] Chiavi `import.json.count` e `import.json.replace.confirm.message` con varianti plurali e nuova chiave `import.json.skipped`, in `en` e `it` — `HostFlow/Resources/Localizable.xcstrings`
6. [x] Aggiornare lo stato della Task 1 e dei difetti 2, 9 e 24 — `.task/defects.md`

## i18n keys

- `import.json.count` — esistente, con varianti plurali per profili e record
- `import.json.replace.confirm.message` — esistente, con varianti plurali per i profili da eliminare
- `import.json.skipped` — nuova: "<n> invalid record(s) will be skipped", con plurali

## Out of scope

- Filtrare record e nomi non validi alla scrittura di `/etc/hosts` (dati già salvati da import passati).
- Rimuovere i record ripetuti dall'archivio.
- Validare l'import da file hosts, che già salta le voci non valide.
- Le altre task di `.task/defects.md`.

---

Completed: 2026-12-12
Resolution: JSON archives validated and cleaned on decode (invalid records dropped and counted, control characters and marker-like names handled), Replace rewrites /etc/hosts when it deletes an active profile, plural counts in the import sheet and Replace confirmation.
