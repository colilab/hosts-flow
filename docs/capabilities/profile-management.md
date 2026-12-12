# Capability: profile-management

## Purpose

Host Flow groups host records into named profiles that the user creates, renames, duplicates, reorders, deletes and switches on or off. A read-only Default profile always heads the list and mirrors the system entries of `/etc/hosts`; what the active profiles become inside the file is described in [hosts-file-sync](hosts-file-sync.md), and the records of a profile in [host-records](host-records.md).

## Requirements

### Requirement: Default profile seeded at first launch

When Host Flow starts and no profile exists yet, Host Flow SHALL create one profile named "Default", first in the list, read-only and active. Its records SHALL be the system entries found in `/etc/hosts` outside the managed block (`127.0.0.1 localhost`, `255.255.255.255 broadcasthost`, `::1 localhost`), each enabled or disabled as it is in the file; no other line of the file SHALL become a record of Default. When `/etc/hosts` cannot be read, Default SHALL be created with no records. The seed MUST NOT run again once any profile exists.

#### Scenario: First launch with a standard hosts file

- **GIVEN** no profile exists
- **AND** `/etc/hosts` holds `127.0.0.1 localhost`, `255.255.255.255 broadcasthost`, `::1 localhost` and a custom line `10.0.0.5 api.local`
- **WHEN** Host Flow starts
- **THEN** the sidebar shows only "Default", active, with a lock icon
- **AND** Default holds the three system entries, enabled, and not `10.0.0.5 api.local`

#### Scenario: Commented system entry

- **GIVEN** no profile exists
- **AND** `/etc/hosts` holds `# ::1 localhost` outside the managed block
- **WHEN** Host Flow starts
- **THEN** Default holds `::1 localhost` as a disabled record

#### Scenario: Hosts file not readable

- **GIVEN** no profile exists
- **AND** `/etc/hosts` cannot be read
- **WHEN** Host Flow starts
- **THEN** Default is created with no records

#### Scenario: Profiles already exist

- **GIVEN** at least one profile exists
- **WHEN** Host Flow starts
- **THEN** no profile is created

### Requirement: Read-only Default profile

The Default profile SHALL be shown with a lock icon and the tooltip "System profile — duplicate to edit". Its activation switch in the sidebar and in the detail header SHALL be disabled, and its context menu SHALL disable Rename, Delete and Activate/Deactivate while keeping Duplicate enabled. Default MUST NOT be moved, renamed, deleted or switched on or off by the user; the only way to change its content is to duplicate it into an editable profile. Its records are never written into the managed block of `/etc/hosts`, as [hosts-file-sync](hosts-file-sync.md) describes.

#### Scenario: Context menu on Default

- **WHEN** the user opens the context menu of Default in the sidebar
- **THEN** Rename, Delete and Activate/Deactivate are disabled
- **AND** Duplicate is enabled

#### Scenario: Switch of Default

- **GIVEN** Default is shown as active
- **WHEN** the user clicks its switch in the sidebar or in the detail header
- **THEN** nothing changes

#### Scenario: Hover on Default

- **WHEN** the user hovers the Default row in the sidebar
- **THEN** the tooltip "System profile — duplicate to edit" appears

#### Scenario: Delete key on Default

- **GIVEN** Default is selected in the sidebar
- **WHEN** the user presses the Delete key
- **THEN** no confirmation appears and Default stays

### Requirement: Profile creation

The "New profile" button at the bottom of the sidebar SHALL open the "New profile" sheet with a "Profile name" field. The name SHALL be trimmed of leading and trailing spaces and MUST be non-empty and different, ignoring case, from the name of every existing profile, Default included. While the name is taken the sheet SHALL show "A profile with this name already exists." and Create SHALL stay disabled; while it is empty Create SHALL stay disabled with no message. Create, or Return on a valid name, SHALL add the profile inactive and with no records at the end of the list and select it; creating a profile MUST NOT write `/etc/hosts`. Cancel SHALL close the sheet without creating anything.

#### Scenario: Valid name

- **GIVEN** the profiles "Default" and "Dev" exist
- **WHEN** the user types `  Staging ` in the "New profile" sheet and clicks Create
- **THEN** a profile "Staging" appears last in the sidebar, inactive and with no records
- **AND** "Staging" is selected

#### Scenario: Name taken ignoring case

- **GIVEN** a profile "Dev" exists
- **WHEN** the user types `dev` in the "New profile" sheet
- **THEN** the sheet shows "A profile with this name already exists."
- **AND** Create is disabled

#### Scenario: Name of the Default profile

- **WHEN** the user types `default` in the "New profile" sheet
- **THEN** the sheet shows "A profile with this name already exists."
- **AND** Create is disabled

