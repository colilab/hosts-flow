# Capability: hosts-file-sync

## Purpose

Host Flow keeps a managed block in /etc/hosts that always reflects the active profiles and their enabled records, rewriting only that block during normal use. The writes go through the system component described in [privileged-helper](privileged-helper.md); removing custom lines from outside the block happens only during [first-run-onboarding](first-run-onboarding.md).

## Requirements

### Requirement: Managed block format

The managed block SHALL open with the line `# --- Host Flow Start ---`, followed by the two warning lines `# DO NOT EDIT MANUALLY — managed by Host Flow.app` and `# Changes inside this block will be overwritten on the next sync.`, and SHALL close with the line `# --- Host Flow End ---`. Between the warnings and the closing marker each written profile SHALL appear as a blank line, a header line `# --- <profile name> ---` and one line per record: `<ip> <hostname>` for an enabled record, `# <ip> <hostname>` for a disabled one, so that a disabled record stays visible in the file without taking effect.

#### Scenario: Enabled and disabled records

- **GIVEN** an active profile "Dev" with the enabled record `127.0.0.1 app.local` and the disabled record `10.0.0.5 api.local`
- **WHEN** Host Flow writes /etc/hosts
- **THEN** the block holds a blank line, `# --- Dev ---`, `127.0.0.1 app.local` and `# 10.0.0.5 api.local`

#### Scenario: Profile without records

- **GIVEN** an active profile "Empty" with no record
- **WHEN** Host Flow writes /etc/hosts
- **THEN** the block holds a blank line and `# --- Empty ---` with no record line under it

### Requirement: Only active user profiles reach the block

The block SHALL hold the active profiles only, in the order they have in the sidebar, written one after the other. An inactive profile MUST NOT produce any line, not even a commented one. The Default profile MUST NOT be written in the block, because its entries already live in /etc/hosts outside it. When no user profile is active, a write SHALL remove the block from /etc/hosts instead of writing it empty: the lines from the opening to the closing marker go away together with one blank line right before them. A write MUST NOT add a block when there is none.

#### Scenario: Several active profiles

- **GIVEN** the active profiles "Dev" and "Staging", with "Dev" above "Staging" in the sidebar
- **WHEN** Host Flow writes /etc/hosts
- **THEN** the "Dev" section comes before the "Staging" section in the block

#### Scenario: Inactive profile

- **GIVEN** the inactive profile "Prod" with three records
- **WHEN** Host Flow writes /etc/hosts
- **THEN** neither `# --- Prod ---` nor any record of "Prod" appears in the file

#### Scenario: Default profile

- **GIVEN** the Default profile is active
- **WHEN** Host Flow writes /etc/hosts
- **THEN** the block holds no section for the Default profile

#### Scenario: No active user profile

- **GIVEN** every user profile is inactive
- **AND** /etc/hosts holds a managed block preceded by a blank line
- **WHEN** Host Flow writes /etc/hosts
- **THEN** the block and the blank line before it are gone
- **AND** every other line of /etc/hosts stays as it was

#### Scenario: No active profile and no block

- **GIVEN** every user profile is inactive and /etc/hosts holds no managed block
- **WHEN** Host Flow writes /etc/hosts
- **THEN** /etc/hosts still holds no managed block

### Requirement: Placement of the block in /etc/hosts

A marker counts only as a whole line identical to the marker. /etc/hosts holds a valid block when it has exactly one opening and one closing marker line, with the opening one first. A write SHALL replace the lines from the opening to the closing marker of a valid block with the new block. It MUST NOT change any other line of /etc/hosts. With no marker line at all, the new block SHALL be appended at the end of the file after one blank line. With any other combination of markers, the write SHALL remove every marker line and SHALL turn into a comment every active record that follows a profile header `# --- <name> ---`, up to the first blank line or marker line, so that the records of the broken block stop taking effect; every other line SHALL stay as it is. It SHALL then append the new block after one blank line, when there is a block to write. Those combinations are: the closing marker before the opening one, one marker without the other, more than one opening or more than one closing marker. In none of these cases SHALL Host Flow terminate or delete lines that are not markers.

#### Scenario: Block already present

- **GIVEN** /etc/hosts holds the system entries, a custom line `192.168.1.10 nas.home` and a valid managed block
- **WHEN** Host Flow writes /etc/hosts
- **THEN** only the lines from the opening to the closing marker change
- **AND** the system entries and `192.168.1.10 nas.home` stay where they were

#### Scenario: No block yet

- **GIVEN** /etc/hosts holds no marker line
- **AND** at least one user profile is active
- **WHEN** Host Flow writes /etc/hosts
- **THEN** a blank line and the new block are appended at the end of the file

