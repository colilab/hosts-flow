# Capability: import-export

## Purpose

The user moves profiles in and out of Host Flow as hosts-format text or as a JSON archive. An import only creates profiles, which arrive inactive and with their records validated: what then reaches `/etc/hosts` is described in [hosts-file-sync](hosts-file-sync.md), and the import offered by the first-run wizard in [first-run-onboarding](first-run-onboarding.md).

## Requirements

### Requirement: Export a profile as hosts text

The detail of a user profile SHALL offer an "Export" menu with "Copy to clipboard" and "Save to file…"; the menu MUST be disabled for the read-only Default profile. The exported text SHALL be a `# <profile name>` line followed by one `<ip> <hostname>` line per record of the profile, a disabled record written as `# <ip> <hostname>`, and SHALL end with a newline; it holds every record whether the profile is active or not. "Save to file…" SHALL propose as file name the profile name in lower case, with every space replaced by `-`, followed by `.hosts`. A successful copy or save SHALL show "Copied" or "Saved" for 1.5 seconds; a save that fails SHALL show the "Failed to save file" alert with the system's reason.

#### Scenario: Copy a profile with a disabled record

- **GIVEN** the inactive profile "Dev Tools" with the enabled record `127.0.0.1 api.local` and the disabled record `10.0.0.5 db.local`
- **WHEN** the user picks "Copy to clipboard" from its "Export" menu
- **THEN** the clipboard holds the lines `# Dev Tools`, `127.0.0.1 api.local` and `# 10.0.0.5 db.local`, followed by a newline
- **AND** "Copied" appears for 1.5 seconds

#### Scenario: Proposed file name

- **GIVEN** the profile "Dev Tools"
- **WHEN** the user picks "Save to file…"
- **THEN** the save panel proposes `dev-tools.hosts`

#### Scenario: Default cannot be exported

- **GIVEN** the Default profile is selected
- **WHEN** the user opens its detail
- **THEN** the "Export" menu is disabled

#### Scenario: Save fails

- **GIVEN** the user picked a destination that cannot be written
- **WHEN** the save runs
- **THEN** the "Failed to save file" alert shows the system's reason
- **AND** "Saved" does not appear

### Requirement: Read a hosts file for import

Settings → Advanced → "Import…" → "From hosts file…" SHALL let the user pick any file, with or without an extension, so that a copy of `/etc/hosts` can be picked as it is. Every line of the file SHALL be read, the lines inside a Host Flow managed block included. A line SHALL give records only when its first word is a valid IPv4 or IPv6 address followed by at least one hostname: each valid hostname on the line SHALL become a record of its own, invalid hostnames SHALL be skipped, a line commented with a leading `#` SHALL give disabled records, and the text after a further `#` on the line SHALL be ignored. Repeated lines SHALL give repeated records. A file that cannot be read as UTF-8 text SHALL show the "Failed to import" alert with "Could not read file: <reason>", and a file without any valid record SHALL show it with "No valid records found in the selected file."; in both cases no preview opens.

#### Scenario: Line with several hostnames and a trailing comment

- **WHEN** the picked file holds the line `127.0.0.1 app.local api.local # dev`
- **THEN** the preview lists the enabled records `127.0.0.1 app.local` and `127.0.0.1 api.local`
- **AND** the text `dev` is not part of any record

#### Scenario: Commented host line

- **WHEN** the picked file holds the line `# 10.0.0.5 db.local`
- **THEN** the preview lists `10.0.0.5 db.local` as a disabled record

#### Scenario: Invalid entries are skipped

- **GIVEN** a file holding the lines `999.1.1.1 bad.local`, `127.0.0.1 ok.local bad_host!` and `# just a comment`
- **WHEN** the user picks it
- **THEN** the preview lists only `127.0.0.1 ok.local`

#### Scenario: Lines of the managed block and system entries are read too

- **GIVEN** a copy of `/etc/hosts` holding `127.0.0.1 localhost` outside the managed block and `127.0.0.1 api.local` inside it
- **WHEN** the user picks it
- **THEN** the preview lists both `127.0.0.1 localhost` and `127.0.0.1 api.local`

#### Scenario: No valid record

