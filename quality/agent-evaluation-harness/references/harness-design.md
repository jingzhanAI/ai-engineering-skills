# Harness design

## Parts

| Part | Contents |
| --- | --- |
| Contract | One paragraph stating what correct output means (given to generator and critic) |
| `OPTIONS` | Per slot, the only values a proposal may use |
| `BASE` | The known-good value per slot |
| `CASES` | Fault name to the slots that differ from `BASE`; include one combined fault |
| Truth | Fixtures with hand-calculated expected results, including edge cases |
| `verify(slots)` | Executes the candidate against the truth; returns `passed` plus details |
| `candidate(slots, proposal)` | Validates the proposal (see below) and returns the fixed slots |
| `ask(...)` | The only place a model is called; returns parsed JSON and appends a usage row |
| `run_case` | Reproduce fault, ask generator, validate, ask critic, verify, record |
| `metrics(rows)` | Counts and rates with denominators |
| `fingerprint()` | Hash of everything that defines the evaluation |

## Validating a proposal

Reject (count as a failure, never execute) when: the answer is not an object with
`edits` and a non-empty `reason`; an edit names an unknown slot; a value is not in that
slot's allowlist; or the edits do not change anything. Test with injection-like strings
(a value containing `;` and a statement, an empty dict, an unknown slot).

## Recording one case

```json
{"before": {"passed": false, "mismatches": []}, "proposal": {"edits": {}, "reason": ""},
 "audit": {"verdict": "no_issue_found", "evidence": "..."},
 "after": {"passed": true}, "recovered": true, "seconds": 9.3,
 "usage": [{"model": "...", "input": 2, "output": 491, "usd": 0.0099}]}
```

A case that raises is recorded as `{"failure": "<ExceptionType>"}` and stays in `cases`.

## Metrics

| Metric | Definition |
| --- | --- |
| `success_rate` | `recovered / cases` |
| `wrong_rate` | `wrong / scored`, where `scored` are cases that reached verification |
| `missed_by_audit` | Wrong proposals the critic approved |
| mean time to recover | Over recovered cases only; start the clock after the failing run, before the first model call |
| tokens, cost | Summed from provider usage; label as list-price equivalents when a subscription is used |

Exclude connection probes from usage. If caching appears when it was not expected, fail
the case rather than reporting a misleading cost.

## Replay

Load a recording, check `fingerprint` and the case names, reuse the recorded `proposal`
and `audit`, and run `verify` live. `ask()` in replay mode raises if called without a
recording, so a replay can never reach a network. Replay time excludes model inference;
say so.

## Fresh output

Refuse to run if the output file exists; write it after every case so a crash leaves the
finished cases on disk.

## Results page (what to publish)

1. Table per case: initial result, repaired result, seconds.
2. One line of totals with denominators.
3. Token and cost table.
4. Reproduction commands for replay and for a live run.
5. Scope: number of cases, shared templates, synthetic data, one attempt per case, which
   model, what was tuned and what was not.
