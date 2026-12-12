# Capability: privileged-helper

## Purpose

A system component installed with administrator approval performs every write to /etc/hosts on behalf of Host Flow and accepts requests only from an authorized build of the app. What Host Flow asks it to write, and the alert shown when a write fails, are described in [hosts-file-sync](hosts-file-sync.md).

## Requirements

### Requirement: Install prompt when a write finds no component

The system component is made of two files, `/Library/PrivilegedHelperTools/com.colilab.hostflow.helper` and `/Library/LaunchDaemons/com.colilab.hostflow.helper.plist`. Whenever Host Flow is about to write /etc/hosts (after a change, on Retry in the write-error alert, on "Clean /etc/hosts", when the first-run wizard is applied) and either file is missing, it SHALL write nothing and show in the main window the sheet "Install the system component", which explains that the administrator password is needed once, with the buttons Cancel and Install…. Cancel SHALL close the sheet and leave /etc/hosts as it is; the change stays in Host Flow and the next write attempt shows the sheet again. The write performed at launch SHALL NOT show the sheet when the files are missing: it is skipped silently. Only the presence of the two files is checked before a write; a service that is not registered is recognised after the write has failed.

#### Scenario: Change without the component

- **GIVEN** the system component is not installed
- **WHEN** the user activates a profile
- **THEN** /etc/hosts is not changed
- **AND** the sheet "Install the system component" appears in the main window

#### Scenario: Prompt cancelled

- **GIVEN** the sheet "Install the system component" is shown
- **WHEN** the user clicks Cancel
- **THEN** the sheet closes and /etc/hosts is not changed
- **AND** the next change to a profile or record shows the sheet again

#### Scenario: Launch without the component

- **GIVEN** the system component is not installed
- **WHEN** Host Flow starts
- **THEN** no sheet appears and /etc/hosts is not changed

### Requirement: Install from the prompt, then write

Install… in the sheet "Install the system component" and Update… in the sheet "Update the system component" SHALL ask for an administrator password through the standard macOS authentication dialog. The sheet "Update the system component" explains that the installed component belongs to a different version of Host Flow and refuses its requests, and that updating it requires the administrator password, with the buttons Cancel and Update…; Cancel closes it and leaves /etc/hosts as it is. While the operation runs the buttons of the sheet SHALL be disabled with a spinner next to them, and the app SHALL stay responsive. When the installation succeeds the sheet SHALL close and Host Flow SHALL immediately write /etc/hosts from the current profiles, with the regular write of the active profiles, whatever operation raised the sheet; like any write, it also removes from outside the block the records a first-run adoption left pending ([first-run-onboarding](first-run-onboarding.md)). When the installation fails, including when the user cancels the authentication dialog, the sheet SHALL stay open with the error message below its description and nothing SHALL be written.

#### Scenario: Installation succeeds

- **GIVEN** the install sheet was raised by activating a profile
- **WHEN** the user clicks Install… and enters an administrator password
- **THEN** the sheet closes
- **AND** /etc/hosts is written with the managed block of the active profiles

#### Scenario: Authentication cancelled

- **GIVEN** the install sheet is shown
- **WHEN** the user clicks Install… and cancels the macOS authentication dialog
- **THEN** the sheet stays open and shows the error message in red
- **AND** /etc/hosts is not changed

#### Scenario: Prompt raised by Clean /etc/hosts

- **GIVEN** the system component is not installed
- **AND** the user ran "Clean /etc/hosts", which raised the install sheet
- **WHEN** the installation succeeds
- **THEN** the managed block and the blank line before it disappear from /etc/hosts

#### Scenario: Prompt raised by the first-run wizard

- **GIVEN** the system component is not installed
- **AND** applying the first-run wizard raised the install sheet
- **WHEN** the installation succeeds
- **THEN** /etc/hosts is written with the managed block of the new profile
- **AND** the adopted custom lines no longer appear outside the block

#### Scenario: Update succeeds

- **GIVEN** the sheet "Update the system component" was raised by activating a profile
- **WHEN** the user clicks Update… and enters an administrator password
- **THEN** the sheet closes
- **AND** /etc/hosts is written with the managed block of the active profiles

