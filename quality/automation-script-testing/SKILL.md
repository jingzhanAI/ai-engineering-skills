---
name: automation-script-testing
description: Write and verify automation scripts (Bash, small Python tools, CI steps, scanners, git hooks) so they are correct, portable across Linux, macOS, and Git Bash on Windows, and proven by tests that fail when they should. Use when creating or reviewing a script whose output people will trust, especially checks, scanners, and security gates.
---

# Automation Script Testing

A script that reports "PASS" or "0 findings" is only as good as the evidence that it can
report "FAIL". Most script bugs found in practice were not crashes; they were confident,
wrong answers.

## Rules

1. **Test both directions.** Every check needs a fixture that must pass and one that
   must fail (or a deliberately injected defect). A check never seen failing is unproven.
2. **Confirm the tool ran.** Assert the exit code *and* a summary line ("N scanned",
   "no leaks found"). Silence or empty output is not success.
3. **Pin expected numbers before changing code.** Record totals (findings per category,
   files scanned) on known fixtures; after a fix, compare. A fix for a false positive
   must not drop true positives.
4. **Regression-test the fix itself.** Reintroduce the bug, watch the test fail, restore.
5. **Validate the test, not just the code.** Each test must change one variable; a
   comparison that differs in two ways proves nothing (lesson 10). For layered checks,
   include cases that violate exactly one rule (lesson 9).
6. **Mutation-test critical scripts.** In a copy, break one rule (assert the edit was
   applied), run the suite, and expect exactly the matching test to fail.
7. **Prefer portable primitives** listed in
   [references/cross-platform-pitfalls.md](references/cross-platform-pitfalls.md).
8. **Never print secrets** from checks; report file, commit, rule, or counts.

## Workflow

1. Write the script with `set -euo pipefail` (or `-uo` when collecting multiple
   failures), `--help`, and documented exit codes (0 pass, 1 findings, 2 usage).
2. Build fixtures at test time in a temp directory (synthetic git repos, trees, files);
   construct sensitive-looking strings by concatenation so the test file itself does not
   trip scanners.
3. Use the harness in [assets/test-harness.sh](assets/test-harness.sh)
   (`expect_exit`, `expect_output`, `expect_no_output`) and run it in CI on Linux.
4. Run once on the developer's platform too (often Git Bash on Windows).
5. When a test exposes a bug, add the case to the suite and to the lessons log.

Case studies with root causes and fixes:
[references/lessons-learned.md](references/lessons-learned.md).

The same discipline for application rules (eligibility, validation of model output,
stale checks), with a worked mutation list:
[references/app-rule-mutation-checks.md](references/app-rule-mutation-checks.md).