- **GIVEN** a file holding only comments and blank lines
- **WHEN** the user picks it
- **THEN** the "Failed to import" alert shows "No valid records found in the selected file."
- **AND** no preview opens

### Requirement: Create a profile from a hosts file

After a hosts file is read, the "Import profile" preview SHALL show an editable name, the number of records and a table with the IP, hostname and enabled state of every record. The name SHALL start as the file name without its extension. "Import" MUST stay disabled while the name, trimmed of spaces, is empty or equals, ignoring case, the name of an existing profile, Default included; the second case SHALL show "A profile with this name already exists.". "Import" SHALL create a new inactive profile at the end of the list holding the previewed records with their enabled state, and SHALL show "Imported" for 1.5 seconds; "Cancel" SHALL create nothing.

#### Scenario: Import a hosts file

- **GIVEN** the file `staging.hosts` with three valid records
- **WHEN** the user picks it and confirms "Import" in the preview
- **THEN** the profile "staging" with those three records appears last in the sidebar
- **AND** it is inactive
- **AND** "Imported" appears for 1.5 seconds

#### Scenario: Suggested name already taken

- **GIVEN** a profile named "Staging" exists
- **WHEN** the user picks the file `staging.hosts`
- **THEN** the preview proposes "staging" and shows "A profile with this name already exists."
- **AND** "Import" stays disabled until the name is changed

#### Scenario: File without extension

- **WHEN** the user picks a copy of `/etc/hosts` named `hosts`
- **THEN** the preview proposes the name "hosts"

### Requirement: Export all profiles to a JSON archive

"Export…" in Settings → Advanced SHALL save a JSON archive holding every user profile, in sidebar order, with its records; the read-only Default profile MUST NOT be included. The save panel SHALL propose `hostflow-export-<YYYY-MM-DD>.json` with the current date. The archive SHALL be pretty-printed with its keys in alphabetical order. A successful save SHALL show "Exported" for 1.5 seconds; a failure SHALL show the "Failed to export" alert with the system's reason.

#### Scenario: Export the user profiles

- **GIVEN** the sidebar shows Default, "Dev" and "Staging" in this order
- **WHEN** the user clicks "Export…" and saves
- **THEN** the archive lists "Dev" then "Staging" with their records
- **AND** Default is not in it
- **AND** "Exported" appears for 1.5 seconds

#### Scenario: Only Default exists

- **GIVEN** there is no user profile
- **WHEN** the user exports
- **THEN** the archive holds an empty `profiles` list

#### Scenario: Proposed file name

- **GIVEN** the current date is 3 March 2027
- **WHEN** the user clicks "Export…"
- **THEN** the save panel proposes `hostflow-export-2027-03-03.json`

### Requirement: JSON archive format

The archive SHALL be an object with `version` and `profiles`; each profile SHALL carry `name`, `order` and `records`, and each record `ip`, `hostname` and `isEnabled`. The only supported `version` is 1. The archive MUST NOT carry whether a profile is active or read-only, so that an imported profile always arrives inactive and editable; any other key SHALL be ignored on import.

#### Scenario: Active state does not travel

- **GIVEN** an archive exported while "Dev" was active
- **WHEN** the user imports it with Replace
- **THEN** the imported "Dev" is inactive

#### Scenario: Extra key ignored

- **GIVEN** an archive whose profile carries `"isActive": true`
- **WHEN** the user imports it
- **THEN** the import succeeds
- **AND** the imported profile is inactive

### Requirement: Read a JSON archive for import

Settings → Advanced → "Import…" → "From JSON…" SHALL let the user pick only JSON files; the first-run wizard offers the same import ([first-run-onboarding](first-run-onboarding.md)). A file that cannot be read SHALL show the "Failed to import" alert with "Could not read file: <reason>"; an archive that cannot be decoded, lacks a key, has a `version` below 1 or holds a profile name that is empty or mimics a marker of the managed block SHALL show it with "Invalid JSON file."; a `version` above the supported one SHALL show it with "Unsupported version: <found> (max supported: 1).". A valid archive SHALL open "Import profiles from JSON" showing the number of profiles and of records that will be imported, in the singular or the plural as the number requires, and, only when records are dropped, a warning line with their number; then the mode choice Merge, selected by default, or Replace, each with its description, plus "Cancel", which imports nothing, and "Import". In Settings, a completed import, Merge or Replace, SHALL show "Imported" for 1.5 seconds.