#### Scenario: App responsive during the installation

- **GIVEN** the install sheet is shown
- **WHEN** the user clicks Install… and the macOS authentication dialog is open
- **THEN** the buttons of the sheet are disabled and the spinner is visible
- **AND** the main thread of Host Flow is not blocked waiting for the dialog

### Requirement: Installation replaces any previous registration

Installing SHALL first stop and unregister any service already registered under the label `com.colilab.hostflow.helper`, including a stale registration left behind when the app was deleted without uninstalling the component (for example by a Homebrew uninstall), then put the component bundled with the running app in place of the installed one, owned by root, and register it. The installation SHALL fail with an error, and the status of the component SHALL become Error, when the service is not registered once it has finished or when the running app does not contain the component; in the latter case the authentication dialog SHALL NOT appear.

#### Scenario: Stale registration left behind

- **GIVEN** a service `com.colilab.hostflow.helper` is still registered but its files were removed
- **WHEN** the user installs the component
- **THEN** the installation succeeds and the component in place is the one bundled with the running app

#### Scenario: Service not registered after installation

- **GIVEN** the system refuses to register the service
- **WHEN** the user installs the component
- **THEN** the installation fails with an error message that includes "service not registered after bootstrap"

#### Scenario: Component missing from the app

- **GIVEN** the running app does not contain the component
- **WHEN** the user clicks Install… in Settings
- **THEN** no authentication dialog is shown
- **AND** the error "Helper resource not found in app bundle:" followed by the missing path is shown below the button
- **AND** the status becomes Error

### Requirement: An app update leaves the installed component in place

The installed component SHALL be replaced only by an installation or an update started from Host Flow; updating the app SHALL NOT replace it, and the component keeps accepting only the builds it authorizes. When a release of the app is authorized with a different key than the installed component trusts, the first write that fails SHALL raise the sheet "Update the system component", and once it is updated writes SHALL succeed.

#### Scenario: Release authorized with a new key

- **GIVEN** the installed component trusts the authorization key of an earlier release
- **AND** Host Flow was updated to a release authorized with a new key
- **WHEN** the user activates a profile
- **THEN** /etc/hosts is not changed and the sheet "Update the system component" appears
- **AND** after Update… and the administrator password /etc/hosts is written with the managed block of the active profiles

### Requirement: System component section in Settings

Settings SHALL show a "System component" section with a Status line, Installed in secondary colour, Not installed or Error in red. The status SHALL be checked against the system each time the section appears, without blocking the interface: Installed only when both files of the component exist and the service is registered, Not installed otherwise. The section SHALL show Uninstall… when the status is Installed and Install… otherwise; while an operation runs the button SHALL be disabled with a spinner next to it, and Settings SHALL stay responsive. An error of the last operation is shown in red below the button, and a failed installation or uninstallation turns the status to Error. Installing from Settings SHALL NOT write /etc/hosts.

#### Scenario: Status checked on opening

- **GIVEN** both files of the component exist but the service is not registered
- **WHEN** the user opens Settings
- **THEN** the status is Not installed and the Install… button is shown

#### Scenario: Installation from Settings fails

- **GIVEN** the status is Not installed
- **WHEN** the user clicks Install… and cancels the authentication dialog
- **THEN** the status becomes Error and the error message is shown below the button

#### Scenario: Installation from Settings succeeds

- **GIVEN** the status is Not installed and a profile change was never written
- **WHEN** the user clicks Install… and enters an administrator password
- **THEN** the status becomes Installed and Uninstall… is shown
- **AND** /etc/hosts is not written until the next write attempt

#### Scenario: Spinner during the operation

- **GIVEN** the status is Not installed
- **WHEN** the user clicks Install… and the macOS authentication dialog is open
- **THEN** the button is disabled and the spinner is visible next to it
- **AND** the main thread of Host Flow is not blocked waiting for the dialog

### Requirement: Uninstall keeps the backup and the managed block

