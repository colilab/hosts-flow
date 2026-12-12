# Capability: app-updates

## Purpose

Host Flow checks for new stable releases, on request or weekly in the background, and installs one only after the user accepts it. The manual check also sits in the [menu bar](menu-bar.md) menu; the other preferences of the Settings window are in [app-settings](app-settings.md).

## Requirements

### Requirement: Manual update check

Settings → Info and the menu bar menu SHALL both offer a "Check for Updates" action that asks the update feed for a newer release right away. The action MUST be disabled while a background check is fetching the feed or an update. While an update prompt, or the progress of a manual check, is on screen the action SHALL stay enabled and bring that window to the front instead of starting a new check.

#### Scenario: Check from Settings

- **GIVEN** no check is in progress
- **WHEN** the user clicks "Check for Updates" in Settings → Info
- **THEN** Host Flow asks the update feed for a newer release

#### Scenario: Check from the menu bar

- **GIVEN** no check is in progress
- **WHEN** the user picks "Check for Updates" in the menu bar menu
- **THEN** Host Flow asks the update feed for a newer release

#### Scenario: Check already running

- **GIVEN** a background check is fetching the feed
- **WHEN** the user opens Settings → Info or the menu bar menu
- **THEN** "Check for Updates" is disabled in both places

#### Scenario: Already up to date

- **GIVEN** the feed holds no release newer than the installed one
- **WHEN** the user runs "Check for Updates"
- **THEN** Host Flow tells the user that the installed version is the latest
- **AND** nothing is downloaded

### Requirement: Weekly background check

Host Flow SHALL check the update feed in the background every 7 days, on by default without asking the user first. The "Automatically check for updates" toggle in Settings → Info SHALL turn the background check on and off, and its value MUST survive a relaunch. Turning it off MUST NOT disable the manual check.

#### Scenario: Default on

- **GIVEN** a fresh installation of Host Flow
- **WHEN** the user opens Settings → Info
- **THEN** "Automatically check for updates" is on

#### Scenario: Background check after 7 days

- **GIVEN** "Automatically check for updates" is on
- **AND** 7 days have passed since the last check
- **WHEN** Host Flow is running
- **THEN** Host Flow checks the update feed without any user action

#### Scenario: Toggle off is remembered

- **GIVEN** the user has turned "Automatically check for updates" off
- **WHEN** Host Flow is relaunched
- **THEN** the toggle is still off
- **AND** no background check runs

#### Scenario: Manual check with the toggle off

- **GIVEN** "Automatically check for updates" is off
- **WHEN** the user runs "Check for Updates"
- **THEN** Host Flow asks the update feed for a newer release

### Requirement: Last check date

Settings → Info SHALL show "Last checked: <date>" next to "Check for Updates", with the date of the latest check, manual or automatic, written relative to now (for example "yesterday") in the app language. The line MUST NOT appear until a first check has been made.

#### Scenario: After a check

- **GIVEN** the latest check ran yesterday
- **WHEN** the user opens Settings → Info
- **THEN** the section shows "Last checked: yesterday"

#### Scenario: Never checked

- **GIVEN** no check has ever run
- **WHEN** the user opens Settings → Info
- **THEN** no "Last checked" line is shown

### Requirement: Install only after consent

When a check finds a newer release, Host Flow SHALL show a prompt with the release notes and the choices "Install Update", "Remind Me Later" and "Skip This Version". Host Flow MUST NOT download or install an update before the user picks "Install Update", unless the user has ticked "Automatically download and install updates in the future" in that prompt; the box is unticked by default and hidden while automatic checks are off.

#### Scenario: User accepts

- **GIVEN** a check has found a newer release
- **WHEN** the user picks "Install Update"
- **THEN** Host Flow downloads the release and installs it

#### Scenario: User postpones

- **GIVEN** a check has found a newer release
- **WHEN** the user picks "Remind Me Later"
- **THEN** nothing is downloaded or installed
- **AND** the installed version keeps running

#### Scenario: User skips the version

- **GIVEN** a check has found a newer release
- **WHEN** the user picks "Skip This Version"
- **THEN** nothing is downloaded or installed
- **AND** later background checks do not offer that release again

#### Scenario: Manual check after skipping

- **GIVEN** the user has skipped a release
- **WHEN** the user runs "Check for Updates"
- **THEN** the skipped release is offered again

#### Scenario: User opts in to automatic installs

- **GIVEN** the user has ticked "Automatically download and install updates in the future" in an update prompt
- **WHEN** a later background check finds a newer release
- **THEN** Host Flow downloads and installs it without showing the prompt

### Requirement: Stable releases only

Host Flow SHALL be offered only stable releases, numbered `MAJOR.MINOR.PATCH`. Pre-release builds (tags with a suffix such as `-develop.0`, `-rc.1` or `-fix.0`) MUST NOT reach the update feed, so a user is never moved onto a non-stable build.

#### Scenario: Stable release published

- **GIVEN** release `1.2.0` has been published
- **WHEN** an installation of an older version checks for updates
- **THEN** it is offered `1.2.0`

#### Scenario: Pre-release published

- **GIVEN** the newest build is `1.3.0-rc.1` and the newest stable release is the installed one
- **WHEN** the installation checks for updates
- **THEN** no update is offered

### Requirement: Signed updates only

Host Flow MUST verify every downloaded update against the update-signing public key it ships with and SHALL refuse to install an update whose signature does not match, so that a tampered or foreign download never replaces the app.

#### Scenario: Valid signature

- **GIVEN** the user has accepted an update signed with the release signing key
- **WHEN** the download completes
- **THEN** Host Flow installs the update

#### Scenario: Invalid signature

- **GIVEN** the user has accepted an update whose signature does not match the key shipped with the app
- **WHEN** the download completes
- **THEN** Host Flow shows an update error
- **AND** the installed version stays in place

## Flow

```mermaid
sequenceDiagram
    actor User
    participant App as Host Flow
    participant Feed as Update feed
    alt manual check
        User->>App: Check for Updates
    else weekly background check
        App->>App: 7 days since last check
    end
    App->>Feed: ask for a newer stable release
    Feed-->>App: newest release
    opt newer release found
        App->>User: prompt with release notes
        User->>App: Install Update
        App->>Feed: download the update
        App->>App: verify the signature
        App->>User: update installed
    end
```
