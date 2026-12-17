# Mutation checks for application rules

The same discipline as for scripts, applied to business rules in an application.

## Procedure

1. List the rules that matter (the ones that, if wrong, produce a confident wrong result):
   eligibility checks, validation of model output, stale checks, "never overwrite".
2. For each, write the smallest edit that breaks it (flip a comparison, skip a call,
   drop a check). Assert in the script that the edit really applied (the old text
   occurred exactly once) so a typo cannot pass as "caught".
3. Run the suite. Exactly the tests for that rule should fail, and no others.
4. Restore the file (copy back from a backup, then diff to confirm) and run the suite green.
5. Add one **control** mutation that should *not* fail anything (for example a comment-only
   or equivalent edit); if tests fail, they are testing the wrong thing.

## Worked list (scheduling app with an AI ranking step)

| Mutation | Test that must fail |
| --- | --- |
| Place action overwrites an occupied slot | place-never-overwrites |
| Replace action skips the eligibility check | replace-requires-eligible |
| Ranks `1..n` not enforced | bad-rank cases |
| Ids not checked against the eligible list | outside-id case |
| Model called when nobody is eligible | no-candidates test |
| Reset forgets to restore shift times | reset-restores-times |
| Reset keeps absence flags | reset-clears-absences |
| Approve ignores stale | approve-stale-409 |
| Branch header ignored | branch-isolation |
| Touching shifts counted as overlapping | back-to-back-shifts-allowed |

Eleven mutations, ten caught plus the control: the test suite was proven to react to
each rule, not just to pass.

## Counter-tests

Pair every "blocks" test with an "allows" test (back-to-back shifts allowed, a far-away
day is not stale). Without the counter-test, a rule that blocks everything also passes.
