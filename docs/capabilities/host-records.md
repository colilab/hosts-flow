# Capability: host-records

## Purpose

Inside a profile, the user lists, adds, edits, enables, disables, deletes, searches, sorts and moves host records, each an IP address paired with a hostname. What these records become in `/etc/hosts` is described in [hosts-file-sync](hosts-file-sync.md), the profiles that hold them in [profile-management](profile-management.md), and the export of a profile's records in [import-export](import-export.md).

## Requirements

### Requirement: Records table

The detail area of the selected profile SHALL list its records in a table with three columns: an enabled switch, the IP address and the hostname. A disabled record MUST stay in the table, shown dimmed. The table SHALL allow selecting several records at once, and every action of the context menu MUST act on the records it was opened on.

#### Scenario: Disabled record stays visible

- **GIVEN** a profile with the enabled record `127.0.0.1 app.local` and the disabled record `127.0.0.1 old.local`
- **WHEN** the user selects the profile
- **THEN** both records appear in the table
- **AND** `old.local` and its IP are shown dimmed with its switch off

#### Scenario: Several records selected

- **GIVEN** a profile with three records
- **WHEN** the user selects two of them with Command-click and opens the context menu
- **THEN** the actions of the menu apply to both selected records

### Requirement: Empty and no-result states

A profile without records SHALL show the "No records" state with the hint "Add a host record for this profile." in place of the table. When a search matches no record of a profile that has records, the detail area SHALL show the system's no-results state for the searched text in place of the table.

#### Scenario: Profile without records

- **GIVEN** a profile with no records
- **WHEN** the user selects it
- **THEN** the detail area shows "No records" and "Add a host record for this profile."

#### Scenario: Search without results

- **GIVEN** a profile whose records contain no `staging`
- **WHEN** the user searches `staging`
- **THEN** the table is replaced by a no-results message for `staging`

### Requirement: Searching records

The search field, with the prompt "Search IP or hostname", SHALL keep in the table only the records whose hostname or IP address contains the searched text, ignoring case. Searching MUST only filter what is shown: it SHALL NOT change any record nor what is written to `/etc/hosts`.

#### Scenario: Match on part of the hostname, any case

- **GIVEN** a profile with the records `127.0.0.1 API.local` and `127.0.0.1 web.local`
- **WHEN** the user searches `api`
- **THEN** only `API.local` remains in the table

#### Scenario: Match on the IP address

- **GIVEN** a profile with the records `10.0.0.5 db.local` and `127.0.0.1 web.local`
- **WHEN** the user searches `10.0`
- **THEN** only `db.local` remains in the table

### Requirement: Sorting records

Clicking the IP or Hostname column header SHALL sort the table by that column, ascending or descending. Sorting MUST change only the order shown on screen: it SHALL NOT be saved and SHALL NOT change the order of the lines written to `/etc/hosts`.

#### Scenario: Sort by hostname

- **GIVEN** a profile with the records `b.local` and `a.local`, in this order
- **WHEN** the user clicks the Hostname column header
- **THEN** the table shows `a.local` before `b.local`
- **AND** the lines of `/etc/hosts` keep their order

### Requirement: Adding a record

The "Add record" button SHALL open the "New record" sheet with an IP address field and a Hostname field. The validation message MUST appear only once at least one field holds text, and "Add" MUST stay disabled while the values are invalid. On "Add" the values SHALL be saved without leading and trailing spaces, the new record SHALL be enabled, and a rewrite of `/etc/hosts` SHALL be scheduled as [hosts-file-sync](hosts-file-sync.md) describes. "Cancel" SHALL close the sheet without adding anything.

#### Scenario: Valid record added

- **GIVEN** the "New record" sheet of a profile
- **WHEN** the user types ` 127.0.0.1 ` and `app.local` and presses "Add"
- **THEN** the profile holds the enabled record `127.0.0.1 app.local`
- **AND** a rewrite of `/etc/hosts` is scheduled

#### Scenario: Empty sheet

- **GIVEN** the "New record" sheet just opened
- **WHEN** both fields are still empty
- **THEN** no validation message is shown
- **AND** "Add" is disabled

#### Scenario: Invalid value typed

- **GIVEN** the "New record" sheet
- **WHEN** the user types `999.1.1.1` in the IP address field
- **THEN** "Invalid IP address (IPv4 or IPv6 expected)." is shown
- **AND** "Add" is disabled

### Requirement: Editing a record

