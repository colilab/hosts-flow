# Capability: menu-bar

## Purpose

A menu bar item shows at a glance whether any profile is active or a write failed, and lets the user toggle profiles, open the window or Settings, check for updates and quit. Activating a profile means what [profile-management](profile-management.md) says, and what then reaches `/etc/hosts` is [hosts-file-sync](hosts-file-sync.md).

## Requirements

### Requirement: Status item instead of a Dock icon

Host Flow SHALL run as a status bar accessory: its only permanent presence is the menu bar item, it MUST NOT show a Dock icon and it MUST NOT show its own app menu (Apple menu, app name menu, File, Edit, Window, Help) in the system menu bar, even while its window is in focus. This keeps the app discreet; every action stays reachable from the menu bar item and from the window.

#### Scenario: App launched

- **WHEN** the user launches Host Flow
- **THEN** the Host Flow icon appears in the menu bar
- **AND** no Host Flow icon appears in the Dock

#### Scenario: Main window in focus

- **GIVEN** the main window of Host Flow is open
- **WHEN** the user clicks on it to bring it into focus
- **THEN** the system menu bar shows no menus of Host Flow

### Requirement: Icon colour

The menu bar icon SHALL be red while the last write to `/etc/hosts` has failed, until its error is dismissed or a new write starts; a write that the diagnosis of the system component turns into the install or update sheet counts as failed until that sheet is closed. Otherwise it SHALL be the system accent colour when at least one user profile is active, and the secondary colour when none is. The Default profile MUST NOT count as an active profile, so the icon tells whether the user's own hosts are in effect.

#### Scenario: A user profile active

- **GIVEN** the last write to `/etc/hosts` succeeded
- **WHEN** the user activates a profile other than Default
- **THEN** the icon takes the system accent colour

#### Scenario: Only Default active

- **GIVEN** the last write to `/etc/hosts` succeeded
- **AND** no profile other than Default is active
- **WHEN** the user looks at the menu bar
- **THEN** the icon is in the secondary colour

#### Scenario: Write failed

- **GIVEN** one or more user profiles are active
- **WHEN** a write to `/etc/hosts` fails
- **THEN** the icon turns red

#### Scenario: Write refused by a component of another version

- **GIVEN** the installed component differs from the one bundled with the app and refuses its connection
- **AND** the main window is closed
- **WHEN** the user activates a profile from the menu bar
- **THEN** the icon turns red and the tooltip reads "Host Flow — Failed to write /etc/hosts"

#### Scenario: Write error dismissed

- **GIVEN** the icon is red after a failed write
- **WHEN** the user dismisses the write error or the component sheet, or a new write to `/etc/hosts` starts
- **THEN** the icon goes back to the accent or secondary colour, by the active user profiles

### Requirement: Icon tooltip

Hovering the icon SHALL show a tooltip. While the last write to `/etc/hosts` has failed it MUST read "Host Flow — Failed to write /etc/hosts", without the error's detail; otherwise it MUST give the number of active user profiles, Default excluded, in the singular or plural form of the app language.

#### Scenario: Profiles counted

- **GIVEN** two user profiles are active besides Default
- **AND** the last write to `/etc/hosts` succeeded
- **WHEN** the user hovers the menu bar icon
- **THEN** the tooltip reads "Host Flow — 2 active profiles"

#### Scenario: One profile

- **GIVEN** one user profile is active besides Default
- **AND** the last write to `/etc/hosts` succeeded
- **WHEN** the user hovers the menu bar icon
- **THEN** the tooltip reads "Host Flow — 1 active profile"

#### Scenario: Failed write

- **GIVEN** the last write to `/etc/hosts` has failed
- **WHEN** the user hovers the menu bar icon
- **THEN** the tooltip reads "Host Flow — Failed to write /etc/hosts"

### Requirement: Profiles in the menu

Clicking the icon SHALL open a menu, not a popover, that lists every profile in the order of the sidebar, followed by a divider and the commands. The Default profile MUST appear as a disabled item with a lock that does nothing when chosen, because it cannot be toggled. Each user profile SHALL appear as a submenu named after the profile, with a checkmark beside the name while the profile is active.

#### Scenario: Menu opened

