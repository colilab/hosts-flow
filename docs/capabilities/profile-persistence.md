# Capability: profile-persistence

## Purpose

Host Flow keeps the user's profiles and host records in a database of its own and in automatic JSON copies, so that they survive another app reusing a shared database file. When the database comes up without user profiles while the latest readable copy has some, the profiles are recreated from that copy at launch. The copies use the archive format of [import-export](import-export.md).

## Requirements

### Requirement: Database reserved to Host Flow

Profiles and their records SHALL be stored in a database reserved to Host Flow, which no other app uses by default, so that another app creating or recreating its own database cannot erase them. Debug builds SHALL use a database and a backup folder separate from those of the installed app, so that development never touches the real profiles. Profiles saved by earlier versions in the shared database MUST NOT be read or modified: after the update Host Flow starts again with the Default profile only.

#### Scenario: Another app recreates the shared database

- **GIVEN** the user profiles "Dev" and "Prod" saved by Host Flow
- **WHEN** another unsandboxed app recreates its own database with SwiftData's default configuration
- **AND** the user relaunches Host Flow
- **THEN** "Dev" and "Prod" are still there with their records and their active state

#### Scenario: Debug build and installed app

- **GIVEN** the installed app with the user profiles "Dev" and "Prod"
- **WHEN** a Debug build of Host Flow is launched and the user creates the profile "Test" in it
- **THEN** the Debug build shows neither "Dev" nor "Prod"
- **AND** the installed app, relaunched, does not show "Test"

#### Scenario: Update from an earlier version

- **GIVEN** user profiles saved by an earlier version of Host Flow in the shared database
- **WHEN** the user launches the updated version for the first time
- **THEN** the sidebar shows only the Default profile
- **AND** the shared database is left as it was

### Requirement: Automatic profile copies

After every save of the profiles, Host Flow SHALL write within about 2 seconds a JSON copy of all user profiles, in the export archive format (version 1, without the active state and without the Default profile), in a folder reserved to Host Flow. Several saves close together SHALL produce a single copy. A copy identical to the last one written MUST NOT be written. Host Flow SHALL keep the 10 most recent copies and delete the older ones; the order of the copies MUST be the order in which they were written, even when the system clock is set back. A copy still pending MUST be written when the user quits Host Flow. A copy SHALL be importable from Settings with the existing JSON import.

#### Scenario: Copy after a change

- **GIVEN** the user profile "Dev" with one record
- **WHEN** the user renames "Dev" to "Develop"
- **THEN** within about 2 seconds a new copy appears that holds the profile "Develop" with its record

#### Scenario: Changes close together

- **WHEN** the user disables three records less than a second apart
- **THEN** a single new copy is written, with the three records disabled

#### Scenario: Nothing changed

- **GIVEN** the latest copy matching the current profiles
- **WHEN** a save changes no user profile or record
- **THEN** no new copy is written

#### Scenario: Rotation

- **GIVEN** 10 copies already present
- **WHEN** a new copy is written
- **THEN** the oldest copy is deleted and 10 remain

#### Scenario: Clock set back

- **GIVEN** copies already present
- **WHEN** the system clock is set back by one hour
- **AND** a new copy is written
- **THEN** the new copy is the most recent one for the comparison, the rotation and the restore

#### Scenario: Quitting right after a change

- **GIVEN** the user deletes the last user profile
- **WHEN** the user quits Host Flow less than 2 seconds later
- **AND** relaunches it
- **THEN** no profile is restored

#### Scenario: Copy imported by hand

- **WHEN** the user imports a copy from Settings with "Import from JSON…"
- **THEN** the import accepts it as an export archive

### Requirement: Automatic restore at launch

At launch, before the Default profile is created and before the launch write of /etc/hosts, when the database holds no user profile and the latest readable copy holds at least one, Host Flow SHALL recreate the profiles from that copy without asking and without showing any message. An unreadable copy MUST be skipped in favour of the one before it. The restored profiles SHALL arrive inactive, in the order of the copy, after the Default profile. Copies MUST NOT be written before this check is over, so that an emptied database never overwrites the last good copy.

#### Scenario: Profiles gone

- **GIVEN** the latest copy with the profiles "Dev" and "Prod"
- **AND** the database without user profiles
- **WHEN** the user launches Host Flow
- **THEN** "Dev" and "Prod" come back with their records, inactive, after the Default profile
- **AND** no message is shown

#### Scenario: All profiles deleted on purpose

- **GIVEN** the user deleted every user profile, so that the latest copy holds none
- **WHEN** the user relaunches Host Flow
- **THEN** no profile is restored

#### Scenario: Latest copy unreadable

- **GIVEN** the most recent copy unreadable and the one before it with the profile "Dev"
- **AND** the database without user profiles
- **WHEN** the user launches Host Flow
- **THEN** "Dev" comes back with its records, inactive

#### Scenario: No copy

- **GIVEN** no copy present
- **WHEN** the user launches Host Flow with the database without user profiles
- **THEN** no profile is restored and the launch goes on as usual
