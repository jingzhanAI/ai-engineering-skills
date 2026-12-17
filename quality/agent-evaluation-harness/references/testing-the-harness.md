# Testing the harness itself

The harness is code people will trust; test it before it sees a model.

## Tests worth having

| Test | Asserts |
| --- | --- |
| Frozen contract | A committed recording's fingerprint equals `fingerprint()`; case names match; `metrics(recorded cases)` equals the stored metrics; each recorded proposal applied to its faulty slots gives `BASE`; each recorded audit is valid |
| No model code executes | `candidate()` raises for a value with injected text, an empty `edits`, an unknown slot, and a no-op edit |
| Replay cannot reach a provider | `ask("replay", ...)` without a recording raises |
| Failure denominators | A failed case counts in `cases` but not in `scored`; with no recoveries the mean time is `None`, not zero |
| Provider contract | With the SDK mocked: usage rows are built from the response, no tools are sent, an incomplete stop reason or unexpected caching fails the case |
| Clean control | `verify(BASE)` passes; every fault in `CASES` fails `verify` on its own |
| Both directions of the whole run | A scripted good model exits 0; a scripted weak model (partial fixes) exits non-zero; a critic that vetoes a correct fix also exits non-zero (recovery needs both gates) |
| Negative control both ways | A critic that flags passes the control; a rubber-stamp critic fails it |
| Fresh output | Running twice with the same `--out` refuses the second time |

## Mutation checks

Break one rule at a time in a copy and expect the matching test to fail:

| Mutation | Expected failing test |
| --- | --- |
| `recovered` ignores the critic | the vetoing-critic run (it must not recover) |
| `candidate()` skips the allowlist | the injection test |
| Replay skips the fingerprint check | the frozen-contract or replay test |
| `scored` counts failed cases | the denominators test |
| Output file is overwritten | the fresh-output test |

See `automation-script-testing` for the general method.
