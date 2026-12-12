# Plan: Lingua dell'app ovunque

Date: 2026-12-12
Type: bugfix

## Original prompt

> Task 6 di .task/defects.md, nessuna prova manuale da parte mia. solo automatiche tue

## Summary

Chiude i difetti 22, 23, 25 e 28 di `.task/defects.md`: i testi che Host Flow compone nel codice (suffissi dei nomi, errori di validazione, import, scrittura, componente di sistema e installer, titoli e messaggi degli alert, tooltip, titoli dei pannelli) oggi seguono la lingua di macOS invece di quella scelta nell'app, alcuni errori sono letterali fuori dal catalogo (`HostsFileError` in italiano, `HostFlowClientError.connectionFailed` e `HelperError` in inglese), alcune voci del catalogo non sono tradotte e l'errore della disattivazione dell'avvio al login dice "Could not enable…". Un helper `AppLocalization` risolve le chiavi nel bundle `.lproj` della lingua scelta, tutti gli errori passano dal catalogo e i testi mancanti vengono tradotti.

## Capability: app-settings

### Requirement: App language

Change: modified

Il selettore "App language" DEVE offrire System, English e Italian, con System come predefinito. La scelta DEVE essere salvata con la chiave di preferenza `preferredLanguage` e ripristinata al lancio successivo. DEVE valere subito per la finestra principale, il menu della barra dei menu e la finestra Settings; System segue la lingua di macOS. Anche i testi che Host Flow compone nel codice invece che come etichette dell'interfaccia DEVONO seguire la lingua scelta: tra questi il suffisso dato a un profilo duplicato o importato, i messaggi d'errore della validazione dei record, degli import, della scrittura di /etc/hosts, del componente di sistema e della sua installazione, i titoli e i messaggi degli alert dell'avvio al login, il titolo della conferma di eliminazione di un profilo, i tooltip degli elementi di sola lettura e dell'icona nella barra dei menu e i titoli dei pannelli di apertura e salvataggio. Il motivo di un errore fornito da macOS stesso resta nella lingua di macOS.

#### Scenario: Choosing Italian

- **DATO** macOS è in inglese
- **QUANDO** l'utente sceglie Italian in "App language"
- **ALLORA** le etichette della finestra principale, del menu della barra dei menu e di Settings passano all'italiano senza riavvio

#### Scenario: Choice kept across launches

- **DATO** l'utente ha scelto English in "App language"
- **QUANDO** l'utente chiude e riapre Host Flow
- **ALLORA** "App language" mostra ancora English
- **E** l'interfaccia è in inglese

#### Scenario: Suffisso del duplicato nella lingua scelta

- **DATO** macOS è in inglese
- **E** l'utente ha scelto Italian in "App language"
- **QUANDO** l'utente duplica un profilo
- **ALLORA** il nuovo profilo prende il suffisso italiano "(copia)"

#### Scenario: Errore di validazione nella lingua scelta

- **DATO** macOS è in inglese
- **E** l'utente ha scelto Italian in "App language"
- **QUANDO** l'utente scrive un indirizzo IP non valido nel foglio che aggiunge un record
- **ALLORA** le etichette del foglio e il messaggio d'errore di validazione sono in italiano

#### Scenario: Titolo dell'alert dell'avvio al login nella lingua scelta

- **DATO** macOS è in inglese
- **E** l'utente ha scelto Italian in "App language"
- **QUANDO** compare l'alert "Approval required"
- **ALLORA** titolo, messaggio e pulsanti sono in italiano, con il titolo "Approvazione richiesta"

#### Scenario: System segue macOS anche nei testi composti

- **DATO** macOS è in italiano
- **E** l'utente ha scelto System in "App language"
- **QUANDO** l'utente duplica un profilo
- **ALLORA** il nuovo profilo prende il suffisso italiano "(copia)"

### Requirement: Failure of the login item change

Change: modified

Quando macOS rifiuta di registrare il login item, Host Flow DEVE mostrare un alert intitolato "Error" con il messaggio "Could not enable launch at login: <reason>"; quando macOS rifiuta di rimuoverlo, il messaggio DEVE essere "Could not disable launch at login: <reason>". Il motivo è quello fornito da macOS e l'alert ha un pulsante OK; titolo e messaggio seguono la lingua dell'app. Dopo il fallimento l'interruttore DEVE mostrare lo stato riportato da macOS.

#### Scenario: Registration refused

- **DATO** Host Flow non è un login item
- **QUANDO** l'utente attiva "Launch at login" e macOS rifiuta la registrazione
- **ALLORA** l'alert mostra "Could not enable launch at login:" seguito dal motivo di macOS
- **E** l'interruttore mostra "Launch at login" spento

#### Scenario: Removal refused

- **DATO** Host Flow è un login item
- **QUANDO** l'utente disattiva "Launch at login" e macOS rifiuta la rimozione
- **ALLORA** l'alert mostra "Could not disable launch at login:" seguito dal motivo di macOS
- **E** l'interruttore mostra "Launch at login" acceso

## Capability: hosts-file-sync

### Requirement: Write error alert