#### Scenario: Marker not on an exact line

- **GIVEN** the opening marker line of /etc/hosts has trailing spaces and the closing marker line is exact
- **AND** at least one user profile is active
- **WHEN** Host Flow writes /etc/hosts
- **THEN** the line with the spaces stays as it is and the closing marker line is removed
- **AND** a new block is appended at the end of the file

#### Scenario: Markers in reverse order

- **GIVEN** the closing marker appears in /etc/hosts before the opening marker, with the line `192.168.1.10 nas.home` between them
- **AND** at least one user profile is active
- **WHEN** Host Flow writes /etc/hosts
- **THEN** Host Flow keeps running
- **AND** both marker lines are removed, `192.168.1.10 nas.home` stays and a new block is appended at the end of the file

#### Scenario: Opening marker only

- **GIVEN** /etc/hosts holds the opening marker followed by the line `192.168.1.10 nas.home` and no closing marker
- **AND** at least one user profile is active
- **WHEN** Host Flow writes /etc/hosts twice in a row
- **THEN** `192.168.1.10 nas.home` is still in the file after both writes
- **AND** the file holds a single managed block, at the end

#### Scenario: Two blocks

- **GIVEN** /etc/hosts holds two complete managed blocks
- **AND** at least one user profile is active
- **WHEN** Host Flow writes /etc/hosts
- **THEN** the file holds one opening and one closing marker, with the new block at the end
- **AND** the records that were inside the old blocks stay in the file outside the managed block, turned into comments

#### Scenario: Records of a broken block switched off

- **GIVEN** /etc/hosts holds the opening marker, `# --- Dev ---`, `10.0.0.5 api.local`, a blank line and then `192.168.1.10 nas.home`, with no closing marker
- **WHEN** Host Flow writes /etc/hosts
- **THEN** the line `10.0.0.5 api.local` becomes `# 10.0.0.5 api.local`
- **AND** `192.168.1.10 nas.home` stays active

#### Scenario: Broken markers without active profiles

- **GIVEN** /etc/hosts holds only the closing marker
- **AND** every user profile is inactive
- **WHEN** Host Flow writes /etc/hosts
- **THEN** the closing marker line is removed and no block is appended

### Requirement: Debounced write after every change

Every change to what the block shows (activating or deactivating a profile from the sidebar, the profile detail or the menu bar, reordering or deleting a profile, adding, editing, enabling, disabling, deleting or moving a record) SHALL schedule a write of /etc/hosts 500 ms later. A newer change made while a write is scheduled SHALL restart the wait, so that a burst of changes produces one write, and one administrator-level write is not spent per keystroke or click.

#### Scenario: Single change

- **WHEN** the user activates a profile
- **THEN** /etc/hosts is written about 500 ms later

#### Scenario: Burst of changes

- **WHEN** the user disables three records, each less than 500 ms after the previous one
- **THEN** /etc/hosts is written once, about 500 ms after the last change, with all three records commented

### Requirement: Writes need the system component

Before writing /etc/hosts after a change or a Retry, Host Flow SHALL check that the system component is installed. When it is missing, Host Flow MUST NOT write /etc/hosts and SHALL show the prompt to install it, as described in [privileged-helper](privileged-helper.md).

#### Scenario: Component missing

- **GIVEN** the system component is not installed
- **WHEN** the user activates a profile
- **THEN** /etc/hosts is not written
- **AND** the prompt to install the system component appears

### Requirement: Write progress indicator

While a write of /etc/hosts is in progress, the bottom bar of the sidebar SHALL show a small progress indicator whose tooltip reads "Writing to /etc/hosts…", and SHALL hide it when the write ends, whatever its outcome.

#### Scenario: Write in progress

- **WHEN** Host Flow is writing /etc/hosts
- **THEN** the progress indicator is visible in the sidebar bottom bar
- **AND** hovering it shows "Writing to /etc/hosts…"

#### Scenario: Write ended

- **WHEN** the write succeeds or fails
- **THEN** the progress indicator disappears

### Requirement: Write error alert

When a write of /etc/hosts fails, Host Flow SHALL show an alert titled "Failed to write /etc/hosts" whose message is the error's description in the app language, with the buttons Retry and Cancel. Retry SHALL dismiss the alert and write again at once, without the 500 ms wait; Cancel SHALL dismiss it without writing. Until the alert is dismissed the menu bar icon also signals the error ([menu-bar](menu-bar.md)).

#### Scenario: Retry

