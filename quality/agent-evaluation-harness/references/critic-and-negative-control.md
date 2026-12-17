# Critic and negative control

## Independent critic

- A **fresh model call**: no generator conversation, no chain of thought, no tools.
- A **separate system prompt** that asks only "does this candidate violate the contract?"
  and requires a verdict from a fixed set (`flagged`, `uncertain`, `no_issue_found`) plus
  non-empty evidence that names the contract rule and the business impact.
- Same or a different model; say which. A different model is stronger evidence.
- Validate the critic's answer like any other model output; an invalid audit fails the case.

## Why a negative control

A critic that approves everything produces 100% recovery. The control shows the critic
can refuse and the verifier can fail.

## Building one

1. Start from a faulty configuration and apply a patch that **looks right**: fixes most
   defects, and the stated reason is accurate as far as it goes.
2. Leave exactly one real defect that the contract forbids (for example a join that drops
   rows the contract says to keep).
3. Run the verifier on the patch: it must fail (record the observed result).
4. Ask the critic with the same prompt as in the evaluation: it must return `flagged`
   with evidence that names the remaining defect.
5. The control passes only if **both** hold. Exit non-zero otherwise.

Record the control's prompt and answer. In replay mode compare the rebuilt prompt with the
recorded one and refuse on drift.

## Reading results honestly

- 5/5 recovered with 0 wrong means five synthetic faults, not a general repair rate.
- If two faults were first classified `unknown` by a rules-based triage, report that and
  say what was changed afterwards (for example a new triage rule) and that it was changed
  after seeing the result.
- Report costs per case and in total; do not extrapolate.
- State that the critic and generator may share model biases.