#### Scenario: Not an archive

- **WHEN** the user picks a JSON file without the `profiles` key
- **THEN** the "Failed to import" alert shows "Invalid JSON file."

#### Scenario: Newer version

- **WHEN** the user picks an archive with `"version": 2`
- **THEN** the "Failed to import" alert shows "Unsupported version: 2 (max supported: 1)."

#### Scenario: Summary of a valid archive

- **GIVEN** an archive with two profiles holding five valid records in all
- **WHEN** the user picks it
- **THEN** the sheet shows "2 profiles, 5 records"
- **AND** it shows no warning line
- **AND** Merge is selected

#### Scenario: One profile and one record

- **WHEN** the user picks an archive with one profile holding a single valid record
- **THEN** the sheet shows "1 profile, 1 record"

#### Scenario: Dropped records in the summary

- **GIVEN** an archive with one profile, three valid records and two invalid ones
- **WHEN** the user picks it
- **THEN** the sheet shows "1 profile, 3 records" and the warning line "2 invalid records will be skipped"

### Requirement: Merge a JSON archive

Merge SHALL add every profile of the archive after the current last profile, in the order of the archive's list, and MUST ignore the `order` values of the archive; the existing profiles SHALL stay untouched. A name already used, ignoring case, by an existing profile, Default included, or by an earlier profile of the same archive SHALL become "<name> (imported)", or "<name> (imported 2)", "<name> (imported 3)" and so on when that is taken too; the suffix follows the app language.

#### Scenario: Name collision

- **GIVEN** the profile "Dev" exists
- **WHEN** the user merges an archive holding "dev"
- **THEN** the new profile is named "dev (imported)"

#### Scenario: Suffix already taken

- **GIVEN** the profiles "Dev" and "Dev (imported)" exist
- **WHEN** the user merges an archive holding "Dev"
- **THEN** the new profile is named "Dev (imported 2)"

#### Scenario: Collision with Default

- **WHEN** the user merges an archive holding a profile named "Default"
- **THEN** the new profile is named "Default (imported)"

#### Scenario: Archive order values ignored

- **GIVEN** the sidebar ends with "Staging"
- **WHEN** the user merges an archive listing "B" with `"order": 5` and then "A" with `"order": 0`
- **THEN** the sidebar shows "Staging", "B", "A" at its end

### Requirement: Replace with a JSON archive

Choosing Replace and "Import" SHALL ask "Replace all user profiles?" with "<n> existing profile(s) will be deleted. This action cannot be undone.", in the singular or the plural as the number requires, and the buttons "Cancel" and "Delete and import"; "Cancel" SHALL return to the import sheet with nothing changed. "Delete and import" SHALL delete every user profile with its records, MUST keep the read-only Default profile, and SHALL add the archive's profiles after Default in the order of the archive's list.

#### Scenario: Replace confirmed

- **GIVEN** the user profiles "Dev" and "QA"
- **WHEN** the user imports an archive holding "Prod" with Replace and confirms "Delete and import"
- **THEN** the sidebar shows Default then "Prod"
- **AND** "Dev" and "QA" are gone with their records

#### Scenario: Replace cancelled

- **GIVEN** two user profiles exist
- **WHEN** the user chooses Replace, clicks "Import" and then "Cancel" in the confirmation
- **THEN** the confirmation says "2 existing profiles will be deleted. This action cannot be undone."
- **AND** the import sheet stays open with no profile changed

#### Scenario: A single profile to delete

- **GIVEN** a single user profile exists
- **WHEN** the user chooses Replace and clicks "Import"
- **THEN** the confirmation says "1 existing profile will be deleted. This action cannot be undone."

### Requirement: Archive content validated on import

Reading a JSON archive SHALL remove leading and trailing spaces from the IP address and the hostname of every record, and SHALL drop every record whose IP address or hostname fails the validation applied to a record added by hand ([host-records](host-records.md)). Dropped records MUST NOT enter Host Flow, and the import sheet SHALL show how many they are. A profile left without records SHALL still be imported, empty. In every profile name, line breaks, tabs and every other control character SHALL become a space and leading and trailing spaces SHALL be removed; a name left empty, or whose header line in the managed block would match, ignoring case, a marker of the block (such as "Host Flow End"), SHALL make the archive rejected with "Invalid JSON file.". Repeated records MUST NOT be removed, and every valid record SHALL keep its `isEnabled`.