#### Scenario: Empty name

- **WHEN** the "New profile" sheet holds only spaces
- **THEN** Create is disabled and no message is shown

### Requirement: Inline profile rename

Rename in the context menu of an editable profile SHALL turn its sidebar row into a text field holding the current name. Return or moving the focus away SHALL commit the name trimmed of leading and trailing spaces; Esc SHALL cancel. An empty name, or one equal to the current name, SHALL leave the profile unchanged. A name that differs from the current one only in case SHALL be accepted. A name equal, ignoring case, to another profile's name MUST NOT be applied: the edit is cancelled with no message. The same holds for a name that mimics a marker of the managed block. Renaming an active profile SHALL rewrite /etc/hosts through the debounced write that follows every change, so that the block carries the new name. Renaming an inactive profile MUST NOT write /etc/hosts.

#### Scenario: Rename committed

- **GIVEN** a profile "Dev"
- **WHEN** the user chooses Rename, types `Development` and presses Return
- **THEN** the sidebar shows "Development"

#### Scenario: Rename cancelled with Esc

- **GIVEN** a profile "Dev" being renamed to `Development`
- **WHEN** the user presses Esc
- **THEN** the sidebar shows "Dev"

#### Scenario: Empty name

- **GIVEN** a profile "Dev" being renamed
- **WHEN** the user clears the field and presses Return
- **THEN** the sidebar shows "Dev"

#### Scenario: Change of case only

- **GIVEN** a profile "dev"
- **WHEN** the user renames it to `Dev`
- **THEN** the sidebar shows "Dev"

#### Scenario: Name taken by another profile

- **GIVEN** the profiles "Dev" and "Staging"
- **WHEN** the user renames "Staging" to `dev` and presses Return
- **THEN** the sidebar shows "Staging"
- **AND** no message tells the user why the name was refused

#### Scenario: Name that mimics a marker

- **GIVEN** a profile "Dev"
- **WHEN** the user renames it to `host flow end` and presses Return
- **THEN** the sidebar shows "Dev"

#### Scenario: Rename of an active profile

- **GIVEN** an active profile "Dev" written in the managed block of /etc/hosts
- **WHEN** the user renames it to `Development`
- **THEN** after the debounced write the block holds `# --- Development ---` and no longer `# --- Dev ---`

#### Scenario: Rename of an inactive profile

- **GIVEN** an inactive profile "Prod"
- **WHEN** the user renames it to `Production`
- **THEN** /etc/hosts is not written

### Requirement: Profile duplication

Duplicate in the context menu of any profile, Default included, SHALL create an editable, inactive copy at the end of the list and select it. The copy SHALL hold a copy of every record of the source with its enabled state. Its name SHALL be "<name> (copy)", or "<name> (copy N)" with the smallest N from 2 that gives a name not used, ignoring case, by any profile. Duplicating MUST NOT change the source profile.

#### Scenario: Duplicate of an editable profile

- **GIVEN** a profile "Dev" with one enabled and one disabled record
- **WHEN** the user chooses Duplicate on "Dev"
- **THEN** a profile "Dev (copy)" appears last, inactive and selected
- **AND** it holds the same two records, one enabled and one disabled

#### Scenario: Name already used

- **GIVEN** the profiles "Dev" and "Dev (copy)"
- **WHEN** the user chooses Duplicate on "Dev"
- **THEN** the new profile is named "Dev (copy 2)"

#### Scenario: Duplicate of Default

- **WHEN** the user chooses Duplicate on Default
- **THEN** a profile "Default (copy)" appears with the records of Default
- **AND** it has no lock icon and can be renamed, deleted, switched on and edited

### Requirement: Profile deletion

Delete in the context menu of an editable profile, or the Delete key while an editable profile is selected in the sidebar, SHALL ask for confirmation with the title `Delete profile "<name>"?` and the message "This action cannot be undone. All associated records will be removed.". Delete in the confirmation SHALL remove the profile together with all its records and rewrite `/etc/hosts`; Cancel SHALL keep it. After the deletion the selection SHALL move to the profile that followed the deleted one in the list or, when it was last, to the one before it.

#### Scenario: Deletion confirmed

- **GIVEN** an active profile "Dev" with records, between "Default" and "Staging"
- **WHEN** the user chooses Delete on "Dev" and confirms
- **THEN** "Dev" and its records are gone
- **AND** "Staging" is selected
- **AND** `/etc/hosts` is rewritten without the records of "Dev"

#### Scenario: Last profile deleted

- **GIVEN** the profiles "Default", "Dev" and "Staging", in this order
- **WHEN** the user deletes "Staging" and confirms
- **THEN** "Dev" is selected