Uninstall… SHALL ask for confirmation with the title "Uninstall the system component?", the message "Administrator password will be required. Without the helper, Host Flow cannot update /etc/hosts." and the buttons Uninstall… and Cancel. Once confirmed it SHALL ask for an administrator password, unregister the service and delete both files of the component, and the status becomes Not installed. It SHALL NOT change /etc/hosts, its managed block, /etc/hosts.hostflow.bak or the error log of the component.

#### Scenario: Uninstall confirmed

- **GIVEN** the status is Installed and /etc/hosts holds a managed block
- **WHEN** the user clicks Uninstall…, confirms and enters an administrator password
- **THEN** both files of the component are gone and the status is Not installed
- **AND** /etc/hosts, its managed block and /etc/hosts.hostflow.bak are unchanged

#### Scenario: Confirmation cancelled

- **WHEN** the user clicks Uninstall… and then Cancel in the confirmation
- **THEN** nothing is asked or removed and the status stays Installed

#### Scenario: Write after uninstall

- **GIVEN** the component was uninstalled
- **WHEN** the user activates a profile
- **THEN** the sheet "Install the system component" appears

### Requirement: Atomic write with a single backup

For every write the component SHALL first copy /etc/hosts as it is to /etc/hosts.hostflow.bak, replacing the previous backup, so a single rollback target exists: the file as it was before the most recent write. It SHALL then replace /etc/hosts with the content sent by Host Flow in one atomic step, so any process reading /etc/hosts sees either the old or the new file and never a partial one. The new file SHALL be owned by root, group wheel, with mode 0644, whatever the owner and mode of the file it replaces. When the write fails, /etc/hosts SHALL stay unchanged and the error SHALL be returned to Host Flow, which shows the write-error alert.

#### Scenario: Successful write

- **GIVEN** /etc/hosts is owned by root:wheel with mode 0644
- **WHEN** Host Flow writes new content
- **THEN** /etc/hosts.hostflow.bak holds the previous content of /etc/hosts
- **AND** /etc/hosts holds the new content, owned by root:wheel with mode 0644

#### Scenario: Different mode on the previous file

- **GIVEN** /etc/hosts has mode 0600
- **WHEN** Host Flow writes new content
- **THEN** /etc/hosts holds the new content, owned by root:wheel with mode 0644

#### Scenario: Two writes in a row

- **GIVEN** Host Flow already wrote /etc/hosts once
- **WHEN** Host Flow writes it again
- **THEN** /etc/hosts.hostflow.bak holds the result of the first write, not the file as it was before Host Flow ever wrote it

#### Scenario: Write fails

- **WHEN** the component cannot replace /etc/hosts
- **THEN** /etc/hosts keeps its previous content
- **AND** Host Flow shows the write-error alert with the error message

### Requirement: Only authorized Host Flow builds can write

A component built for release SHALL accept a connection only from a Host Flow app whose executable, in every architecture it contains, is listed in a manifest shipped inside the app and signed with the key the component trusts; a caller without the manifest, with a manifest signed by another key or with a modified executable SHALL be rejected and nothing SHALL be written, and Host Flow shows the write-error alert. A component built for debugging SHALL accept any caller, so that development builds of the app can write without the release signing step.

#### Scenario: Authorized release build

- **GIVEN** a release component is installed
- **WHEN** an unmodified Host Flow release build asks for a write
- **THEN** the write is performed

#### Scenario: Modified app executable

- **GIVEN** a release component is installed
- **AND** the executable of the Host Flow app was modified after the release was built
- **WHEN** the app asks for a write
- **THEN** the connection is rejected and /etc/hosts is not changed
- **AND** Host Flow shows the write-error alert

#### Scenario: Debug component

- **GIVEN** a component built for debugging is installed
- **WHEN** any process asks for a write
- **THEN** the write is performed

### Requirement: Error records of the component

Every failed write SHALL be appended as a line with an ISO 8601 timestamp and the tag `ERROR` to `/Library/Logs/HostFlow/helper.log`, created when missing, and recorded in the unified log under the subsystem `com.colilab.hostflow.helper`; a successful write is recorded there with its size in bytes. The content of /etc/hosts SHALL NOT be written to either log. A rejected connection SHALL be recorded in the system log with its reason, prefixed by `[HostFlowHelper] rejecting connection`, and not in `helper.log`.