#### Scenario: Invalid IP dropped

- **GIVEN** an archive with the profile "Dev" holding the records `"ip": "not-an-ip"`, `"hostname": "x.local"` and `"ip": "10.0.0.1"`, `"hostname": "ok.local"`
- **WHEN** the user picks it and imports it
- **THEN** the import sheet shows "1 profile, 1 record" and "1 invalid record will be skipped"
- **AND** the imported profile "Dev" holds only `10.0.0.1 ok.local`

#### Scenario: Hostname with a line break

- **GIVEN** an archive with a record whose hostname is `"x.local\n# --- Host Flow End ---"`
- **WHEN** the user imports it and activates the profile
- **THEN** the record is not imported
- **AND** the managed block of `/etc/hosts` holds no extra line

#### Scenario: Profile name with a line break

- **GIVEN** an archive with the profile `"Dev\n10.6.6.6 evil.local"`
- **WHEN** the user imports it
- **THEN** the imported profile is named "Dev 10.6.6.6 evil.local"
- **AND** once it is activated, the managed block holds a single header line for the profile

#### Scenario: Empty profile name

- **WHEN** the user picks an archive with a profile whose name is `"  \n "`
- **THEN** the "Failed to import" alert shows "Invalid JSON file."

#### Scenario: Name that mimics a marker

- **WHEN** the user picks an archive with a profile named "Host Flow End"
- **THEN** the "Failed to import" alert shows "Invalid JSON file."

#### Scenario: Leading and trailing spaces

- **GIVEN** a record with `"ip": " 10.0.0.1 "` and `"hostname": " api.local "`
- **WHEN** the user imports it
- **THEN** the imported record is `10.0.0.1 api.local`

#### Scenario: Profile with only invalid records

- **GIVEN** an archive with the profile "Broken" whose two records have invalid IP addresses
- **WHEN** the user imports it
- **THEN** "Broken" is imported with no records

### Requirement: Imports and /etc/hosts

An import from a hosts file and a JSON import in Merge MUST NOT write `/etc/hosts`, because the imported profiles arrive inactive and add nothing to the managed block. A JSON import in Replace that deletes at least one active user profile SHALL rewrite the managed block, so that the lines of that profile leave `/etc/hosts`; a Replace that deletes no active profile MUST NOT write `/etc/hosts`.

#### Scenario: Merge leaves the file unchanged

- **WHEN** the user merges an archive
- **THEN** `/etc/hosts` is not written

#### Scenario: Replace while a user profile is active

- **GIVEN** the active profile "Dev" whose record `127.0.0.1 api.local` is in the managed block
- **WHEN** the user imports an archive with Replace and confirms
- **THEN** "Dev" disappears from the sidebar
- **AND** the managed block is rewritten without `127.0.0.1 api.local`

#### Scenario: Replace with no active profile

- **GIVEN** user profiles that are all inactive
- **WHEN** the user imports an archive with Replace and confirms
- **THEN** `/etc/hosts` is not written

### Requirement: JSON format help

A "?" button, with the tooltip "JSON format reference", SHALL sit next to the "Import…" menu in Settings and next to "Import from JSON…" in the first-run wizard, and SHALL open the "JSON import format" popover. The popover SHALL say that Host Flow imports only its own format, the one exported from Settings, and not other apps' formats; it SHALL show a sample archive and a "Download sample" button. "Download sample" SHALL propose saving the sample as `hostflow-example.json` and SHALL close the popover once saved; a failed save SHALL show the "Could not save sample file" alert with the system's reason.

#### Scenario: Download the sample

- **WHEN** the user clicks "Download sample" in the popover and saves
- **THEN** the saved file holds the sample shown: `version` 1 and the profile "Development" with one enabled and one disabled record
- **AND** the popover closes

#### Scenario: Sample importable

- **GIVEN** the downloaded `hostflow-example.json`
- **WHEN** the user picks it in "From JSON…"
- **THEN** the sheet shows "1 profile, 2 records"
