# Capability: first-run-onboarding

## Purpose

On a fresh install where /etc/hosts already holds custom records, Host Flow offers to adopt them into an editable profile, to import a JSON archive instead, or to leave the file alone. Adopting them is the only moment Host Flow removes lines from outside its managed block, so that the records end up in /etc/hosts once, inside the block described in [hosts-file-sync](hosts-file-sync.md).

## Requirements

### Requirement: When the wizard is offered

Each time the main window opens, Host Flow SHALL show the first-run wizard as a sheet over it only when all of these hold: the wizard has never been completed (the user default `hostflow.onboarding.firstRun.completed` is not set), no profile other than the read-only Default exists, and the part of /etc/hosts outside the managed block holds at least one custom record. A custom record is a line, active or commented out, whose IP and hostname pass the same validation as record editing and whose pair is not one of the system entries of the Default profile ([profile-management](profile-management.md)); a line with several hostnames gives one record per valid hostname. Records inside the managed block MUST NOT count, and when /etc/hosts cannot be read or its markers are malformed the wizard MUST NOT be shown. Quitting Host Flow without choosing SHALL leave the wizard pending; once completed, it MUST NOT be shown again, whatever later happens to the profiles or to the file.

#### Scenario: Fresh install with a custom record

- **GIVEN** Host Flow has never completed the wizard and has only the Default profile
- **AND** /etc/hosts holds `10.0.0.5 api.local` outside the managed block
- **WHEN** the main window opens
- **THEN** the wizard appears on its welcome step

#### Scenario: Only system entries outside the block

- **GIVEN** Host Flow has never completed the wizard and has only the Default profile
- **AND** outside the managed block /etc/hosts holds only system entries, comments and blank lines
- **WHEN** the main window opens
- **THEN** no wizard appears

#### Scenario: Custom records only inside the block

- **GIVEN** Host Flow has never completed the wizard and has only the Default profile
- **AND** `10.0.0.5 api.local` appears only inside the managed block
- **WHEN** the main window opens
- **THEN** no wizard appears

#### Scenario: Commented record counts

- **GIVEN** Host Flow has never completed the wizard and has only the Default profile
- **AND** the only non-system line outside the managed block is `# 10.0.0.5 api.local`
- **WHEN** the main window opens
- **THEN** the wizard appears and counts 1 record

#### Scenario: Invalid hostname does not count

- **GIVEN** Host Flow has never completed the wizard and has only the Default profile
- **AND** the only non-system line outside the managed block is `10.0.0.7 my_service.local`
- **WHEN** the main window opens
- **THEN** no wizard appears

#### Scenario: A user profile already exists

- **GIVEN** Host Flow has never completed the wizard
- **AND** a profile besides Default exists
- **AND** /etc/hosts holds `10.0.0.5 api.local` outside the managed block
- **WHEN** the main window opens
- **THEN** no wizard appears

#### Scenario: Malformed markers

- **GIVEN** Host Flow has never completed the wizard and has only the Default profile
- **AND** /etc/hosts holds `10.0.0.5 api.local` and the opening marker of the managed block without its closing marker
- **WHEN** the main window opens
- **THEN** no wizard appears

#### Scenario: Quit without choosing

- **GIVEN** the wizard is open on any step
- **WHEN** the user quits Host Flow and launches it again
- **THEN** the wizard appears again on its welcome step when the main window opens

#### Scenario: Completed wizard never returns

- **GIVEN** the wizard was completed
- **AND** every user profile was later deleted
- **AND** /etc/hosts holds `10.0.0.5 api.local` outside the managed block
- **WHEN** the main window opens
- **THEN** no wizard appears

### Requirement: Welcome step

The welcome step SHALL show "Custom records detected" with the number of custom records found ("N record(s) found in /etc/hosts.") and SHALL offer three choices: "Continue", the default button, which moves to the preview; "Import from JSON…", with the JSON format help button next to it; and "Start from scratch".

#### Scenario: Records counted per hostname

- **GIVEN** outside the managed block /etc/hosts holds `10.0.0.5 api.local web.local` and `# 10.0.0.6 old.local`
- **WHEN** the wizard appears
- **THEN** the welcome step reads "3 record(s) found in /etc/hosts."
- **AND** it offers "Continue", "Import from JSON…" and "Start from scratch"

### Requirement: Start from scratch

"Start from scratch" SHALL ask for confirmation with the title "Start from scratch?" and the buttons "Cancel" and "Start empty". "Start empty" SHALL complete the wizard and close it without changing /etc/hosts or the profiles; "Cancel" SHALL leave the wizard open on the welcome step. The custom lines stay outside the managed block, where normal writes preserve them, while the Default profile lists only the system entries: those records stay in effect but appear in no profile, although the confirmation message says they stay visible in the read-only Default profile.

#### Scenario: Start empty confirmed