#### Scenario: Write failure recorded

- **WHEN** the component fails to write /etc/hosts
- **THEN** `/Library/Logs/HostFlow/helper.log` gains a timestamped `ERROR` line with the error message

#### Scenario: Rejected caller recorded

- **WHEN** the component rejects a connection
- **THEN** the system log holds a `[HostFlowHelper] rejecting connection` entry with the reason
- **AND** `/Library/Logs/HostFlow/helper.log` is unchanged

### Requirement: Diagnosis when the component refuses a request

When a write of /etc/hosts, the one at launch included, fails because the connection to the system component is refused or interrupted, Host Flow SHALL check, without blocking the interface, whether the service `com.colilab.hostflow.helper` is registered with the system and whether the installed component is identical to the one bundled with the running app. With the service not registered it SHALL show the sheet "Install the system component"; with an installed component that differs from the app's it SHALL show the sheet "Update the system component"; otherwise it SHALL show the write-error alert with the message "The system component refused the request from Host Flow. Reinstall it from Settings.". In all three cases /etc/hosts MUST NOT change.

#### Scenario: Files present but service not registered

- **GIVEN** both files of the component exist but no service `com.colilab.hostflow.helper` is registered with the system
- **WHEN** the user activates a profile
- **THEN** /etc/hosts is not changed
- **AND** the sheet "Install the system component" appears instead of the write-error alert

#### Scenario: Component of another version

- **GIVEN** the installed component differs from the one bundled with the app and refuses its connection
- **WHEN** the user activates a profile
- **THEN** /etc/hosts is not changed
- **AND** the sheet "Update the system component" appears

#### Scenario: Refusal by the app's own component

- **GIVEN** the installed component is registered, identical to the one bundled with the app, and refuses the connection
- **WHEN** the user activates a profile
- **THEN** /etc/hosts is not changed
- **AND** the write-error alert shows the message "The system component refused the request from Host Flow. Reinstall it from Settings."

#### Scenario: Component of another version at launch

- **GIVEN** the installed component differs from the one bundled with the app and refuses its connection
- **WHEN** Host Flow starts
- **THEN** the sheet "Update the system component" appears

### Requirement: Response time limit of the component

A write request to the system component that gets no reply within 10 seconds SHALL be treated as failed: Host Flow SHALL close the connection, stop showing a write in progress and show the write-error alert with the message "The system component did not respond within 10 seconds.".

#### Scenario: Component stuck

- **GIVEN** the system component accepts the connection but does not reply
- **WHEN** the user activates a profile
- **THEN** after 10 seconds the write-in-progress indicator disappears
- **AND** the write-error alert shows the message "The system component did not respond within 10 seconds."

## Flow

```mermaid
sequenceDiagram
    actor User
    participant App as Host Flow
    participant Mac as macOS authentication
    participant Comp as System component
    participant Hosts as /etc/hosts
    User->>App: change that needs a write
    alt component files missing
        App->>User: sheet "Install the system component"
        User->>App: Install…
        App->>Mac: administrator password
        Mac-->>App: approved
        App->>Comp: install and register
        App->>Comp: connect and send the active profiles
    else component installed
        App->>Comp: connect and send the new content
    end
    Comp->>Comp: accept only an authorized build
    alt connection refused or interrupted
        App->>App: check registration, compare with the bundled component
        App->>User: install sheet, update sheet or refusal alert
    else accepted
        Comp->>Hosts: copy to /etc/hosts.hostflow.bak
        Comp->>Hosts: atomic replace (root:wheel 0644)
        Comp-->>App: success or error
    end
```

## States

```mermaid
stateDiagram-v2
    [*] --> NotInstalled
    NotInstalled --> Installed : install succeeded
    NotInstalled --> Error : install failed
    Installed --> NotInstalled : uninstall succeeded
    Installed --> Error : uninstall failed
    Error --> Installed : status checked, component present
    Error --> NotInstalled : status checked, component missing
```