- **GIVEN** the profiles Default, "Staging" (active) and "Production" (inactive), in this order
- **WHEN** the user clicks the menu bar icon
- **THEN** the menu lists Default with a lock and greyed out, then "Staging" with a checkmark, then "Production" without one
- **AND** below a divider come "Open Host Flow", "Settings", "Check for Updates", a divider and "Quit"

#### Scenario: Default chosen

- **WHEN** the user clicks Default in the menu
- **THEN** nothing happens

### Requirement: Quick toggle of a profile

The submenu of a user profile SHALL hold a single "Active" item, checked while the profile is active. Choosing it MUST flip the profile between active and inactive, save the change and schedule the rewrite of `/etc/hosts`, as toggling it in the sidebar does, without opening the window.

#### Scenario: Profile activated from the menu bar

- **GIVEN** the user profile "Staging" is inactive
- **WHEN** the user chooses "Active" in the "Staging" submenu
- **THEN** "Staging" becomes active, in the menu and in the sidebar
- **AND** a rewrite of `/etc/hosts` is scheduled with "Staging" in the managed block

#### Scenario: Profile deactivated from the menu bar

- **GIVEN** the user profile "Staging" is active
- **WHEN** the user chooses the checked "Active" item in the "Staging" submenu
- **THEN** "Staging" becomes inactive and loses its checkmark
- **AND** a rewrite of `/etc/hosts` is scheduled without "Staging"

### Requirement: Open Host Flow

The "Open Host Flow" item SHALL bring Host Flow to the front and open its main window; there is only one main window, so an already open one MUST be brought forward instead of a second being created.

#### Scenario: Window closed

- **GIVEN** the main window is closed
- **WHEN** the user chooses "Open Host Flow"
- **THEN** the main window opens in front of the other apps

#### Scenario: Window behind other apps

- **GIVEN** the main window is open behind the windows of another app
- **WHEN** the user chooses "Open Host Flow"
- **THEN** that same window comes to the front and no second window opens

### Requirement: Open Settings

The "Settings" item SHALL open the Settings window of Host Flow.

#### Scenario: Settings from the menu bar

- **WHEN** the user chooses "Settings" in the menu
- **THEN** the Settings window opens

### Requirement: Check for updates from the menu bar

The "Check for Updates" item SHALL start a manual update check, the same one offered in Settings and described by [app-updates](app-updates.md). The item MUST be disabled while a check cannot start, such as while one is already running.

#### Scenario: Check started

- **GIVEN** no update check is running
- **WHEN** the user chooses "Check for Updates"
- **THEN** a manual update check starts

#### Scenario: Check already running

- **GIVEN** an update check is running
- **WHEN** the user opens the menu
- **THEN** "Check for Updates" is greyed out

### Requirement: Quit

The "Quit" item, the last of the menu after a divider, SHALL quit Host Flow and SHALL show the shortcut ⌘Q.

#### Scenario: Quit from the menu bar

- **WHEN** the user chooses "Quit" in the menu
- **THEN** Host Flow quits and its icon leaves the menu bar

### Requirement: Keyboard shortcuts with a window in focus

With a Host Flow window in focus, ⌘, SHALL open the Settings window in front and ⌘Q SHALL quit Host Flow, even though Host Flow shows no menu of its own in the system menu bar.

#### Scenario: ⌘, from the main window

- **GIVEN** the main window of Host Flow is in focus
- **WHEN** the user presses ⌘,
- **THEN** the Settings window opens in front of the main window

#### Scenario: ⌘Q from the main window

- **GIVEN** the main window of Host Flow is in focus
- **WHEN** the user presses ⌘Q
- **THEN** Host Flow quits and its icon leaves the menu bar

## States

```mermaid
stateDiagram-v2
    [*] --> Secondary
    Secondary: Secondary — no user profile active
    Accent: Accent — at least one user profile active
    Red: Red — last write failed
    Secondary --> Accent: user profile activated
    Accent --> Secondary: last user profile deactivated
    Secondary --> Red: write fails
    Accent --> Red: write fails
    Red --> Secondary: error dismissed or new write, no user profile active
    Red --> Accent: error dismissed or new write, a user profile active
```