The "Edit" item of the context menu SHALL be offered only when the menu is opened on exactly one record, and SHALL open the "Edit record" sheet filled with the record's IP address and hostname. The validation message MUST be shown whenever the values are invalid, and "Save" MUST stay disabled meanwhile. On "Save" the values SHALL be stored without leading and trailing spaces, the enabled state of the record SHALL NOT change, and a rewrite of `/etc/hosts` SHALL be scheduled. "Cancel" SHALL leave the record unchanged.

#### Scenario: Hostname changed

- **GIVEN** the record `127.0.0.1 app.local`
- **WHEN** the user chooses "Edit", changes the hostname to `api.local` and presses "Save"
- **THEN** the record becomes `127.0.0.1 api.local`
- **AND** a rewrite of `/etc/hosts` is scheduled

#### Scenario: Several records selected

- **GIVEN** two selected records
- **WHEN** the user opens the context menu on them
- **THEN** no "Edit" item is offered

#### Scenario: Edit cancelled

- **GIVEN** the "Edit record" sheet of `127.0.0.1 app.local` with the hostname changed to `api.local`
- **WHEN** the user presses "Cancel"
- **THEN** the record stays `127.0.0.1 app.local`

### Requirement: Record validation

The add and edit sheets SHALL accept a record only when, after removing leading and trailing spaces, the IP address is a valid IPv4 or IPv6 address and the hostname is 1 to 253 characters made of dot-separated labels of ASCII letters and digits, each label at most 63 characters, with hyphens allowed only inside a label. Underscores, wildcards, a trailing dot and empty labels MUST be rejected. The checks SHALL run in this order and show only the first failing message: "IP address cannot be empty.", "Invalid IP address (IPv4 or IPv6 expected).", "Hostname cannot be empty.", "Invalid hostname.". A record identical to an existing one MUST NOT be refused: it is flagged by the duplicate-pair warning instead.

#### Scenario: IPv6 address accepted

- **WHEN** the user enters `::1` and `localhost`
- **THEN** no validation message is shown

#### Scenario: Hostname with an underscore

- **WHEN** the user enters `127.0.0.1` and `my_app.local`
- **THEN** "Invalid hostname." is shown

#### Scenario: Wildcard hostname

- **WHEN** the user enters `127.0.0.1` and `*.local`
- **THEN** "Invalid hostname." is shown

#### Scenario: Label starting with a hyphen

- **WHEN** the user enters `127.0.0.1` and `-app.local`
- **THEN** "Invalid hostname." is shown

#### Scenario: IP missing with a hostname typed

- **WHEN** the user leaves the IP address empty and types `app.local`
- **THEN** "IP address cannot be empty." is shown

#### Scenario: Both values invalid

- **WHEN** the user enters `abc` and `my_app`
- **THEN** only "Invalid IP address (IPv4 or IPv6 expected)." is shown

#### Scenario: Pair already in the profile

- **GIVEN** a profile holding `127.0.0.1 app.local`
- **WHEN** the user adds `127.0.0.1 app.local` again
- **THEN** the record is added

### Requirement: Enabling and disabling a record

The switch of a record SHALL enable or disable it on the spot, without a confirmation, and SHALL schedule a rewrite of `/etc/hosts`; how a disabled record appears in the file is described in [hosts-file-sync](hosts-file-sync.md).

#### Scenario: Record disabled

- **GIVEN** the enabled record `127.0.0.1 app.local`
- **WHEN** the user turns its switch off
- **THEN** the record is shown dimmed
- **AND** a rewrite of `/etc/hosts` is scheduled

### Requirement: Deleting records

"Delete" in the context menu, or the Delete key on the selection, SHALL delete all the records concerned at once, without a confirmation, and SHALL schedule a rewrite of `/etc/hosts`.

#### Scenario: Several records deleted with the Delete key

- **GIVEN** three selected records
- **WHEN** the user presses the Delete key
- **THEN** the three records are removed from the profile without any confirmation
- **AND** a rewrite of `/etc/hosts` is scheduled

#### Scenario: Record deleted from the context menu

- **GIVEN** the record `127.0.0.1 app.local`
- **WHEN** the user chooses "Delete" from its context menu
- **THEN** the record is removed from the profile

### Requirement: Moving records with the context menu

The "Move to" submenu of the context menu SHALL list, in sidebar order, every profile other than the current one that is not the Default profile, and choosing one SHALL move the records concerned to it, keeping their enabled state, then schedule a rewrite of `/etc/hosts`. The submenu MUST be disabled when no such profile exists. After the move the selection SHALL be cleared.

