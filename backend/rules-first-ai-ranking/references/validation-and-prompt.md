# Validation, prompt, and provenance

## Payload

```python
payload = {
    "slot": {"id": 12, "kind": "Toy Assembly", "date": "2026-12-19", "needs": "level 3+"},
    "eligible_candidates": [
        {"id": 4, "name": "Holly", "score_hint": 36.0,
         "facts": {"skill_level": 3, "home_match": False, "weekly_load": 4}},
    ],
    "other_open_gaps": [{"slot": "Reindeer Stables Night", "date": "2026-12-19"}],
}
```

Only facts the model needs to compare candidates. No names of people who are not eligible.

## Prompt rules (system message)

- Every candidate was already verified by code; do not re-judge eligibility and do not
  mention anyone who is not listed.
- Give up to N ranked **alternatives for this one slot**, not a team; one will be picked.
- Use only the facts provided; do not invent facts.
- Each reason is one or two plain sentences citing concrete facts.
- `other_open_gaps` is only for flagging a real conflict (same candidate best elsewhere).
- Reply with JSON only, no markdown fences:
  `{"summary": "...", "ranking": [{"rank": 1, "id": <int>, "reason": "..."}]}`

## Validator (raise on any problem)

```python
def validate_answer(text: str, eligible_ids: set[int], top_n: int = 3):
    obj = extract_json(text)                      # drop code fences, take the outermost {...}
    items = obj.get("ranking")
    if not isinstance(items, list) or not items:
        raise ValueError("ranking is missing or empty")
    if len(items) > top_n:
        raise ValueError(f"more than {top_n} alternatives returned")
    seen, ranks, out = set(), [], []
    for it in items:
        cid, rank, why = it.get("id"), it.get("rank"), (it.get("reason") or "").strip()
        if isinstance(cid, bool) or not isinstance(cid, int) or cid not in eligible_ids:
            raise ValueError(f"id {cid!r} is not in the eligible list")
        if cid in seen:
            raise ValueError(f"id {cid} appears twice")
        if isinstance(rank, bool) or not isinstance(rank, int):
            raise ValueError("every entry needs an integer rank")
        if not why:
            raise ValueError("empty reason")
        seen.add(cid); ranks.append(rank); out.append((rank, cid, why[:600]))
    if sorted(ranks) != list(range(1, len(out) + 1)):
        raise ValueError(f"ranks must be exactly 1..{len(out)}")
    out.sort()
    return [(c, w) for _, c, w in out], (obj.get("summary") or "").strip()[:400]
```

`bool` is a subclass of `int` in Python; reject it explicitly.

## Order of operations in the action

1. `find_eligible(slot)`; if empty: set status `no_eligible`, save a run with no
   suggestions, return. **Stop; no model call.**
2. Build payload, call the model, validate. Any exception: raise the error type that
   maps to HTTP 502 ("Nothing was changed"). No database write has happened yet.
3. In one transaction: mark older runs for this slot superseded, insert the run, the
   suggestions, and the detail rows (below), set the slot's status.

## Provenance stored with each suggestion

| Field | Purpose |
| --- | --- |
| `model` | Exact model string (or the adapter label) |
| `checks` (JSON) | The eligibility evidence shown to the person: each rule with its detail |
| `created_at` | When it was generated |
| `fingerprint` | Hash of every input that could change a rule outcome (see `reviewable-change-workflow`) |
| raw answer | Kept on the run for audit |

## Errors

| Situation | Result |
| --- | --- |
| No model configured | HTTP 503; schedule and eligible lists still work |
| Timeout, HTTP error, bad JSON, any validation failure | HTTP 502, nothing changed |
| Nobody eligible | HTTP 200, status `no_eligible`, zero suggestions |
