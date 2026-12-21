# SPEC-NNN: <short title>

<!-- Copy this file to specs/SPEC-NNN-<slug>.md and the check file
     _TEMPLATE.hil.json to specs/SPEC-NNN-<slug>.hil.json.
     A spec is the single source of truth for one feature. Claude implements
     it without asking back, so everything it needs must be written here.
     Keep each requirement testable: if the HIL gate or the build cannot
     check it, say how a human verifies it. -->

| Field    | Value |
|----------|-------|
| Status   | Draft / Ready / Implemented / Verified |
| Owner    | <name> |
| Depends  | SPEC-xxx, or none |
| HIL file | `specs/SPEC-NNN-<slug>.hil.json` |

## Goal

One or two sentences: what the feature does and why.

## Requirements

Number every requirement; tests and commits refer to the IDs.

- **R1** The ... shall ...
- **R2** ...

## Interfaces

Functions, files, RTT output lines, pins, priorities this spec adds or changes.
Exact RTT line formats belong here, because the HIL gate parses them.

## Constraints

- Static allocation only (no heap). No HAL. Headers included by bare name.
- Must not change: <modules or behaviour other specs rely on>.

## Acceptance criteria

Each line maps to a check in the `.hil.json` file (same name), or says
"build" (must compile with 0 warnings) or "manual" (how a human checks it).

| ID  | Criterion | Verified by |
|-----|-----------|-------------|
| AC1 | ... | HIL: `<check name>` |
| AC2 | Builds with 0 warnings | build |

## Out of scope

What this spec deliberately does not cover.

## Notes

Background, open questions, links. Anything here is informative, not required.