#### Scenario: Deletion cancelled

- **WHEN** the user chooses Delete on "Dev" and then Cancel
- **THEN** "Dev" and its records stay

#### Scenario: Deleting a profile that is not selected

- **GIVEN** the profiles "Default", "Dev", "QA" and "Staging", with "Dev" selected
- **WHEN** the user chooses Delete on "QA" from its context menu and confirms
- **THEN** "Staging" is selected instead of "Dev"

### Requirement: Profile order

The user SHALL reorder editable profiles by dragging them in the sidebar. Default MUST stay first: its row cannot be dragged and a drop above it is refused. A new order SHALL be kept across launches and SHALL rewrite `/etc/hosts`, because the order of the profiles is the order of their sections in the managed block, as [hosts-file-sync](hosts-file-sync.md) describes.

#### Scenario: Profile moved

- **GIVEN** the profiles "Default", "Dev" and "Staging", in this order
- **WHEN** the user drags "Staging" between "Default" and "Dev"
- **THEN** the order is "Default", "Staging", "Dev"
- **AND** `/etc/hosts` is rewritten with the section of "Staging" before the one of "Dev"

#### Scenario: Drop above Default

- **WHEN** the user drags "Dev" above "Default"
- **THEN** the order does not change

#### Scenario: Dragging Default

- **WHEN** the user tries to drag "Default"
- **THEN** the row does not move

### Requirement: Profile activation

An editable profile SHALL be switched on or off from its switch in the sidebar, from the "Profile active" switch in the detail header and from Activate/Deactivate in its context menu; the menu bar offers the same toggle, as [menu-bar](menu-bar.md) describes. Any number of profiles can be active at the same time: switching one on MUST NOT switch off the others. Every change of the active state SHALL rewrite `/etc/hosts`, after the short delay described in [hosts-file-sync](hosts-file-sync.md).

#### Scenario: Switch on from the sidebar

- **GIVEN** an inactive profile "Dev" and an active profile "Staging"
- **WHEN** the user turns on the switch of "Dev" in the sidebar
- **THEN** "Dev" and "Staging" are both active
- **AND** `/etc/hosts` is rewritten with the records of both

#### Scenario: Switch off from the detail header

- **GIVEN** the active profile "Dev" is selected
- **WHEN** the user turns off "Profile active" in the detail header
- **THEN** "Dev" is inactive and its sidebar switch is off
- **AND** `/etc/hosts` is rewritten without the records of "Dev"

#### Scenario: Context menu label

- **GIVEN** an active profile "Dev"
- **WHEN** the user opens its context menu
- **THEN** it offers Deactivate
- **AND** choosing it makes "Dev" inactive

### Requirement: Profile selection

The sidebar SHALL select one profile at a time, and the detail area SHALL show the records of the selected profile. When the main window opens with nothing selected, the first profile of the list, Default, SHALL be selected. When no profile is selected, the detail area SHALL show "Select a profile" with "Pick a profile from the sidebar or create a new one.".

#### Scenario: Window opened

- **WHEN** the main window opens
- **THEN** Default is selected and its records are shown

#### Scenario: Selecting another profile

- **WHEN** the user clicks "Dev" in the sidebar
- **THEN** "Dev" is highlighted and the detail area shows its records

#### Scenario: Nothing selected

- **WHEN** no profile is selected in the sidebar
- **THEN** the detail area shows "Select a profile"

### Requirement: Names that mimic a marker

A profile name MUST NOT be accepted when its header line in the managed block, `# --- <name> ---`, would equal a marker of the block ignoring case, that is when the name is "Host Flow Start" or "Host Flow End" written in any case. The "New profile" sheet, the sheet that imports a hosts file and the "Profile name" field of the preview step of the first-run wizard SHALL show "This name is reserved by Host Flow." under the field. With that name the confirm button SHALL stay disabled. A name that contains those words but does not equal a marker SHALL be accepted.

#### Scenario: New profile

- **WHEN** the user types `Host Flow End` in the "New profile" sheet
- **THEN** the sheet shows "This name is reserved by Host Flow."
- **AND** Create is disabled

#### Scenario: Import from a hosts file

- **WHEN** the user types `host flow start` as the name in the sheet that imports a hosts file
- **THEN** the sheet shows "This name is reserved by Host Flow."
- **AND** Import is disabled

#### Scenario: First-run wizard

- **WHEN** the user types `Host Flow End` in "Profile name" in the preview step of the wizard
- **THEN** the step shows "This name is reserved by Host Flow."
- **AND** Continue is disabled

#### Scenario: Similar name

- **WHEN** the user types `Host Flow Ending` in the "New profile" sheet
- **THEN** no message appears and Create is enabled