#### Scenario: Records moved to another profile

- **GIVEN** the profiles Default, "Dev" and "Test", with "Dev" selected
- **AND** two records of "Dev" selected
- **WHEN** the user chooses "Move to" and then "Test"
- **THEN** the two records belong to "Test" and no longer appear in "Dev"
- **AND** a rewrite of `/etc/hosts` is scheduled

#### Scenario: No other profile to move to

- **GIVEN** the profiles Default and "Dev" only, with "Dev" selected
- **WHEN** the user opens the context menu on a record of "Dev"
- **THEN** "Move to" is disabled

### Requirement: Moving records by drag and drop

Dragging records from the table onto a profile of the sidebar SHALL move them to that profile, keeping their enabled state, and schedule a rewrite of `/etc/hosts`. While the dragged records hover a profile that accepts them, its row SHALL be highlighted. The Default profile MUST NOT accept a drop. Records that already belong to the destination SHALL be skipped, and when no record is moved nothing SHALL be written.

#### Scenario: Record dropped on another profile

- **GIVEN** the record `127.0.0.1 app.local` in "Dev" and a profile "Test"
- **WHEN** the user drags the record onto "Test" in the sidebar
- **THEN** the record belongs to "Test"
- **AND** a rewrite of `/etc/hosts` is scheduled

#### Scenario: Drop on the Default profile

- **GIVEN** a record of "Dev"
- **WHEN** the user drags it onto the Default profile in the sidebar
- **THEN** the Default profile is not highlighted and the record stays in "Dev"

#### Scenario: Drop on the record's own profile

- **GIVEN** a record of "Dev"
- **WHEN** the user drags it onto "Dev" in the sidebar
- **THEN** the record stays in "Dev"
- **AND** no rewrite of `/etc/hosts` is scheduled

### Requirement: Duplicate-pair warning

A record SHALL show an orange warning triangle after its hostname, with the tooltip "Duplicate record — same IP/hostname pair appears multiple times", when its IP address and hostname, compared ignoring case, appear more than once among all the records of the shown profile, enabled or not, plus the enabled records of the other active profiles, the Default profile included. The warning MUST NOT block any action.

#### Scenario: Same pair twice in the profile

- **GIVEN** a profile holding `127.0.0.1 app.local` and `127.0.0.1 APP.local`
- **WHEN** the user selects it
- **THEN** both records show the warning triangle

#### Scenario: Same pair in another active profile

- **GIVEN** the profile "Dev" holding `127.0.0.1 app.local`
- **AND** the active profile "Test" holding the same pair, enabled
- **WHEN** the user selects "Dev"
- **THEN** the record of "Dev" shows the warning triangle

#### Scenario: Pair disabled in another profile

- **GIVEN** the profile "Dev" holding `127.0.0.1 app.local`
- **AND** the active profile "Test" holding the same pair, disabled
- **WHEN** the user selects "Dev"
- **THEN** the record of "Dev" shows no warning triangle

#### Scenario: Pair in an inactive profile

- **GIVEN** the profile "Dev" holding `127.0.0.1 app.local`
- **AND** the inactive profile "Test" holding the same pair, enabled
- **WHEN** the user selects "Dev"
- **THEN** the record of "Dev" shows no warning triangle

#### Scenario: Pair already among the system entries

- **GIVEN** the Default profile holding the enabled record `127.0.0.1 localhost`
- **WHEN** the user adds `127.0.0.1 localhost` to the profile "Dev"
- **THEN** the new record of "Dev" shows the warning triangle

### Requirement: Records of the Default profile are read-only

The records of the Default profile SHALL be shown but MUST NOT be changed from the table: "Add record" is disabled with the tooltip "System profile — duplicate to edit", the record switches are disabled, "Edit" and "Delete" in the context menu are disabled, "Move to" is not offered, the Delete key does nothing and the rows cannot be dragged. Why the Default profile is read-only and how to get an editable copy is described in [profile-management](profile-management.md).

#### Scenario: Default profile selected

- **WHEN** the user selects the Default profile
- **THEN** its records are listed with their switches disabled
- **AND** "Add record" is disabled

#### Scenario: Context menu on a system record

- **GIVEN** the Default profile selected
- **WHEN** the user opens the context menu on one of its records
- **THEN** "Edit" and "Delete" are disabled and no "Move to" is offered

#### Scenario: Delete key on a system record

- **GIVEN** a record of the Default profile selected
- **WHEN** the user presses the Delete key
- **THEN** the record stays in the Default profile