- **GIVEN** the alert "Failed to write /etc/hosts" is shown
- **WHEN** the user chooses Retry
- **THEN** the alert closes and /etc/hosts is written again immediately

#### Scenario: Cancel

- **GIVEN** the alert "Failed to write /etc/hosts" is shown
- **WHEN** the user chooses Cancel
- **THEN** the alert closes and no write is attempted until the next change

#### Scenario: Unreadable /etc/hosts

- **GIVEN** the app language is English
- **AND** /etc/hosts cannot be read
- **WHEN** Host Flow attempts a write
- **THEN** the alert message is "Could not read /etc/hosts."

#### Scenario: Unreadable /etc/hosts in Italian

- **GIVEN** the app language is Italian
- **AND** /etc/hosts cannot be read
- **WHEN** Host Flow attempts a write
- **THEN** the alert message is "Impossibile leggere /etc/hosts."

#### Scenario: Write failed in the system component

- **GIVEN** the app language is Italian
- **WHEN** the system component answers a write with its own failed-write error
- **THEN** the alert message is "Scrittura di /etc/hosts non riuscita."

### Requirement: Write at launch

Once per launch, Host Flow SHALL rewrite the block from the stored profiles when the system component is installed, whether the main window is open or not, so that /etc/hosts matches the profiles even if it changed while Host Flow was not running. Reopening the main window MUST NOT write /etc/hosts. When the component is missing this write MUST be skipped without showing the install prompt.

#### Scenario: Launch with component installed

- **GIVEN** the system component is installed
- **AND** the block in /etc/hosts was edited by hand while Host Flow was not running
- **WHEN** Host Flow launches
- **THEN** the block is rewritten from the stored profiles

#### Scenario: Launch without component

- **GIVEN** the system component is not installed
- **WHEN** Host Flow launches
- **THEN** /etc/hosts is not written
- **AND** no install prompt appears

#### Scenario: Window reopened

- **GIVEN** Host Flow is running with the main window closed
- **AND** the block in /etc/hosts was edited by hand after launch
- **WHEN** the user reopens the main window
- **THEN** /etc/hosts is not written and the block stays as edited by hand

### Requirement: Pending write at quit

When Host Flow quits with a write scheduled or in progress, with the main window open or closed, it SHALL start the scheduled write at once and SHALL wait for it and for any write in progress to end before the process exits, at most for the response time limit of the system component. When the component is missing or the write fails, Host Flow MUST exit without showing the install prompt or the write-error alert.

#### Scenario: Quit right after a change

- **GIVEN** the system component is installed and the main window is closed
- **AND** the user activated a profile from the menu bar less than 500 ms ago
- **WHEN** the user chooses Quit
- **THEN** the profile's records are in /etc/hosts before the process exits

#### Scenario: Quit without component

- **GIVEN** the system component is not installed
- **AND** the user activated a profile less than 500 ms ago
- **WHEN** the user quits Host Flow
- **THEN** Host Flow exits without showing the install prompt
- **AND** /etc/hosts is not written

### Requirement: Default profile follows external edits

While Host Flow runs, with the main window open or closed, it SHALL watch /etc/hosts and, about 300 ms after the last change, SHALL reconcile the records of the Default profile with the standard macOS system entries found outside the managed block: an entry missing from the Default profile is added, an entry commented or uncommented outside the block changes the record's enabled state, and a Default record whose entry no longer appears outside the block is removed. Custom lines added outside the block MUST NOT change any profile. Edits made inside the block MUST NOT be read back: the next write overwrites them. Watching SHALL continue when an editor saves /etc/hosts by replacing the file.

#### Scenario: System entry commented by hand

- **GIVEN** the line `255.255.255.255 broadcasthost` outside the block
- **WHEN** another program comments it as `# 255.255.255.255 broadcasthost`
- **THEN** the matching record of the Default profile becomes disabled

#### Scenario: System entry removed by hand

- **WHEN** another program deletes the line `::1 localhost` outside the block
- **THEN** the record `::1 localhost` disappears from the Default profile

#### Scenario: Custom line added outside the block

- **WHEN** another program appends `192.168.1.10 nas.home` outside the block
- **THEN** no profile changes

#### Scenario: Edit inside the block

- **GIVEN** the active profile "Dev" with the enabled record `127.0.0.1 app.local`
- **WHEN** another program comments that record inside the block
- **THEN** "Dev" does not change
- **AND** the next write restores `127.0.0.1 app.local`

#### Scenario: File replaced by an editor

- **WHEN** an editor saves /etc/hosts by replacing the file, with a system entry commented
- **THEN** the matching record of the Default profile becomes disabled

#### Scenario: Main window closed

