---
name: task
description: Resolve a workflow described inline by the user following a grill → plan → confirm → execute → docs → check → review → changelog flow. Grills the user in Plan Mode, writes a plan with requirements and scenarios, checks it with `en-wf-validate` and awaits its approval (via ExitPlanMode), executes, proves every scenario of the plan, updates the living documentation, runs the project's control actions (build), asks whether to run Claude Code's built-in `/code-review` (launching it itself, at the effort the user names — default `medium` — with `--max-findings all`) and asks which findings to fix, updates the changelog and archives the plan. TRIGGER when the user invokes /task with an inline prompt describing what to do (feature, bugfix, refactor, chore), or the path to a plan saved earlier in `.task/<slug>/plan.md` (resumed from its first unchecked step).
allowed-tools: Bash(en-wf-validate *)
metadata:
  generated-by: en-wf@2.0.2
---

# /task — Task Resolution Workflow

Resolve a workflow described inline by the user following a grill → plan → confirm → execute → docs → check → review → changelog flow.

## Usage

```
/task <prompt describing what to do>
/task .task/<slug>/plan.md        ← resume a saved plan (see "Resuming a saved plan")
```

---

## Workflow

**Interaction language with the user: Italian.** Conduct every conversational exchange (grilling questions, confirmations, status updates) in Italian. Written artifacts follow their own per-step rules below (a plan written from a prompt is in Italian, a plan written by `/en-wf:to-plan` from a wayfinder spec stays in the spec's language; the changelog is written in English).

### Resuming a saved plan

When the argument is a path to `.task/<slug>/plan.md`, the task is being resumed, not started:

- **Steps 1–2 are skipped.** The slug is the folder name in the path; the folder and its attachments already exist.
- **Step 3 verifies instead of grilling.** Enter Plan Mode as usual, read the plan and check it against the codebase: the paths it names exist, the steps follow the project conventions, the requirements and scenarios still describe what the code must do. Ask the user only about the gaps found — do not re-run the grilling from scratch.
- **Already-checked steps (`[x]`) are not re-planned.** The run picks up from the first unchecked step: verify only the remaining ones in depth, plus a quick check that the code of the checked steps is actually there (if it is not, tell the user before going on).
- **Step 4 does not rewrite by default.** Put the plan into the Plan Mode plan file — verbatim if it needs no change, amended only where the verification found something — then follow the Step 4 loop, validation with `en-wf-validate` included, before `ExitPlanMode`; the approved plan overwrites `.task/<slug>/plan.md`, keeping the checkboxes as they were. A plan with a `Spec:` line was written by `/en-wf:to-plan`: keep it in the spec's language, and keep each requirement identical to the attached `spec.md` — fix the plan, never the attached snapshots; an error that only a change to the spec would fix goes to the user.
- **Step 5 starts from the first unchecked step.** Steps 6–10 run as usual, the `docs` step (Step 6) included.

### Before starting — is `/task` the right tool?

`/task` handles work that fits **this repository and one session**, with decisions a single grilling can settle. Bigger work starts from `/en-wf:wayfinder` (plugin `en-wf`), which settles the decisions across repos and hands back a spec per repo for `/en-wf:to-plan` and then `/task`. Skip this check when resuming a saved plan (one with a `Spec:` line in its header comes from a wayfinder spec), or when the prompt points to a wayfinder spec (`.wayfinder/<effort>/specs/<repo>.md`): there the decisions are already taken.

Read the prompt and take a quick look at the code it touches, without writing anything. Stop and suggest `/en-wf:wayfinder` when at least one of these holds:

- **Other repositories must change too**: a new or changed API, message, shared model or error key that another repo produces or consumes, or a shared lib to update first.
- **Open decisions reach beyond this repo**: product or architecture choices that other teams or repos depend on, or that one grilling can't settle.
- **More than one session**: several features in one request, a migration in phases, work to split between people.

> Questa richiesta sembra più grande di una `/task`: <motivo in una riga, es. "serve anche un nuovo endpoint nel backend">. Ti consiglio di partire da `/en-wf:wayfinder`, che chiarisce le decisioni tra i repo e poi torna qui con una spec per `/en-wf:to-plan` e `/task`. Vuoi procedere comunque con `/task`, limitandoti alla parte di questo repo?

Wait for the answer. If the user goes on, proceed and record in the plan's *Out of scope* the part left to other repos. When none of the conditions clearly holds, do not ask: proceed, and the grilling will tell.

### Step 1 — Determine the slug

Ask the user:

> Vuoi fornire uno slug per questa task o devo generarlo automaticamente dal prompt?

Wait for the answer.
- If the user provides a slug, normalize it to kebab-case (alphanumeric + dashes); preserve case if provided.
- If the user asks for auto-generation, derive a kebab-case slug from the prompt (≤ 60 chars).

The slug determines the working folder: `.task/<slug>/`. Create it if it does not exist.

### Step 2 — Collect attachments

If the prompt references attachments (uploaded files, pasted images, linked local paths), copy each one into the working folder `.task/<slug>/`, preserving the original filename (sanitize if needed). Reference them by relative path in the plan. External URLs are kept as links, not downloaded.

### Step 3 — Grill the user

**Enter Plan Mode first** (`EnterPlanMode`; load its schema via ToolSearch if needed). Steps 1–2 already created the folder and copied the attachments, so nothing in this phase needs to write: Plan Mode turns the "no code during grilling" rule below into a constraint the harness enforces. Grilling and planning always run in Plan Mode — there is no flow without it.

**Conduct this entire grilling phase in Italian**. Interview the user about the request before writing anything. Work in rounds, as `/en-wf:grilling` does: each round asks every question whose prerequisites are already settled, numbered, each with a recommended answer, and explores the codebase instead of asking whenever a question can be answered there; a question that depends on an answer still open waits for a later round. (Decision Protocol: when analysis reveals multiple valid implementation approaches, present the options and wait for explicit confirmation — never pick one unilaterally.)

**Read the repo before asking.** Start from `CLAUDE.md`. When it has a `## Documentation` section (the repo has adopted the living documentation), read the router `docs/README.md` in full; then, as the request needs them, the capabilities it touches (`docs/capabilities/<name>.md`: mandatory for every capability the plan's requirements touch), `docs/architecture.md`, and `docs/conventions.md` to write the plan's *Steps*. On a repo without that section, read `CLAUDE.md` / `AGENTS.md` and the convention documents they point to. When the documentation contradicts the code, the code wins: tell the user, and do not correct the documentation. An external link (`http:` / `https:`) of `architecture.md` or `conventions.md` is followed when you have a tool to read it (e.g. the Atlassian MCP); otherwise name it in one line and go on.

Track the number of grilling rounds (a round = one batch of clarifying questions, then the user's reply).

Do NOT write a plan file and do NOT touch application code during grilling.

If the grilling uncovers one of the conditions in *Before starting* (changes needed in other repos, decisions beyond this repo), stop and make the same suggestion before writing the plan, even if the check passed at the start.

Identify:
- **Type:** feature | bugfix | refactor | chore
- **Scope:** which modules / files are likely involved
- **Requirements and scenarios:** what "done" looks like, as the plan's requirement blocks (see *Requirement block format*): each requirement a behaviour the code must have, stated with a normative word, each scenario a concrete case of it (GIVEN → WHEN → THEN). By type: a `feature` has at least one requirement; a `bugfix` too, and its scenario is the reproduction of the bug with the corrected outcome; a `refactor` has none, since it changes no behaviour; a `chore` may have some or none. Propose them, and let the user correct them, like any other answer. Each requirement also gets its `Change:` marker (*Requirement block format*, *Change line*), chosen by reading the living capability: a behaviour that matches an existing requirement is `modified`, `renamed from <existing name>` or `removed`, with the existing name quoted verbatim in the repo's language; anything else is added, with no `Change:` line. A `modified` block rewrites the whole current text of the requirement, paragraph and every scenario, in the plan's language. On a repo that has not adopted the living documentation, write the markers anyway, judged from the code and the existing documents.
- **Design decisions:** each choice the grilling settles, with its reason — they go into the plan's *Design*
- **Out of scope:** what is explicitly excluded

**UI changes — make the end result visible.** A UI change described in words is easy to misread. When the change touches the interface (layout, components, a flow, visual states), describe the planned UI, then ask with `AskUserQuestion`:

> È chiara la modifica UI che verrà fatta? Preferisci vedere un'anteprima dell'effetto finale?

with these options:
- **È chiara** — go on with the grilling.
- **Mockup ASCII** — draw it now, in the `preview` field of the `AskUserQuestion` options (before / after, or one option per alternative still open). It writes no file, so it works in Plan Mode. Iterate until the user says it is clear.
- **Prototipo** — a working throwaway prototype in the real app, built with `/en-wf:prototype` (UI branch). It writes code, which Plan Mode forbids, so it becomes **step 1 of the plan** and execution stops after it for the user's review (Step 5).

Ask once per UI change, not at every question. Skip it when nothing visible changes (a refactor that keeps the markup, a non-UI bugfix).

### Step 4 — Create the plan

Write the plan in Italian, in the format of *Plan format* at the end of this skill, with its requirements written as *Requirement block format* says. Those two sections are the rules `en-wf-validate` checks, under the same rule ids. In short:

- header lines without bold: `Date:`, `Type:`; never `Spec:`, which only `/en-wf:to-plan` writes;
- *Original prompt* is the user's prompt verbatim, as a blockquote; *Summary* is one paragraph;
- the requirements and scenarios of the grilling go into `## Capability: <name>` sections, one per lasting behaviour, as many as the type asks (see Step 3); never a `Source:` or `Contract:` line, and a `Change:` line where the grilling chose a marker;
- one keyword set, the one of the plan's language: Italian (`DEVE`, `NON DEVE`, `DATO`, `QUANDO`, `ALLORA`, `E`) for an Italian plan, English (`SHALL`, `MUST NOT`, `GIVEN`, `WHEN`, `THEN`, `AND`) for every other language;
- *Design* holds the decisions of the grilling, each with its reason;
- each step is one line, `` N. [ ] <text> — `path`[, `path`…] ``, naming at least one path; no step that only verifies, since Step 5 proves the scenarios after the last step, and no step for the living documentation (`CLAUDE.md`, `docs/`), which Step 6 updates after the last step. When the user asked for a prototype, step 1 is the prototype, written in the plan's language like every step, e.g. `` 1. [ ] UI prototype with `/en-wf:prototype`, then stop for review — `.task/<slug>/prototype/` ``;
- *Attachments* only when there are attachments, *Out of scope* for what is explicitly excluded. There is no *Open questions* section: a question still open is settled in the grilling, before the plan is written.

You are still in Plan Mode:
1. Write the plan into the plan file the Plan Mode system message names — that is the only file Plan Mode lets you write, and the one `ExitPlanMode` shows the user.
2. **Validate it** before showing it: run `en-wf-validate <plan file> --base .task/<slug>/`, with the absolute path of the plan file, from the repository's top level: the checks of the `Change:` lines look for the repo's `CLAUDE.md` in the folder the validator runs from. When the working directory is elsewhere, `cd` to the top level first, as a command of its own, and pass the plan folder's absolute path too: the validation command itself must start with `en-wf-validate` to run without a permission prompt. `--base` makes attachments and links resolve from the plan's folder, where they are, not from the Plan Mode file's. The command only reads.
   - **Exit 0** → go on.
   - **Exit 1** → one line per error, `file:line: <rule-id>: <message>`, with the rule ids of *Plan format* and *Requirement block format*: fix the plan file and run it again. After 3 rounds still failing, show the user the remaining errors and ask how to proceed.
   - **Command not found** (exit 127: the `en-wf` plugin is not installed or not enabled) → tell the user in one line, then go on without validating:
     > Piano non validato: plugin en-wf assente.
   - **Any other outcome** (exit 2, a usage error) is not about the plan: show it to the user and ask how to proceed.
3. Call `ExitPlanMode`. **The user's approval there is the confirmation to proceed** — do not ask for a separate **ok** afterwards.
4. If the user rejects it with feedback, you are still in Plan Mode: revise the plan file, validate it again as in point 2 and call `ExitPlanMode` again. Write nothing else until it is approved.
5. Once approved, copy the approved plan verbatim to `.task/<slug>/plan.md` and go straight to Step 5.

**Do not write any application code before the plan is approved via `ExitPlanMode`.**

### Step 5 — Execute

Only proceed once the plan is approved (Step 4).

Use `.task/<slug>/plan.md` as the working copy: execute each step in order, marking steps complete as you go. Before writing code, read and follow `docs/conventions.md` when `CLAUDE.md` has a `## Documentation` section, otherwise the convention documents `CLAUDE.md` / `AGENTS.md` point to. An external link (`http:` / `https:`) in them is followed when you have a tool to read it (e.g. the Atlassian MCP); otherwise name it in one line and go on.

**When step 1 is the UI prototype**, run `/en-wf:prototype` (UI branch) on the design the grilling settled, with `.task/<slug>/prototype/` as its capture folder: one variant showing the planned result, more only if the grilling left alternatives open. Tell the user how to open it (command, URL, `?variant=` keys), mark the step done and **stop** — no other plan step runs before the user's answer:

> Il prototipo rispecchia quello che ti aspetti? Proseguo con il piano o vuoi cambiare qualcosa?

- **Il prototipo va ritoccato** → iterate on it, then ask again.
- **Proseguo** → clean up as `/en-wf:prototype` describes: the prototype files leave the tracked tree for the capture folder, and the plan's own steps rewrite the chosen design properly — never promote the prototype code as is. Then go on with step 2.
- **Il piano va cambiato** → enter Plan Mode again, revise the remaining steps in the plan file, validate it as in point 2 of Step 4, get them approved via `ExitPlanMode`, update `.task/<slug>/plan.md` (step 1 stays checked), clean up the prototype as above and go on.

**User-facing strings are localized.** Reference every new user-facing string by a dot-notation key (e.g. `Text("module.feature.key")`, `String(localized: "module.feature.key")`) and add the key to `HostFlow/Resources/Localizable.xcstrings` (texts of `Info.plist` go in `HostFlow/Resources/InfoPlist.xcstrings`) with a real translation for both supported languages: `en`, the source language, and `it`. Never write the display text literally in code, and never stub `it` with the English string.

**There is no unit-test harness in this repo.** Verification is done by running things: the scenarios are proved by executing them (below), and whatever a step needs to be checked (e.g. the Debug build's output, the app launched and the managed block of `/etc/hosts` inspected) is run and its result reported as part of the step.

**After the last step, prove every scenario of the plan** on the delivered code — the plan has no verification step, the scenarios are its verification: execute each one — set up its GIVEN, perform its WHEN (run the command, send the request, walk the UI flow) and check its THEN. A scenario that does not hold is a defect of this task: fix the code and prove it again. Then report every scenario to the user, one line each, with how it was verified and its outcome:

```
<capability> › <scenario> — <test file and test name | what was executed> — <outcome>
```

Write that report as the text of the response that goes on with the next step, before its first call: a response holding text only ends the turn, so the report never goes out alone and the run does not wait for the user there.

A plan without requirements — a `refactor`, a `chore` without any, or a `/en-wf:to-plan` slice of types, CI or release work only — has no scenario to prove: its verification is the control actions of Step 7.

### Step 6 — Update the living documentation

After the last plan step, bring the repo's living documentation (`CLAUDE.md` and `docs/`) in line with the change, before the control actions, so that the code review reads it in the diff. The whole logic lives in the `en-wf` plugin: invoke it with the Skill tool, passing the plan's path:

```
Skill({ skill: "en-wf:update-docs", args: ".task/<slug>/plan.md" })
```

It skips by itself, in one line, on a repo that has not adopted the living documentation; otherwise it applies the plan's requirements to the capabilities, updates the rest without asking and validates the result, and its report says what it touched. **Write that report (or the skip line) to the user as it is, as the text of the response that runs the first control action of Step 7, before that call**: it is the only place where the user sees what changed in the documentation. A response holding text only ends the turn, so the report never goes out alone: the run does not stop there and does not wait for the user. When the skill is not available (the `en-wf` plugin is not installed or not enabled), say so in one line and go on with Step 7:

> Documentazione viva non aggiornata: plugin en-wf assente.

This step is never one of the plan's *Steps*: it runs after them, every time, whatever the plan's type.

### Step 7 — Run the control actions

After all plan steps and the `docs` step are complete, run the project's control actions in order:

1. `xcodebuild -project HostFlow/HostFlow.xcodeproj -scheme HostFlow -configuration Debug build CODE_SIGN_IDENTITY=-`

Behavior:
- **Stop at the first failing command** and report the failure to the user.
- Before modifying any non-feature code to satisfy a control action (e.g. adjusting specs, applying lint fixes), **ask for the user's approval** — skip the approval only when no changes are needed.

### Step 8 — Offer the code review, then run it yourself

Once the control actions are green, **ask (in Italian) and wait** — the review is never launched without the user's go-ahead:

> Control action verdi. Vuoi che lanci la code review sul diff prima del changelog? (sì / no)
>
> Puoi indicare l'effort insieme al sì — `low`, `medium`, `high`, `xhigh`, `max`. Senza indicazione uso `medium`.

Behavior:
- **Always offered, never automatic.** Wait for the answer. On **no** (or anything meaning skip), go straight to Step 9.
- On **sì**, launch Claude Code's built-in review:

  ```
  Skill({ skill: "code-review", args: "<effort> --max-findings all [<target>]" })
  ```

- **Effort** = whatever the user named alongside their **sì**; **`medium`** when they named none. Do not ask a second time to pin it down, and do not re-ask the effort if the user already gave it.
- **Always pass the effort explicitly**, `medium` included: with no level, `/code-review` reuses the last level the user typed by hand, which makes this step's outcome depend on an unrelated earlier session.
- **Always pass `--max-findings all`**: the user judges every finding below, so none is cut by the per-level cap. The option is sticky — it stays in effect for later manual `/code-review` runs until `--max-findings default` is passed.
- Pass **only** `<effort> --max-findings all [<target>]`. Never add `--fix` (the user picks which findings to fix, below) or `--comment` (nothing gets posted on the PR from here); never use `ultra` (a cloud review, a different product).
- Do not review the diff yourself instead — the review's value is that its findings come from independent reviewers, not from the same context that wrote the code.

**Scope** (once the user said **sì**):
- Default target is the current diff — leave `<target>` empty for uncommitted work; pass the commit range if the task already committed.
- **Untracked files the task created do not appear in a diff** and are exactly what a review silently misses. Before launching, `git add -N <path>` each one so it shows up in `git diff` (index-only, no content staged; undo with `git reset`). Report which files you did that for.
- Keep in mind what the review should be measured against: hard constraints from the task prompt, safety rules, and any part of the change that is **covered by construction rather than by test** (a reviewer cannot infer that from the diff). `/code-review` takes no free-form instructions, so this context goes into your read on each finding below, not into the launch.

**Reporting the findings.** `/code-review` runs as a background agent and its result arrives as a task notification — wait for it, do not move on to Step 9 in the meantime. When it lands, checking the findings is your job:
- present them ranked most-severe first, one line each (`file:line — summary`);
- for each one, open the cited code and say whether the problem it describes actually occurs there.

If the review comes back empty, say so plainly and go to Step 9.

Then **ask the user to judge them** (in Italian): a numbered list carrying, for each finding, your check of the code and whether it is worth fixing, followed by:

> Vuoi che li corregga tutti, solo alcuni (dimmi quali), o nessuno e li lasciamo come follow-up?

**Wait for that answer** — you launch the review, but you do not decide what to do with its findings.

- **Fix all / a subset** → apply exactly the fixes the user named; when they touch the repo's structure or behaviour, **run Step 6 again** first; then **re-run the Step 7 control actions** (`xcodebuild -project HostFlow/HostFlow.xcodeproj -scheme HostFlow -configuration Debug build CODE_SIGN_IDENTITY=-`) to prove nothing broke, then continue to Step 9 and Step 10. Do not fix findings the user did not pick.
- **None / follow-up** → continue straight to Step 9 and Step 10. The findings stay a follow-up the user decides on and drives.
- Either way, **note in the changelog entry** any finding that bears on what was delivered (fixed here, or left open).
- ⚠️ **Every branch must reach Step 9.** A findings branch that terminates in "stop" strands the task with no changelog and no archived plan, and nothing later will resume it. If a finding is one the remaining steps close by themselves (a missing changelog entry is Step 9), say so rather than reporting it as outstanding.
- **The one exception**: a finding that **invalidates the delivered work** — the change is wrong, not merely improvable. Then say so plainly and ask before archiving anything.
- **Hold Step 10 until the review outcome is known.** Archiving a plan that a finding is about to reopen is worse than waiting. Once the outcome *is* known — clean or not — Step 10 is unblocked and you proceed without waiting to be told.

### Step 9 — Update the changelog

Prepend an entry to the root `CHANGELOG.md`, inserted **directly under the `# Changelog` intro blurb** — above the topmost `## [` entry **and above any `**═══ vX.Y.Z — released YYYY-MM-DD ═══**` delimiter** sitting there (right after a release the delimiter is the first thing under the blurb, and an entry written below it would land in the version already released) — never appended at the bottom. Use `Edit` (or `Read` → in-memory splice → `Write`); never `cat >>`. Always write changelog entries in English.

Do **not** add a version delimiter line — develop (`pre`) and quality (`rc`) versions get no delimiter, and `Scripts/release.sh` (stable `rel` and `fix` releases on `main`) and `Scripts/full-release.sh` auto-stamp the `**═══ vX.Y.Z — released YYYY-MM-DD ═══**` line through `Scripts/stamp-changelog.sh`. Just add the dated entry at the top.

```markdown
## [<YYYY-MM-DD>] — <short title>

**Type:** <type>

### Changes
- <bullet per meaningful change>

### Files modified
- `path/to/file` — <what changed>
```

The living documentation files Step 6 wrote go under *Files modified* like any other file.

**Never reference `.task/` in the changelog.** Task folders are ephemeral — they are pruned periodically — so any pointer into them becomes a dead link. `**Ref:**` is only a ticket or an external link, never a plan/audit/analysis path; `.task/` files never appear under *Files modified*; no "plan archived" lines. If a finding from the plan matters for the reader, state it inline in the entry instead of linking to it.

### Step 10 — Mark the plan completed

Append the closing footer to `.task/<slug>/plan.md`, after its last section, without bold (*Plan format*, rule `plan-footer`):

```markdown
---

Completed: <YYYY-MM-DD>
Resolution: <one-line summary of how it was resolved>
```

Then move the working folder `.task/<slug>/` to `.task/completed/<slug>/` and report completion to the user. The completion message always carries in full, as it is, the report of the last Step 6 run (the one after the review fixes, when there was one), or its skip line, or the plugin-absent line: it is the message the user reads at the end, so the report reaches them even when it was not written in the middle of the run.

---

## Plan format

The plan `.task/<slug>/plan.md` written by the `/task` skill (also as its Plan Mode file, whatever its name) and by `to-plan` from a wayfinder spec. Rule ids, shared conventions and the requirement block itself are defined in *Requirement block format* below and not repeated here. A plan written by `to-plan` carries `Spec:`; a plan written by `/task` from a prompt does not.

### Skeleton

````markdown
# Plan: <title>

Date: <YYYY-MM-DD>
Type: feature | bugfix | refactor | chore
Spec: .wayfinder/<effort>/specs/<repo>.md

## Original prompt

> <the prompt verbatim; for a plan from a spec, the title of the slice>

## Summary

<one paragraph>

## Capability: <capability-name>

### Requirement: <name>

Change: modified | renamed from <existing name> | removed

<normative paragraph>

Contract: [<contract-name>](contracts.md#contract-<contract-name>)[, …]

#### Scenario: <name>

- **GIVEN** …
- **WHEN** …
- **THEN** …

## Design

<free text>

## Steps

1. [ ] <text on one line> — `path`[, `path`…]

## Attachments

- `<file>` — <description>

## Out of scope

- <one item per line>

---

Completed: <YYYY-MM-DD>
Resolution: <one line>
````

### Rules

#### Document

- **`plan-recognition`** (deterministic) — A document is a plan when its first line is an H1 starting with `# Plan: ` followed by a non-empty title. The validator recognises the format from this line, never from the file name, so the Plan Mode file is checked like `plan.md`.
- **`plan-header`** (deterministic) — After the title and one blank line, `Key: value` lines without bold, in this order: `Date:` (mandatory, `YYYY-MM-DD`), `Type:` (mandatory, one of `feature`, `bugfix`, `refactor`, `chore`), `Ref:` (optional), `Spec:` (optional). No other key.
- **`plan-spec-path`** (deterministic) — `Spec:` is the spec's path relative to `<product>`, with `/` separators, of the form `.wayfinder/<effort>/specs/<repo>.md`. The validator checks its form, not its existence: it compares against the attached `spec.md`.
- **`plan-sections`** (deterministic) — The H2 sections are, in this order: `## Original prompt` (mandatory), `## Summary` (mandatory), zero or more `## Capability: <name>`, `## Design` (optional), `## Steps` (mandatory), `## Attachments` (optional, see `plan-attachments-spec`), `## i18n keys` (optional), `## Out of scope` (optional). No other H2 is allowed: no `## Open questions`, no verification section.
- **`plan-change-repo`** (deterministic) — A plan, from a spec or from a prompt, allows the `Change:` line (*Requirement block format* below, *Change line*). For the existence checks of its requirement blocks (`req-change-target-exists`, `req-change-name-free`) the repo is the folder the validator is run from: `/task` and `to-plan` run inside the repo.
- **`plan-language`** (judgement) — A plan from a spec is written entirely in the language of the spec, so the verbatim copy never mixes two keyword sets. A plan from a prompt is written in the plan language of the `/task`.

#### Sections

- **`plan-original-prompt`** (deterministic) — `## Original prompt` holds only blockquote lines (`>`), at least one with text.
- **`plan-summary`** (deterministic) — `## Summary` is a single paragraph: no list, table, code block or subheading.
- **`plan-design`** (judgement) — `## Design` is the only free section: decisions taken in the grilling or in `to-plan` with their reason, data shapes and payloads, notes for resuming the plan.
- **`plan-steps`** (deterministic) — `## Steps` holds only a flat numbered list, at least one step, numbered from 1 without gaps; each step is one line `` N. [ ] <text> — `path`[, `path`…] `` (or `[x]` once done), with non-empty text and at least one path in backticks after ` — `. No sub-items, no subheadings.
- **`plan-no-verification-step`** (judgement) — No step only verifies: each scenario is proved after the last step, as the `/task` execution step says, and control actions cover plans without requirements.
- **`plan-attachments-entry`** (deterministic) — `## Attachments`, when present, holds only list lines `` - `<file>` — <description> ``, at least one, and each file exists in the plan's folder `.task/<slug>/` (for the Plan Mode file, the folder given with `--base`).
- **`plan-i18n-keys-entry`** (deterministic) — `## i18n keys`, when present, holds only list lines `` - `<key>` — <description> ``, at least one.
- **`plan-out-of-scope-entry`** (deterministic) — `## Out of scope`, when present, holds only list lines, one item each, at least one.
- **`plan-footer`** (deterministic) — The closing footer is optional and written only when the plan is archived. When present it comes after the last section: a `---` line, then `Completed: <YYYY-MM-DD>` and `Resolution: <one line>`, without bold, with blank lines allowed between them and nothing after. The `---` line ends the last section: the footer is not part of its content, and that section's rule does not apply to it.

#### Capabilities in a plan from a spec (`Spec:` present)

- **`plan-attachments-spec`** (deterministic) — `## Attachments` is mandatory and lists `spec.md`, the snapshot of the spec. It also lists `contracts.md` when the attached `spec.md` links to `contracts.md`.
- **`plan-requirements-from-spec`** (deterministic) — Zero or more requirements (a slice of types, CI or release only may have none). Each requirement appears in the attached `spec.md` under a capability with the same name, and its block (heading, `Change:` line, paragraph, `Contract:` line, scenarios) is identical to the spec's, line by line, except that the `Source:` line is left out (trailing spaces and runs of blank lines do not count, so leaving `Source:` out never leaves a double blank line). A requirement is copied whole: it is never split between two slices.
- **`plan-trace-from-spec`** (deterministic) — No `Source:` line (the `../issues/…` links do not resolve from `.task/<slug>/`; the trace stays in the attached `spec.md`). `Contract:` is copied as is and resolves on the `contracts.md` snapshot in the plan's folder.

#### Capabilities in a plan from a prompt (`Spec:` absent)

- **`plan-requirements-by-type`** (deterministic) — By `Type:`: `feature` and `bugfix` hold at least one requirement; `refactor` holds none, since it changes no behaviour; `chore` may hold some or none.
- **`plan-trace-from-prompt`** (deterministic) — Neither `Source:` nor `Contract:` lines: the plan's trace is `Ref:`, and without wayfinder there is no `contracts.md`.
- **`plan-bugfix-scenario`** (judgement) — In a bugfix, the scenario is the reproduction of the bug, with the corrected outcome.

## Requirement block format

The requirement block is the unit of behaviour shared by the per-repo spec (the wayfinder per-repo spec) and the `/task` plan (*Plan format* above), and reused as is by the capabilities of the living documentation (the `en-wf` capability format). It is never a document on its own: it lives inside one of those documents, whose format decides which trace lines and which `Change:` lines are allowed or mandatory. `contracts.md` never holds one (the wayfinder `contracts.md`).

### Rule ids

- Every rule has an id: a prefix naming the format (`req-`, `spec-`, `contracts-`, `plan-`, `claude-md-`, `router-`, `docs-`, `architecture-`, `conventions-`, `capability-`) followed by kebab-case words, e.g. `req-scenario-order`. `router-` names the rules of `docs/README.md`, `docs-` the rules of the whole living documentation set; both are defined in the `en-wf` living documentation format.
- Ids are stable: a rule keeps its id when its wording changes; a removed rule's id is never reused. Each id is defined in exactly one of the `en-wf` format files.
- Every rule is marked **deterministic** (checked by `en-wf-validate`) or **judgement** (left to whoever writes the document; the validator never reports it).

### Conventions shared by every format

- Structure is in English in every language: headings, header keys (`Repo:`, `Date:`, `Producer:`…) and trace lines (`Source:`, `Contract:`). Text inside sentences is in the language of the document. In a spec, a plan or `contracts.md` it is never declared: it is derived from the keyword set (*Keywords*). In the living documentation it is declared once, by the sentence of `CLAUDE.md` § Documentation (the `en-wf` `CLAUDE.md` format).
- Header lines are `Key: value`, one per line, without bold.
- Every file is read as UTF-8 with a trailing `\r` removed from each line and a leading byte order mark removed from the file: a CRLF file, or one with a BOM, gives the same errors, with the same line numbers, as the same file with LF line endings and no BOM.
- Lengths and limits count Unicode characters, never bytes.
- A relative link resolves from the folder of the document; when the validator is given `--base <dir>`, from `<dir>`. A link with an anchor `#contract-<name>` also needs the target file to hold `## Contract: <name>`.

### Skeleton

English keyword set:

```markdown
## Capability: <capability-name>

### Requirement: <requirement name>

Change: modified | renamed from <existing requirement name> | removed

<one normative paragraph, with at least one SHALL / MUST / SHALL NOT / MUST NOT>

Source: [<ticket title>](../issues/NN-<slug>.md)[, …]
Contract: [<contract-name>](contracts.md#contract-<contract-name>)[, …]

#### Scenario: <scenario name>

- **GIVEN** <precondition>
- **WHEN** <action or event>
- **THEN** <observable outcome>
- **AND** <continues the line above>
```

Italian keyword set, applied to a real requirement:

```markdown
## Capability: cie-sign-outcome

### Requirement: Lettura dell'esito via REST

Il backend DEVE esporre `POST /v1/eid/companion-sessions/outcome`, che risponde con l'esito risolto della sessione del `ctx` ricevuto. La lettura NON DEVE annullare la sessione né avere altri effetti.

Source: [Forma dell'API d'esito](../issues/03-api-esito.md)
Contract: [companion-session-outcome](contracts.md#contract-companion-session-outcome)

#### Scenario: Esito perso dal browser

- **DATO** una firma CIE riuscita il cui `SIGN_PROCESS_COMPLETE` non è arrivato al browser
- **E** il `ctx` della sessione è scaduto da meno di 24 ore
- **QUANDO** il browser chiede `outcome` con quel `ctx`
- **ALLORA** la risposta è `COMPLETED` con `complete` identico all'envelope OK emesso sul socket

#### Scenario: Firma ancora in corso

- **QUANDO** il browser chiede `outcome` per una firma CIE la cui catena non si è chiusa
- **ALLORA** la risposta è `PENDING`
```

The `Change:` line is left out for an added requirement, as in the example above. A removed requirement, in a spec (where `Source:` stays mandatory):

```markdown
### Requirement: Lettura dell'esito via polling

Change: removed

Source: [Forma dell'API d'esito](../issues/03-api-esito.md)
```

### Keywords

| Element | Italian | English |
|---|---|---|
| Normative words | `DEVE`, `DEVONO`, `NON DEVE`, `NON DEVONO` | `SHALL`, `MUST`, `SHALL NOT`, `MUST NOT` |
| Scenario lines | `DATO`, `QUANDO`, `ALLORA`, `E` | `GIVEN`, `WHEN`, `THEN`, `AND` |

Normative words count only in upper case, as whole words, outside inline code and fenced code blocks. Scenario keywords count as the bold word that opens a scenario line.

- **`req-keyword-set-single`** (deterministic) — A document uses one keyword set. The first keyword found in its requirement blocks (normative word or scenario keyword) fixes the set; any keyword of the other set in a requirement block is an error. A document without requirement blocks has no set.
- **`req-keyword-set-language`** (judgement) — The set matches the language of the document: Italian for Italian, English for English and for every other language.

### Rules

#### Headings

- **`req-headings`** (deterministic) — The block uses exactly three headings, each followed by one space and a non-empty name: `## Capability: <name>`, `### Requirement: <name>`, `#### Scenario: <name>`. Inside a capability no other heading of level 3 or deeper appears; a `### Requirement:` is always inside a capability and a `#### Scenario:` always inside a requirement.

#### Capability

- **`req-capability-name`** (deterministic) — The name is kebab-case, matching `^[a-z][a-z0-9]*(-[a-z0-9]+)*$`.
- **`req-capability-unique`** (deterministic) — A capability name appears once in the document. Two documents may share one.
- **`req-capability-no-preamble`** (deterministic) — Nothing but blank lines between the capability heading and its first `### Requirement:`.
- **`req-capability-has-requirement`** (deterministic) — A capability holds at least one requirement.
- **`req-capability-durable`** (judgement) — The name names a lasting behaviour, not the work of the change: no Jira keys, ticket numbers, `fix`, `new`, `nuovo`.

#### Requirement

- **`req-requirement-unique`** (deterministic) — A requirement name appears once in its capability.
- **`req-requirement-name`** (judgement) — The name is free text describing the behaviour, without Jira keys.
- **`req-requirement-paragraph`** (deterministic) — Right under the heading (under the `Change:` line, when there is one) comes exactly one paragraph: consecutive non-blank lines ended by a blank line, none of them a trace line, a list item, a table row, a fenced code block or a heading. Inline code is allowed. A list of cases becomes a series of scenarios. A `removed` block has no paragraph (`req-change-removed-block`, in *Change line*).
- **`req-requirement-normative`** (deterministic) — The paragraph contains at least one normative word of the document's keyword set. It does not apply to a `removed` block.
- **`req-requirement-no-code`** (judgement) — The paragraph describes behaviour, not code: no class or method names, no file paths (they go in the spec's *Areas involved*). Domain and contract identifiers (routes, error codes, event names) are allowed.
- **`req-trace-lines`** (deterministic) — After the paragraph (in a `removed` block, after the `Change:` line) and one blank line, and before the first scenario, come only the trace lines the document's format allows, on consecutive lines: `Source:` then `Contract:`, in this order, each at most once, each a comma-separated list of Markdown links `[<text>](<target>)`. Which of them is mandatory or forbidden is set by the wayfinder per-repo spec and *Plan format* above.
- **`req-trace-contract-link`** (deterministic) — Every link on a `Contract:` line has the form `[<contract-name>](contracts.md#contract-<contract-name>)`, with the same name in the text and in the anchor.
- **`req-trace-links-resolve`** (deterministic) — Every link on a trace line resolves to an existing file and, for a contract, to an existing `## Contract: <contract-name>` in it.
- **`req-contract-anchor`** (deterministic) — In a plan, every other link to `contracts.md` with an anchor, anywhere in the document, uses `#contract-<contract-name>` and resolves to an existing `## Contract: <contract-name>`. In a spec or in `contracts.md` the same check is `contracts-anchor` (the wayfinder `contracts.md`).
- **`req-requirement-has-scenario`** (deterministic) — A requirement holds at least one scenario, except a `removed` block.

#### Change line

A spec or a plan describes a change to the repo's behaviour; the living documentation of the repo (the `en-wf` capability format) describes the behaviour of today. The `Change:` line says what each requirement block of the change does to the living documentation. Which documents allow it is set by each format: the wayfinder per-repo spec and *Plan format* above allow it, a capability never holds it.

- **Identity.** A requirement is identified by its capability and its name. `## Capability: <name>` in a spec or a plan is the capability file `docs/capabilities/<name>.md` of the repo. Capabilities have no marker of their own.
- **`req-change-line`** (deterministic) — The `Change:` line is optional and appears at most once per block: right after the `### Requirement:` heading and one blank line, followed by one blank line. Its value is one of `modified` (the block replaces the whole paragraph and every scenario of the requirement with the same name), `renamed from <existing name>` (it replaces that requirement and gives it the block's name; `<existing name>` is non-empty) or `removed` (the requirement goes away). Without the line the requirement is added.
- **`req-change-removed-block`** (deterministic) — A block with `Change: removed` holds only its heading, the `Change:` line and the trace lines its document's format makes mandatory: no paragraph, no other line, no scenario.
- **`req-change-target-exists`** (deterministic) — A block with `Change: modified` or `Change: removed` names a requirement that exists, with that exact name, in `docs/capabilities/<capability>.md` of the repo; with `Change: renamed from <X>`, `<X>` exists there. The repo is resolved as the document's format says (the wayfinder per-repo spec, *Plan format* above). The check is skipped when the repo has not adopted the living documentation (no `CLAUDE.md`, or a `CLAUDE.md` without `## Documentation`).
- **`req-change-name-free`** (deterministic) — An added block, and the new name of a `renamed from` block, name no requirement that already exists in `docs/capabilities/<capability>.md` of the repo; a missing capability file holds no requirement. Same repo and same skip as `req-change-target-exists`.
- **`req-change-existing-name`** (judgement) — In `modified`, `removed` and `renamed from`, the existing name is quoted verbatim in the language of the repo, even when the document is written in another language. Only new names (added, new name of a rename) and the text are in the language of the document.
- **`req-change-choice`** (judgement) — Whoever writes the spec or the plan picks the marker by reading the living capability (on a repo that has not adopted the living documentation, from the code and the existing documents). A `modified` block rewrites the whole current text, paragraph and every scenario, not only what changes.
- **`req-change-capability-move`** (judgement) — Renaming a capability, or moving a requirement to another capability, is written as a `removed` block in the old capability plus an added block in the new one.

#### Scenario

- **`req-scenario-unique`** (deterministic) — A scenario name appears once in its requirement.
- **`req-scenario-lines`** (deterministic) — A scenario holds only list lines `- **<KEYWORD>** <text>`, one line each, with a scenario keyword of the document's set and non-empty text, with no blank line between them.
- **`req-scenario-order`** (deterministic) — Lines follow GIVEN (zero or more) → WHEN (one or more) → THEN (one or more). An AND line repeats the keyword of the line above it, so it never opens a scenario. Italian: DATO → QUANDO → ALLORA, `E` for AND.

#### Forbidden in the block

- **`req-no-cross-reference`** (deterministic) — No reference to another requirement or scenario. Matched case-insensitively, as whole words, anywhere in the block (paragraph, scenario names and lines): `vedi sopra`, `vedi sotto`, `come sopra`, `come sotto`, `idem`, `il requisito precedente`, `lo scenario precedente`, `come nello scenario`, `see above`, `see below`, `as above`, `as below`, `same as above`, `ditto`, `the previous requirement`, `the previous scenario`, `as in scenario`.
- **`req-self-contained`** (judgement) — The block makes sense without following its links: trace lines are trace, not content.
- **`req-no-delivery-content`** (judgement) — No delivery content (version bumps, changelog, build or verify commands, merge order): it is not behaviour, and each document's format says where it goes.