Change: modified

Quando una scrittura di /etc/hosts fallisce, Host Flow DEVE mostrare un alert intitolato "Failed to write /etc/hosts" il cui messaggio è la descrizione dell'errore nella lingua dell'app, con i pulsanti Retry e Cancel. Retry DEVE chiudere l'alert e scrivere di nuovo subito, senza l'attesa di 500 ms; Cancel DEVE chiuderlo senza scrivere. Finché l'alert non è chiuso anche l'icona della barra dei menu segnala l'errore ([menu-bar](menu-bar.md)).

#### Scenario: Retry

- **DATO** l'alert "Failed to write /etc/hosts" è mostrato
- **QUANDO** l'utente sceglie Retry
- **ALLORA** l'alert si chiude e /etc/hosts viene scritto di nuovo subito

#### Scenario: Cancel

- **DATO** l'alert "Failed to write /etc/hosts" è mostrato
- **QUANDO** l'utente sceglie Cancel
- **ALLORA** l'alert si chiude e nessuna scrittura viene tentata fino alla modifica successiva

#### Scenario: Unreadable /etc/hosts

- **DATO** la lingua dell'app è English
- **E** /etc/hosts non può essere letto
- **QUANDO** Host Flow tenta una scrittura
- **ALLORA** il messaggio dell'alert è "Could not read /etc/hosts."

#### Scenario: /etc/hosts illeggibile in italiano

- **DATO** la lingua dell'app è Italian
- **E** /etc/hosts non può essere letto
- **QUANDO** Host Flow tenta una scrittura
- **ALLORA** il messaggio dell'alert è "Impossibile leggere /etc/hosts."

#### Scenario: Scrittura fallita nel componente di sistema

- **DATO** la lingua dell'app è Italian
- **QUANDO** il componente di sistema risponde a una scrittura con il proprio errore di scrittura fallita
- **ALLORA** il messaggio dell'alert è "Scrittura di /etc/hosts non riuscita."

## Design

