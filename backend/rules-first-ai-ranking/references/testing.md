# Testing an AI ranking step

## Three adapters, one interface

`llm.complete(system: str, user: dict) -> str`

| Adapter | Use |
| --- | --- |
| Real client (HTTP to the provider, standard library is enough) | Production; needs a key |
| Test double that reads the payload and returns a **valid** answer ordered by the score hint | Unit and flow tests; deterministic |
| File adapter: writes `<dir>/<slot>.prompt.json`, reads `<dir>/<slot>.response.json`, raises if the answer file is missing | Offline demos, screenshots, and manual review without an API key |

The file adapter is selected by configuration (for example `AI_PROVIDER=manual`). Anything
produced through it must be labeled as such in the model name and in published demos.

## Bad-answer table (parametrize; each must return the error and change nothing)

| Bad answer | Why it matters |
| --- | --- |
| Not JSON / empty string | Provider outage, refusal text |
| `ranking` missing or empty | Schema drift |
| An id that is not in the eligible list | The model tried to bypass the rules |
| Same id twice | Double-counting one candidate |
| Ranks `[1, 3]`, `[2, 3]`, `[1, 1]` | Not exactly `1..n` |
| More than N items | Prompt ignored |
| `rank` or `id` is `true`, a string, or a float | Type confusion |
| Empty reason | Unexplained recommendation |

After each: assert the HTTP status, assert zero new suggestion rows, assert the slot's
status is unchanged, and assert the previous run (if any) is still the current one.

## Other tests worth having

- Nobody eligible: model double raises if called; the test passes only if it is not.
- No model configured: 503, other endpoints unaffected.
- Failed regenerate keeps the previous run and its suggestions.
- Oracle test: the rules engine agrees with an independent, deliberately naive
  re-implementation over every (candidate, slot) pair in the dataset.

## Mutation checks (break one rule, expect exactly the matching test to fail)

| Mutation | Expected failing test |
| --- | --- |
| Do not enforce ranks `1..n` | the rank cases of the bad-answer table |
| Do not check ids against the eligible list | the outside-id case |
| Call the model even when nobody is eligible | the no-candidates test |
| Skip the eligibility re-check at approval | approval-blocked-by-rule test |

Restore each file afterwards and run the full suite again; it must be green.