- **GIVEN** the wizard is on the welcome step
- **WHEN** the user chooses "Start from scratch" and confirms with "Start empty"
- **THEN** the wizard closes and is completed
- **AND** /etc/hosts is not changed and Default is the only profile

#### Scenario: Start from scratch cancelled

- **GIVEN** the wizard is on the welcome step
- **WHEN** the user chooses "Start from scratch" and then "Cancel"
- **THEN** the wizard stays on the welcome step and is not completed

#### Scenario: Custom records hidden despite the confirmation message

- **GIVEN** /etc/hosts holds `10.0.0.5 api.local` outside the managed block
- **AND** the confirmation reads "Your /etc/hosts file will not be modified. Existing records will stay visible in the read-only Default profile; you can rebuild your setup from scratch."
- **WHEN** the user confirms with "Start empty"
- **THEN** the Default profile lists only the system entries
- **AND** `10.0.0.5 api.local` stays in /etc/hosts outside the managed block and appears in no profile

### Requirement: Import from JSON in the wizard

"Import from JSON…" SHALL open a file picker for a JSON archive and, once a file is read, the same import confirmation offered in Settings ([import-export](import-export.md)). Confirming the import SHALL add the profiles of the archive, complete the wizard and close it; /etc/hosts MUST NOT be written at that moment, so the custom lines stay outside the managed block. Cancelling the picker or the confirmation, or choosing a file that cannot be read, SHALL leave the wizard open on the welcome step and not completed; an unreadable file SHALL also show an error alert.

#### Scenario: Archive imported

- **GIVEN** the wizard is on the welcome step
- **WHEN** the user chooses "Import from JSON…", picks a Host Flow JSON archive and confirms the import
- **THEN** the wizard closes and is completed
- **AND** the profiles of the archive appear in the sidebar
- **AND** /etc/hosts is not changed

#### Scenario: Import confirmation cancelled

- **GIVEN** the wizard is on the welcome step
- **WHEN** the user picks a Host Flow JSON archive and cancels the import confirmation
- **THEN** the wizard stays on the welcome step and is not completed

#### Scenario: Unreadable file

- **GIVEN** the wizard is on the welcome step
- **WHEN** the user picks a file that is not a Host Flow JSON archive
- **THEN** an error alert appears
- **AND** the wizard stays on the welcome step and is not completed

### Requirement: Preview step

"Continue" on the welcome step SHALL open the preview with the "Profile name" field set to "Imported", the custom records in file order, those commented out in the file dimmed with a "disabled" tag, and a collapsed "System records (Default)" list. The preview's "Continue" MUST be disabled while the name is empty or only whitespace. "Back" SHALL return to the welcome step, and opening the preview again SHALL reset the name to "Imported". The "System records (Default)" list SHALL always show the three standard system entries, enabled, whatever /etc/hosts and the Default profile actually hold.

#### Scenario: Preview contents

- **GIVEN** outside the managed block /etc/hosts holds `10.0.0.5 api.local` and `# 10.0.0.6 old.local`
- **WHEN** the user chooses "Continue" on the welcome step
- **THEN** the name field holds "Imported"
- **AND** the list shows `10.0.0.5 api.local` and `10.0.0.6 old.local`, the latter dimmed and tagged "disabled"

#### Scenario: Blank name

- **GIVEN** the wizard is on the preview step
- **WHEN** the user clears the name field or leaves only spaces in it
- **THEN** "Continue" is disabled

#### Scenario: Back resets the name

- **GIVEN** the user typed "Work" in the name field of the preview
- **WHEN** the user chooses "Back" and then "Continue" on the welcome step
- **THEN** the name field holds "Imported" again

#### Scenario: System list ignores the file

- **GIVEN** /etc/hosts holds no `::1 localhost` line
- **WHEN** the user expands "System records (Default)" in the preview
- **THEN** the list shows `::1 localhost` among the system entries
- **AND** the Default profile does not hold it

### Requirement: Adopting the custom records

"Continue" on the preview SHALL create a new profile, active and placed after Default, named with the trimmed text of the field and holding one record per custom record of the preview, with its IP, hostname and enabled state; the Default profile SHALL keep only system entries. The wizard SHALL then be marked completed, close, and write /etc/hosts at once, removing the custom lines from outside the managed block. The name MUST NOT be checked against the names of existing profiles.

#### Scenario: Profile created from the custom records

- **GIVEN** the preview lists `10.0.0.5 api.local` and `10.0.0.6 old.local` tagged "disabled"
- **AND** the system component is installed
- **WHEN** the user types "  Work  " as the name and chooses "Continue"
- **THEN** the wizard closes and is completed
- **AND** an active profile "Work" follows Default, holding `10.0.0.5 api.local` enabled and `10.0.0.6 old.local` disabled

#### Scenario: Name equal to the Default profile

