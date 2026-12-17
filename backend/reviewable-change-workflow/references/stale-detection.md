# Stale detection

## Fingerprint

Hash, per input group, everything that can change whether a proposal is still valid:

```python
def fingerprint_parts(conn, slot_id) -> dict:
    slot = slot_row(conn, slot_id)
    parts = {
        "slot":     [slot["id"], slot["date"], slot["shift"], slot["occupant_id"], slot["needs"]],
        "roster":   rows(conn, "SELECT id, active, skills, shifts, limits FROM people ORDER BY id"),
        "absences": rows(conn, "SELECT ... FROM absences WHERE status='active' AND <covers slot date>"),
        "nearby":   rows(conn, "SELECT ... FROM assignments WHERE date BETWEEN ? AND ?", lo, hi),
        "limits":   [global_limit(conn)],
    }
    return {k: sha256(dumps(v))[:16] for k, v in parts.items()}
```

Store the per-group hashes with the proposal. Comparing group by group also tells the
person **why** it is stale ("a call-out for that day changed", "other assignments around
that day changed").

| Include | Leave out |
| --- | --- |
| Anything a hard rule reads | Drift that only changes ranking prose (for example weekly load), because approval re-checks the rules on live data anyway |
| Neighbors the overlap rule looks at (one day either side if shifts cross midnight) | Unrelated slots on other days |

## When to refresh

Call `refresh_staleness(conn)` at the end of every action that can change an input
(recording an absence, approving, placing, editing a person's limits). It recomputes the
fingerprint of each open proposal and marks it stale if any group differs, with a reason.

## Statuses

| Object | Values |
| --- | --- |
| Issue | `open`, `no_eligible`, `resolved`, `left_uncovered`, `cancelled` |
| Run | `current`, `stale`, `superseded`, `declined`, `closed` |
| Suggestion | `pending`, `approved`, `rejected`, `not_chosen`, `stale`, `superseded` |

The UI shows an **Out of date** banner with a refresh button on stale runs and disables
Approve; approval is also blocked server-side.

## Approve, in order

1. Load the suggestion and its run; if stale or superseded: **409** with the reason.
2. Re-run the hard rules on live data; if blocked: **422** with the failing rules.
3. Call the edit action's `.raw` (same transaction): unassign the outgoing, place the new.
4. Resolve the issue; mark the chosen suggestion `approved`, siblings `not_chosen`.
5. `refresh_staleness`: other open runs near that day become stale (conservative).
6. Audit row, commit.

## Tests

- Change an input (record an absence for a candidate), expect 409 on approve.
- Approve one proposal, expect a same-day sibling to become stale.
- A far-away day is **not** stale (counter-test, so staleness is not "everything").
- Force an error between steps 3 and 5 and assert nothing changed.