- **Risoluzione per lingua scelta (difetto 22).** Nuovo `HostFlow/Helpers/AppLocalization.swift`: `string(_ key:, locale:)` e `format(_ key:, locale:, _ args...)`. Con `locale` nullo legge la preferenza `preferredLanguage` da `UserDefaults` (System → nessuna lingua forzata); con en o it cerca la chiave nel bundle `en.lproj` / `it.lproj` dentro `Bundle.main`, altrimenti usa `Bundle.main` come oggi (segue macOS, con ripiego sull'inglese). `format` usa `String(format:locale:arguments:)` sulla stringa del bundle, così le forme plurali delle voci con variazioni funzionano. Scelta dell'utente rispetto a `LocalizedStringResource` con `locale` (semantica di lookup poco documentata) e ad `AppleLanguages` + riavvio (cambia il comportamento).
- **Viste e store.** Ogni `String(localized:)` / `NSLocalizedString` del target app passa da `AppLocalization`. Le viste passano `@Environment(\.locale)`, così si ricalcolano al cambio di lingua; store, servizi ed `errorDescription` usano la preferenza salvata. `PreferredLanguage` espone il codice lingua da usare per il bundle.
- **Errori nel catalogo (difetto 23).** `HostsFileError` → nuove chiavi `error.hosts.not_readable`, `error.hosts.malformed_block`, `error.hosts.encoding_failed` (en "Could not read /etc/hosts.", …; it i testi italiani di oggi). `HostFlowClientError.connectionFailed` → `error.client.connection_failed`. `helperNotInstalled` resta com'è: lo rimuove la Task 8 (difetto 42).
- **Errori del demone.** Il dominio `com.colilab.hostflow.helper` passa in `HostFlowHelperConstants` (`Shared/`), stesso valore, quindi compatibile con l'helper già installato. `HostsXPCClient.clientError` riconosce un `NSError` di quel dominio e lo traduce in un errore dell'app che risolve `error.helper.unauthorized`, `error.helper.manifest_missing`, `error.helper.manifest_invalid`, `error.helper.write_failed` (codici 1–4); un codice sconosciuto resta l'errore originale. Il testo inglese di riserva in `HelperError` e le voci del catalogo perdono "CDHash" ("App manifest is missing…", "Manifest signature is invalid.").
- **Avvio al login (difetto 28).** `LaunchAtLoginAlert.registrationFailed` porta anche il verso (attivazione / disattivazione); la disattivazione usa la nuova chiave `settings.launch_alert.disable_failed.message` (en "Could not disable launch at login: %@", it "Impossibile disattivare l'avvio automatico: %@").
- **Voci non tradotte (difetto 25).** I segnaposto `127.0.0.1` ed `example.local` diventano `Text(verbatim:)` e le due voci vuote escono da `Localizable.xcstrings`; "Host Flow Record" (descrizione dell'UTType) in `InfoPlist.xcstrings` riceve en "Host Flow Record", it "Record di Host Flow".
- **Testi italiani dell'alert d'avvio al login.** "Impostazioni di Sistema → Generali → Elementi login", "Apri Impostazioni di Sistema", "Impossibile attivare l'avvio automatico: %@".
- **Verifica solo automatica (richiesta dell'utente).** Gli scenari si provano con un harness Swift nello scratchpad, compilato dentro `Contents/MacOS` di una copia della build Debug (così `Bundle.main` è il bundle dell'app con i suoi `.lproj`), lanciato con `-preferredLanguage it|en|system` nel dominio degli argomenti (nessuna scrittura nelle preferenze reali): esercita `AppLocalization`, i suffissi, le descrizioni degli errori (validazione, `HostsFileError`, errore del demone mappato) e i messaggi dell'alert dell'avvio al login. Retry/Cancel non cambiano: si provano con la build e la lettura del codice dell'alert.

## Steps

1. [x] Aggiungere `AppLocalization` (lookup nel bundle `.lproj` della lingua scelta, `string` e `format`) e il codice lingua di `PreferredLanguage`, poi rigenerare il progetto — `HostFlow/Helpers/AppLocalization.swift`, `HostFlow/Stores/AppSettings.swift`, `HostFlow/project.yml`
2. [x] Spostare il dominio d'errore dell'helper in `HostFlowHelperConstants` e togliere "CDHash" dai testi di riserva di `HelperError` — `HostFlow/Shared/HostFlowHelperProtocol.swift`, `HostFlow/Helper/HelperError.swift`
3. [x] Portare nel catalogo `HostsFileError` e `HostFlowClientError.connectionFailed` e mappare gli errori del demone sulle chiavi `error.helper.*` — `HostFlow/Helpers/HostsFileManager.swift`, `HostFlow/Helpers/HostsXPCClient.swift`
4. [x] Far passare da `AppLocalization` le stringhe composte in store e servizi — `HostFlow/Stores/ProfileStore.swift`, `HostFlow/Helpers/HostValidator.swift`, `HostFlow/Helpers/ImportJSONService.swift`, `HostFlow/Helpers/ImportService.swift`, `HostFlow/Helpers/HelperInstaller.swift`
5. [x] Far passare da `AppLocalization`, con il `\.locale` dell'environment, le stringhe composte nelle viste — `HostFlow/Views/Sidebar/SidebarView.swift`, `HostFlow/Views/Sidebar/AddProfileSheet.swift`, `HostFlow/Views/Settings/SettingsView.swift`, `HostFlow/Views/Settings/ImportJSONSheet.swift`, `HostFlow/Views/Settings/ImportProfileSheet.swift`, `HostFlow/Views/Settings/JSONFormatHelpButton.swift`, `HostFlow/Views/ProfileDetail/ProfileDetailView.swift`, `HostFlow/Views/MenuBar/MenuBarView.swift`, `HostFlow/Views/Onboarding/FirstRunOnboardingSheet.swift`, `HostFlow/Views/Onboarding/FirstRunWelcomeView.swift`, `HostFlow/Views/Onboarding/FirstRunPreviewView.swift`
6. [x] Distinguere attivazione e disattivazione nell'errore dell'avvio al login — `HostFlow/Stores/AppSettings.swift`, `HostFlow/Views/Settings/SettingsView.swift`
7. [x] Segnaposto IP e hostname come `Text(verbatim:)` — `HostFlow/Views/ProfileDetail/AddRecordSheet.swift`, `HostFlow/Views/ProfileDetail/EditRecordSheet.swift`
8. [x] Aggiornare i cataloghi: nuove chiavi `error.hosts.*`, `error.client.connection_failed`, `settings.launch_alert.disable_failed.message`, testi `error.helper.manifest_*` senza "CDHash", testi italiani dell'alert d'avvio al login, rimozione di `127.0.0.1` ed `example.local`, traduzione di "Host Flow Record" — `HostFlow/Resources/Localizable.xcstrings`, `HostFlow/Resources/InfoPlist.xcstrings`
9. [x] Segnare risolti i difetti 22, 23, 25, 28 e la Task 6 — `.task/defects.md`

## i18n keys

- `error.hosts.not_readable` — /etc/hosts non leggibile
- `error.hosts.malformed_block` — blocco gestito malformato
- `error.hosts.encoding_failed` — /etc/hosts non in UTF-8
- `error.client.connection_failed` — connessione al componente di sistema non riuscita
- `settings.launch_alert.disable_failed.message` — disattivazione dell'avvio al login rifiutata da macOS

## Out of scope

- `HostFlowClientError.helperNotInstalled` e il resto del codice morto: Task 8 (difetto 42).
- Messaggi d'errore già mostrati (es. un alert aperto) che restano nella lingua del momento in cui sono stati creati.
- Motivi d'errore forniti da macOS (`SMAppService`, errori di file), che restano nella lingua di macOS.
- Nome del profilo Default già salvato: è un dato, non viene ritradotto.
- Prove manuali da parte dell'utente: la verifica è solo automatica.

---

Completed: 2026-12-12
Resolution: Composed strings resolved through AppLocalization in the chosen language, every error from the catalog (helper errors mapped by code), launch-at-login disable message, untranslated entries fixed; scenarios proved with an automated harness.