- **GIVEN** the wizard is on the preview step
- **WHEN** the user types "Default" as the name and chooses "Continue"
- **THEN** a second profile named "Default", editable and active, appears after the read-only Default

### Requirement: Removing custom lines from outside the block

The write that follows adoption SHALL rewrite the managed block from the active profiles and, outside the block, SHALL remove every line, active or commented out, that starts with a valid IP followed by hostnames none of which, paired with that IP, is a system entry. A line mixing system entries with other hostnames SHALL keep only the system hostnames, its comment mark and its trailing comment. Comment lines, blank lines, lines that do not start with a valid IP and the lines inside the block MUST be kept as they are. The removal SHALL work on /etc/hosts as it is at that moment, not on the records shown in the preview, so a line that was not adopted can still be removed.

#### Scenario: Custom lines move into the block

- **GIVEN** outside the managed block /etc/hosts holds a comment line, `127.0.0.1 localhost`, a blank line, `10.0.0.5 api.local` and `# 10.0.0.6 old.local`
- **AND** the system component is installed
- **WHEN** the user adopts the records as profile "Imported"
- **THEN** `10.0.0.5 api.local` and `# 10.0.0.6 old.local` no longer appear outside the managed block
- **AND** the comment line, `127.0.0.1 localhost` and the blank line stay where they were
- **AND** the managed block holds profile "Imported" with `10.0.0.5 api.local` and `# 10.0.0.6 old.local`

#### Scenario: Mixed line keeps its system hostname

- **GIVEN** outside the managed block /etc/hosts holds `127.0.0.1 localhost myapp.local # dev`
- **AND** the system component is installed
- **WHEN** the user adopts the records
- **THEN** the line becomes `127.0.0.1 localhost # dev`
- **AND** `127.0.0.1 myapp.local` is in the new profile and in the managed block

#### Scenario: Line with an invalid hostname is lost

- **GIVEN** outside the managed block /etc/hosts holds `10.0.0.5 api.local` and `10.0.0.7 my_service.local`
- **AND** the system component is installed
- **WHEN** the user adopts the records
- **THEN** the new profile holds only `10.0.0.5 api.local`
- **AND** the line `10.0.0.7 my_service.local` is removed from /etc/hosts and kept nowhere

#### Scenario: Line added while the wizard was open is lost

- **GIVEN** the wizard opened when /etc/hosts held `10.0.0.5 api.local` outside the managed block
- **AND** `10.0.0.8 late.local` was added outside the block while the wizard was open
- **AND** the system component is installed
- **WHEN** the user adopts the records
- **THEN** the new profile holds only `10.0.0.5 api.local`
- **AND** the line `10.0.0.8 late.local` is removed from /etc/hosts and kept nowhere

### Requirement: Adoption when the write does not go through

The new profile SHALL be created and the wizard marked completed before the write is attempted. When the system component is missing at that moment, Host Flow SHALL ask to install it ([privileged-helper](privileged-helper.md)) and MUST NOT remove any line from /etc/hosts. The write that follows the installation, the one started by Retry in the write-error alert after a failed adoption write, and every later write are normal writes that keep the lines outside the block ([hosts-file-sync](hosts-file-sync.md)): the adopted records end up in /etc/hosts twice, outside the block and inside it, and the wizard is not shown again to remove them.

#### Scenario: System component missing at adoption

- **GIVEN** the system component is not installed
- **AND** /etc/hosts holds `10.0.0.5 api.local` outside the managed block
- **WHEN** the user chooses "Continue" on the preview
- **THEN** the wizard closes and is completed, with the new profile created
- **AND** Host Flow asks to install the system component
- **AND** /etc/hosts is not changed

#### Scenario: Records duplicated after installing the component

- **GIVEN** the records were adopted while the system component was missing
- **AND** /etc/hosts holds `10.0.0.5 api.local` outside the managed block
- **WHEN** the user installs the system component from the prompt
- **THEN** `10.0.0.5 api.local` stays outside the managed block
- **AND** the managed block also holds `10.0.0.5 api.local` under the new profile

#### Scenario: Records duplicated after Retry

- **GIVEN** the write that followed adoption failed and the write-error alert is shown
- **AND** /etc/hosts holds `10.0.0.5 api.local` outside the managed block
- **WHEN** the user chooses Retry and the write succeeds
- **THEN** `10.0.0.5 api.local` stays outside the managed block
- **AND** the managed block also holds `10.0.0.5 api.local` under the new profile

## States

```mermaid
stateDiagram-v2
    [*] --> Pending: custom records outside the block, no user profile
    Pending --> Welcome: main window opens
    Welcome --> Preview: Continue
    Preview --> Welcome: Back
    Welcome --> Pending: quit without choosing
    Preview --> Pending: quit without choosing
    Welcome --> Completed: Start empty confirmed
    Welcome --> Completed: JSON import confirmed
    Preview --> Completed: Continue, records adopted
    Completed --> [*]
```
