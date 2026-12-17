# Actions, transactions, audit

## Registry and decorator

```python
import functools
from dataclasses import dataclass
from typing import Callable

@dataclass
class ActionType:
    name: str
    run: Callable
    summary: str
    params: dict      # name -> type/description, shown by GET /actions
    edits: list[str]  # tables it can change, shown by GET /actions
    needs_llm: bool = False

REGISTRY: dict[str, ActionType] = {}

def action(name, summary, params, edits, needs_llm=False):
    def deco(fn):
        @functools.wraps(fn)
        def run(conn, *a, **kw):
            try:
                out = fn(conn, *a, **kw)
                conn.commit()
                return out
            except BaseException:
                conn.rollback()
                raise
        run.raw = fn          # compose inside another action's transaction
        REGISTRY[name] = ActionType(name, run, summary, params, edits, needs_llm)
        return run
    return deco
```

`replace` calls `unassign.raw(...)` and `place.raw(...)` so all three steps share one
transaction; calling the decorated versions would commit in the middle.

## Endpoint

`POST /actions/{name}` binds the JSON body to the function with
`inspect.signature(fn).bind(conn, **body)`; unknown or missing parameters become HTTP 400.
Errors map to status codes in one handler:

| Exception | Status | Meaning |
| --- | --- | --- |
| validation / bad parameters | 400 | Caller error |
| not found | 404 | |
| occupied / stale | 409 | State conflict |
| rule violation | 422 | Rules say no |
| model failed | 502 | Nothing changed |
| model not configured | 503 | |

## Audit

```python
def audit(conn, actor, action_name, detail: dict):
    conn.execute("INSERT INTO audit_log(at, actor, action, detail) VALUES (?,?,?,?)",
                 (now(), actor, action_name, dumps(detail)))
```

Call it before returning from the action, never after `commit()`. Store IDs and labels
people can read (`Approved Tinsel for Toy Assembly Day 2026-12-17; 6/6 rule checks passed`),
and render the log as sentences, not raw JSON.

## Rules for the edit actions

- **Place** snaps times to the slot's own definition and raises "occupied" instead of
  overwriting; a unique partial index on the slot column backs this at the database level.
- **Replace** requires the slot to be vacant and the new person to pass the rules.
- **Reset** restores the baseline exactly (including derived times and labels), is
  idempotent, and closes open issues and proposals with a reason.
- Actions never pick a replacement themselves; choosing is a separate, reviewed step.