- **GIVEN** Host Flow is running with the main window closed
- **WHEN** another program comments `255.255.255.255 broadcasthost` outside the block
- **THEN** the matching record of the Default profile becomes disabled
- **AND** it already is when the user reopens the main window

### Requirement: Reconciliation right after an own write

Host Flow SHALL reconcile the Default profile after every change to /etc/hosts, also when it lands during one of its own writes or right after it. The reconciliation that follows an own write MUST NOT change any profile, because an own write does not touch the system entries outside the managed block.

#### Scenario: Own write

- **WHEN** Host Flow writes /etc/hosts
- **THEN** no profile changes because of that write

#### Scenario: External edit right after an own write

- **GIVEN** Host Flow wrote /etc/hosts less than 2 seconds ago
- **WHEN** another program comments a system entry outside the block
- **THEN** about 300 ms later the matching record of the Default profile becomes disabled

### Requirement: Clean /etc/hosts

Settings → Advanced SHALL offer "Clean /etc/hosts" with the description "Deletes all Host Flow profiles and removes the managed block from /etc/hosts." and a Clean button. The button SHALL be disabled when /etc/hosts holds no managed block and while a write is in progress. Clean SHALL ask for confirmation with the message "All Host Flow profiles and their records will be removed. The managed block will be removed from /etc/hosts. This action is irreversible." and the buttons Cancel and Remove. Remove SHALL delete every user profile with its records, make the Default profile active and cancel any scheduled write. It SHALL then remove the block from /etc/hosts as a write with no active user profile does. When the system component is missing, the profiles SHALL still be deleted and the install prompt SHALL appear instead of the removal. Once the component is installed, the write that follows SHALL remove the block. After Clean, no write SHALL put the block back in /etc/hosts until a user profile is switched on.

#### Scenario: Clean confirmed

- **GIVEN** /etc/hosts holds a managed block preceded by a blank line
- **AND** the user profiles "Dev" and "Staging"
- **WHEN** the user chooses Clean and then Remove
- **THEN** "Dev" and "Staging" no longer exist and the Default profile is active
- **AND** the block and the blank line before it are gone from /etc/hosts

#### Scenario: Clean cancelled

- **WHEN** the user chooses Clean and then Cancel
- **THEN** neither the profiles nor /etc/hosts change

#### Scenario: No block to clean

- **GIVEN** /etc/hosts holds no managed block
- **WHEN** the user opens Settings
- **THEN** the Clean button is disabled

#### Scenario: Clean without the component

- **GIVEN** the system component is not installed
- **WHEN** the user confirms Clean
- **THEN** every user profile is deleted
- **AND** the install prompt appears
- **AND** once the component is installed, the block and the blank line before it disappear from /etc/hosts

#### Scenario: The block does not come back after Clean

- **GIVEN** the user cleaned /etc/hosts
- **WHEN** the main window opens again or the user creates a profile without switching it on
- **THEN** /etc/hosts still holds no managed block

#### Scenario: Section description

- **WHEN** the user opens Settings → Advanced
- **THEN** "Deletes all Host Flow profiles and removes the managed block from /etc/hosts." appears under "Clean /etc/hosts"

### Requirement: Write alerts with the main window closed

When the alert "Failed to write /etc/hosts", the sheet "Install the system component" or the sheet "Update the system component" must appear and the main window is closed, Host Flow SHALL open the main window in front and show the alert or the sheet there, instead of waiting for the user to reopen it.

#### Scenario: Write failed from the menu bar

- **GIVEN** the main window is closed
- **AND** /etc/hosts cannot be written
- **WHEN** the user activates a profile from the menu bar
- **THEN** the main window opens in front with the alert "Failed to write /etc/hosts"

#### Scenario: Component missing from the menu bar

- **GIVEN** the main window is closed
- **AND** the system component is not installed
- **WHEN** the user activates a profile from the menu bar
- **THEN** the main window opens in front with the sheet "Install the system component"

## Flow

```mermaid
sequenceDiagram
    actor User
    participant HF as Host Flow
    participant SC as System component
    participant H as /etc/hosts
    actor Other as Other program
    User->>HF: change a profile or a record
    Note over HF: wait 500 ms, restarted by each newer change
    HF->>H: read current content
    HF->>SC: content with the block replaced, or removed when no user profile is active
    SC->>H: write
    H-->>HF: file changed
    HF->>H: read system entries outside the block
    Note over HF: own write, nothing to reconcile
    Other->>H: edit outside the block
    H-->>HF: file changed
    Note over HF: wait 300 ms
    HF->>H: read system entries outside the block
    Note over HF: Default profile reconciled
```
