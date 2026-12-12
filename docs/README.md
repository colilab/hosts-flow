# Host Flow — documentation

## Documents

- [architecture.md](architecture.md) — How the repo is built: modules, request lifecycle, data, integrations, API and operations.
- [conventions.md](conventions.md) — The rules for writing code in this repo, each with its reason.

## Capabilities

- [app-settings](capabilities/app-settings.md) — The user chooses whether Host Flow starts at login, which language it speaks and which appearance it uses.
- [app-updates](capabilities/app-updates.md) — Host Flow checks for new stable releases, on request or weekly in the background, and installs one only after the user accepts it.
- [first-run-onboarding](capabilities/first-run-onboarding.md) — On a fresh install where /etc/hosts already holds custom records, Host Flow offers to adopt them into an editable profile, to import a JSON archive instead, or to leave the file alone.
- [host-records](capabilities/host-records.md) — Inside a profile, the user lists, adds, edits, enables, disables, deletes, searches, sorts and moves host records, each an IP address paired with a hostname.
- [hosts-file-sync](capabilities/hosts-file-sync.md) — Host Flow keeps a managed block in /etc/hosts that always reflects the active profiles and their enabled records, rewriting only that block during normal use.
- [import-export](capabilities/import-export.md) — The user moves profiles in and out of Host Flow as hosts-format text or as a JSON archive.
- [menu-bar](capabilities/menu-bar.md) — A menu bar item shows at a glance whether any profile is active or a write failed, and lets the user toggle profiles, open the window or Settings, check for updates and quit.
- [privileged-helper](capabilities/privileged-helper.md) — A system component installed with administrator approval performs every write to /etc/hosts on behalf of Host Flow and accepts requests only from an authorized build of the app.
- [profile-management](capabilities/profile-management.md) — Host Flow groups host records into named profiles that the user creates, renames, duplicates, reorders, deletes and switches on or off.
- [profile-persistence](capabilities/profile-persistence.md) — Host Flow keeps the user's profiles and host records in a database of its own and in automatic JSON copies, so that they survive another app reusing a shared database file.

## Glossary

- **Default profile** — The read-only profile created at first launch that mirrors the macOS system entries of /etc/hosts; it is always first, always active and never written into the managed block.
- **Host record** — One IP address paired with one hostname inside a profile, enabled or disabled.
- **Managed block** — The part of /etc/hosts between the lines `# --- Host Flow Start ---` and `# --- Host Flow End ---`, owned by Host Flow; everything outside it belongs to the user.
- **Profile** — A named group of host records that the user switches on or off; several profiles can be active at the same time.
- **System component** — The privileged helper, a root launchd daemon installed with administrator approval, through which Host Flow writes /etc/hosts.
- **System entries** — The host lines macOS ships in /etc/hosts: `127.0.0.1 localhost`, `255.255.255.255 broadcasthost` and `::1 localhost`.
