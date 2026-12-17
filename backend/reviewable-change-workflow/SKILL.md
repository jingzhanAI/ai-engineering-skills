---
name: reviewable-change-workflow
description: Structure a human-approved change workflow in a FastAPI or similar backend - named action functions that each run in one transaction and write an audit row, suggestions that go stale when their inputs change, approval that rejects stale suggestions and re-checks the rules, and throwaway database branches for trying actions before touching real data. Use when people must review proposals before they change data, or when you want safe dry runs of data-changing operations.
---

# Reviewable Change Workflow

Outcome: nothing changes data except a small, listed set of named actions; every action
is atomic and audited; a person can only approve a proposal that is still true; and any
action can be rehearsed on a disposable copy of the database first.

## Design

| Choice | Reason |
| --- | --- |
| Each write is a **named action** in a registry (name, summary, parameters, what it edits) | The set of ways data can change is small, listable, and testable |
| A decorator runs the action in one transaction: commit on success, rollback on any exception; the undecorated `.raw` function is kept for composing | Multi-step edits (unassign + place + resolve) are one edit, never half-applied |
| The audit row is written inside the same transaction | No change without a record, no record without a change |
| Proposals store a **fingerprint** of every input that can change a rule outcome | Staleness is detected by comparison, not guessed |
| Any relevant change marks open proposals stale; approving a stale one returns HTTP 409 | Nobody approves something that is no longer true |
| Approval re-runs the hard rules on live data (HTTP 422 if blocked), then calls the edit action | A missed staleness signal still cannot break a rule |
| Approval also marks other proposals it affects as stale | One decision invalidates its siblings |
| A **branch** is a copy of the database; requests with a branch header run against it | Rehearse, diff, then promote or discard; main stays untouched |

Details: [actions and audit](references/actions-and-audit.md),
[stale detection](references/stale-detection.md), [branches](references/branches.md).

## Workflow

1. List the edits the product needs as verbs (`Replace`, `Place`, `Unassign`, `Reset`);
   implement each as an action; expose `GET /actions` and `POST /actions/{name}`.
2. Write the rules module first (see `rules-first-ai-ranking`); every action that places
   or replaces calls it, and the "never overwrite an occupied slot" check lives in the action.
3. Add proposals (runs and suggestions) with a fingerprint, statuses, and a reason when stale.
4. Implement approve, reject, and dismiss on top of the actions. Approve order: reject
   if stale, re-check rules, call the edit action, resolve the issue, mark affected
   proposals stale.
5. Add branches if people (or you) need to rehearse; show a banner in the UI when a
   branch is active.
6. Test atomicity (force an error mid-action, assert nothing changed), staleness
   (change an input, assert 409), and branch isolation (main unchanged until promote).

## Cautions

- Promote overwrites main: save a backup first, and never promote without being asked.
- Mark stale conservatively; a refresh is cheap, an approved wrong change is not.
- A single worker is enough for SQLite; do not share one connection between requests.
