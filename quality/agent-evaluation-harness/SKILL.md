---
name: agent-evaluation-harness
description: Evaluate an LLM agent that proposes fixes or decisions by planting known faults, scoring every result with an independent deterministic verifier, adding an independent critic and a negative control, supporting a no-credentials replay mode, and reporting metrics with honest denominators, token cost, and scope. Use when you need evidence that an AI agent works rather than a demo, or when adding evaluation to a repair, review, or recommendation agent.
---

# Agent Evaluation Harness

Outcome: a command anyone can re-run that says how often the agent fixes planted faults,
how often it proposes something wrong, whether its critic can say "no", what it cost,
and what the numbers do not show. A reader without credentials can replay the recorded
decisions and still re-verify the results themselves.

## Design

| Choice | Reason |
| --- | --- |
| **Planted faults** on top of a known-good configuration; each must reproduce before the model is asked | A case that does not fail proves nothing |
| Truth is **calculated by hand**, with edge cases (ties, empties, missing values) | The expected result does not come from the code under test |
| **Independent scoring**: execute the candidate against the truth; ignore the model's claim | "The model says it is fixed" is not evidence |
| Model text never becomes executable code: edits are values picked from per-slot allowlists, validated before use | Safe to run on real tooling; invalid proposals are counted, not executed |
| **Independent critic**: fresh context, separate system prompt, sees the contract and the candidate, not the generator's reasoning | Catches plausible but wrong fixes the generator talked itself into |
| `recovered` = verifier passes **and** the critic finds no issue | Both gates, never one |
| A vetoed proposal is still scored on synthetic fixtures | Lets you report `wrong` and `missed_by_audit` |
| **Negative control**: a plausible patch with one real defect must be flagged **and** must fail the verifier | Proves the critic and the verifier can say no |
| **Replay mode**: recorded proposals and audits, verification re-run live, a fingerprint of the evaluation definition checked first | Reproducible without credentials; stale recordings are refused |
| Metrics with explicit denominators (`cases`, `scored`); failures stay in the denominator | No success rate that quietly drops failed runs |
| Token and cost accounting from provider usage, clearly labeled list price; fresh output file every run | Cost per fix; no overwritten evidence |
| Written scope statement ("one query template; synthetic data") | Results are not claimed to generalize |

Details: [harness design](references/harness-design.md),
[critic and negative control](references/critic-and-negative-control.md),
[testing the harness](references/testing-the-harness.md).
A runnable skeleton with scripted stand-ins for the model:
[assets/eval-harness-template.py](assets/eval-harness-template.py).

## Workflow

1. Write the contract in plain words, the known-good configuration, the allowlisted
   options per slot, and 4-6 faults (single faults plus one combined).
2. Compute the expected results by hand; run the clean control (good configuration must pass).
3. Implement the verifier and `candidate()` validation; unit-test both before any model call.
4. Add the generator and critic prompts; use a scripted model first so the harness is tested.
5. Add replay, the fingerprint, metrics, and the negative control; run all of them offline.
6. Run once live (one attempt per case), commit the recording and its metrics, and write
   the results page: table per case, totals with denominators, cost, reproduction commands,
   and what the results do not show.
7. Re-run the replay in CI; it needs no credentials.

## Cautions

- Do not tune prompts on the evaluation cases and then report the same cases; say if you did.
- Report a single live run as one run. Do not describe five synthetic cases as a benchmark.
- Provider usage can be missing for failed requests; say that billing is the source of truth.
- Never put real data or secrets into recordings; they are committed.
