# Capability: app-settings

## Purpose

The user chooses whether Host Flow starts at login, which language it speaks and which appearance it uses. The choices live in the Settings window and survive a relaunch of the app.

## Requirements

### Requirement: Settings window sections

The Settings window SHALL show, in this order, the sections General (launch at login and app language), Appearance (theme), System component, Advanced and Info. Only General, Appearance and the version line of Info belong to this capability: the System component section is described in [privileged-helper](privileged-helper.md), the import and export controls of Advanced in [import-export](import-export.md), the "Clean /etc/hosts" control of Advanced in [hosts-file-sync](hosts-file-sync.md) and the update controls of Info in [app-updates](app-updates.md).

#### Scenario: Opening Settings

- **WHEN** the user opens Settings
- **THEN** the window shows the sections General, Appearance, System component, Advanced and Info, in this order

### Requirement: Launch at login

The "Launch at login" switch SHALL register Host Flow as a macOS login item when turned on and remove it when turned off. The switch MUST always show the state macOS reports, not the last value the user set: it is read again from the system at app start, every time Settings opens and after every attempt to change it, because the user can also change the login item from System Settings. The switch SHALL be on only when macOS reports the login item as enabled.

#### Scenario: Turning launch at login on

- **GIVEN** Host Flow is not a login item
- **WHEN** the user turns "Launch at login" on and macOS accepts the registration without asking for approval
- **THEN** Host Flow is registered as a login item
- **AND** the switch stays on

#### Scenario: Turning launch at login off

- **GIVEN** Host Flow is a login item
- **WHEN** the user turns "Launch at login" off
- **THEN** Host Flow is removed from the login items
- **AND** the switch stays off

#### Scenario: Login item changed outside the app

- **GIVEN** the switch shows "Launch at login" on
- **AND** the user removed Host Flow from the login items in System Settings
- **WHEN** the user opens Settings again
- **THEN** the switch shows "Launch at login" off

### Requirement: Approval of the login item

When macOS registers the login item but requires the user's approval, Host Flow SHALL show an alert titled "Approval required" that points to System Settings → General → Login Items, with an "Open System Settings" button and a Cancel button. "Open System Settings" MUST open the Login Items pane of System Settings. Until the user approves, the switch SHALL show "Launch at login" off, because macOS does not report the login item as enabled.

#### Scenario: macOS asks for approval

- **WHEN** the user turns "Launch at login" on and macOS requires approval for the login item
- **THEN** the "Approval required" alert appears
- **AND** the switch shows "Launch at login" off

#### Scenario: Opening the Login Items pane

- **GIVEN** the "Approval required" alert is shown
- **WHEN** the user clicks "Open System Settings"
- **THEN** System Settings opens on the Login Items pane

#### Scenario: Approval given in System Settings

- **GIVEN** the user approved Host Flow in the Login Items pane
- **WHEN** the user opens Settings again
- **THEN** the switch shows "Launch at login" on

### Requirement: Failure of the login item change

When macOS refuses to register the login item, Host Flow SHALL show an alert titled "Error" with the message "Could not enable launch at login: <reason>"; when macOS refuses to remove it, the message SHALL be "Could not disable launch at login: <reason>". The reason is the one macOS gives and the alert has an OK button; title and message follow the app language. After the failure the switch MUST show the state macOS reports.

#### Scenario: Registration refused

- **GIVEN** Host Flow is not a login item
- **WHEN** the user turns "Launch at login" on and macOS refuses the registration
- **THEN** the alert shows "Could not enable launch at login:" followed by the reason from macOS
- **AND** the switch shows "Launch at login" off

#### Scenario: Removal refused

- **GIVEN** Host Flow is a login item
- **WHEN** the user turns "Launch at login" off and macOS refuses the removal
- **THEN** the alert shows "Could not disable launch at login:" followed by the reason from macOS
- **AND** the switch shows "Launch at login" on

### Requirement: App language

The "App language" picker SHALL offer System, English and Italian, with System as the default. The choice MUST be saved under the preference key `preferredLanguage` and restored at the next launch. It SHALL apply right away to the main window, the menu bar menu and the Settings window; System follows the language of macOS. Texts that Host Flow composes in code rather than as interface labels SHALL follow the chosen language too: among them the suffix given to a duplicated or imported profile, the error messages of record validation, of imports, of /etc/hosts writes, of the system component and of its installation, the titles and messages of the launch-at-login alerts, the title of the profile deletion confirmation, the tooltips of read-only items and of the menu bar icon and the titles of the open and save panels. The reason of an error that macOS itself gives stays in the language of macOS.

#### Scenario: Choosing Italian

- **GIVEN** macOS is in English
- **WHEN** the user picks Italian in "App language"
- **THEN** the labels of the main window, the menu bar menu and Settings switch to Italian without a relaunch

#### Scenario: Choice kept across launches

- **GIVEN** the user picked English in "App language"
- **WHEN** the user quits and reopens Host Flow
- **THEN** "App language" still shows English
- **AND** the interface is in English

#### Scenario: Duplicate suffix in the chosen language

- **GIVEN** macOS is in English
- **AND** the user picked Italian in "App language"
- **WHEN** the user duplicates a profile
- **THEN** the new profile takes the Italian suffix "(copia)"

#### Scenario: Validation error in the chosen language

- **GIVEN** macOS is in English
- **AND** the user picked Italian in "App language"
- **WHEN** the user types an invalid IP address in the sheet that adds a record
- **THEN** the sheet labels and the validation error message are in Italian

#### Scenario: Launch at login alert title in the chosen language

- **GIVEN** macOS is in English
- **AND** the user picked Italian in "App language"
- **WHEN** the "Approval required" alert appears
- **THEN** its title, message and buttons are in Italian, with the title "Approvazione richiesta"

#### Scenario: System follows macOS in composed texts too

- **GIVEN** macOS is in Italian
- **AND** the user picked System in "App language"
- **WHEN** the user duplicates a profile
- **THEN** the new profile takes the Italian suffix "(copia)"

### Requirement: Theme

The "Theme" control SHALL offer System, Light and Dark as a segmented control, with System as the default. The choice MUST be saved under the preference key `appearanceMode` and restored at the next launch. Light and Dark SHALL force that appearance on the main window, the menu bar menu and the Settings window right away; System follows the appearance of macOS.

#### Scenario: Forcing dark

- **GIVEN** macOS is in light appearance
- **WHEN** the user picks Dark in "Theme"
- **THEN** the main window, the menu bar menu and Settings turn dark without a relaunch

#### Scenario: Following macOS

- **GIVEN** the user picked System in "Theme"
- **WHEN** macOS switches between light and dark appearance
- **THEN** Host Flow follows the appearance of macOS

#### Scenario: Theme kept across launches

- **GIVEN** the user picked Light in "Theme"
- **WHEN** the user quits and reopens Host Flow
- **THEN** "Theme" still shows Light
- **AND** the windows are light

### Requirement: Version information

The Info section of Settings SHALL show a "Version" line with the version number of the running build and a footer with the copyright notice of Colilab. The version shown MUST be the short marketing version, without the build number.

#### Scenario: Reading the version

- **GIVEN** the running build has version 1.2.3
- **WHEN** the user opens Settings
- **THEN** the Info section shows "Version" with 1.2.3
- **AND** the footer shows the Colilab copyright notice
