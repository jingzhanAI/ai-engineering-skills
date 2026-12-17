---
name: rules-first-ai-ranking
description: Add an LLM recommendation step to an operational app where code decides who or what is allowed (hard rules) and the model only ranks and explains the candidates that pass, with strict answer validation, no silent fallback, a no-candidates short-circuit, and stored provenance. Use when adding AI ranking, suggestions, or "best option" explanations to scheduling, assignment, triage, or approval workflows.
---

# Rules-First AI Ranking

Outcome: a person reviews a short list of explained alternatives that are all legal by
construction. The model cannot add, invent, or reorder its way around a rule, a bad
model answer changes nothing, and every saved suggestion can be audited later.

## Design

| Choice | Reason |
| --- | --- |
| One rules function returns every candidate's verdict with evidence (`eligible[]`, `ineligible[]` with the failing rule) | The same function feeds the UI, the model, and approval; no second copy of the rules |
| Send the model **only** eligible candidates (plus a summary of other open gaps) | It cannot recommend someone illegal, and the prompt stays small |
| Nobody eligible → status `NO_ELIGIBLE`, **do not call the model** | "Nobody qualifies" is a result, not a prompt; no invented answer |
| Validate the answer before the first database write: ids in the eligible list, no duplicates, ranks exactly `1..n`, at most N items, non-empty reason | A rejected answer leaves the database untouched |
| On any failure return an error (HTTP 502) and **change nothing**; no rule-based fallback | A silent fallback hides model problems and mixes two sources of truth |
| Present alternatives for one slot, not a team | The person picks one; the prompt says the others will not be used |
| Store model name, eligibility evidence, time, and a fingerprint of the inputs with each suggestion | Audit, staleness checks, and reproducing "why did it say that" |
| A deterministic score is evidence and a prompt hint only | Rules decide who is allowed; the score never ranks on its own |

Prompt, validator, and error table: [references/validation-and-prompt.md](references/validation-and-prompt.md).
Test doubles, bad-answer cases, mutation checks: [references/testing.md](references/testing.md).

## Workflow

1. Put the hard rules in one module (`rules.py`) that returns per-candidate verdicts
   with a human-readable detail for each rule, including the failing ones.
2. Add `find_eligible(slot)` on top of it. Show the eligible list in the UI before any AI exists.
3. Add the AI step: build the payload from `find_eligible`, call the model, validate,
   then write the run and its suggestions in one transaction.
4. Add the no-candidates branch and the error path; make both visible in the UI.
5. Approval re-checks the rules against live data before it changes anything (see
   `reviewable-change-workflow`).
6. Test with a valid-answer test double, ten or more bad answers, and a file adapter so
   the whole flow runs without an API key.

## Cautions

- Never describe offline or hand-written model answers as live model output; label the
  model name and say so in screenshots and demos.
- Keep API keys in `.env` (ignored by git); without a key the app should refuse to
  generate and keep everything else working.
- Do not add a fallback "just in case"; if one is wanted, it is a separate, visibly
  labeled feature.
