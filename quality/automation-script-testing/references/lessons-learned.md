# Lessons learned (real defects caught by tests)

Each entry: symptom → root cause → fix → the general rule.

## 1. Version picker chose the oldest release

- **Symptom:** a script meant to pick the newest action release ≥ 14 days old returned v1.0.0.
- **Cause:** `sort -t. -k1.2,1n -k2,2n -k3,3n -r` — keys with their own options (`n`)
  ignore the global `-r`, so the list was ascending.
- **Fix:** `sort -rV` (version sort).
- **Rule:** compare a new script's answer with a value obtained independently (here, a
  manual lookup) before trusting it.

## 2. Interpreter present but not runnable

- **Symptom:** "Python was not found" from a script that had checked `command -v python3`.
- **Cause:** on Windows, `python3` can be a Microsoft Store alias that exists on PATH
  but does not run.
- **Fix:** select the first candidate that actually executes: `"$c" -c 'pass'`.
- **Rule:** probe capabilities by running them, not by finding a file.

## 3. Prose counted as code

- **Symptom:** an artifact scanner reported 7 findings in an already migrated repo.
- **Cause:** it matched hook names inside a Markdown table that documented the migration.
- **Fix:** restrict code-usage checks to code/config file types.
- **Rule:** a "clean" fixture is mandatory; false positives erode trust as much as misses.

## 4. The fix removed true positives

- **Symptom:** after fix 3, findings on the original repo dropped from 96 to 48; whole
  categories vanished.
- **Cause:** the file-type filter anchored `$` against `file:line` strings, matching nothing.
- **Fix:** filter on the file field (`awk -F: '$1 ~ re'`).
- **Rule:** record per-category totals before a fix and diff them after (pinned numbers).

## 5. awk rewrote the regex

- **Symptom:** `awk: warning: escape sequence '\.' treated as plain '.'`.
- **Cause:** `awk -v re='\.ts$'` processes backslash escapes in `-v` values.
- **Fix:** pass via the environment: `RE="$re" awk '$1 ~ ENVIRON["RE"]'`.
- **Rule:** treat warnings as test failures; they often mean semantics changed.

## 6. Line-ending check reported CRLF that did not exist

- **Symptom:** `grep -l $'\r'` flagged 6 shell scripts; byte counts showed 0 CR.
- **Cause:** Git Bash's Windows `grep` handles CR specially.
- **Fix:** `git ls-files --eol` reports line endings as stored (`i/lf`, `i/crlf`) on every platform.
- **Rule:** verify a surprising result with a second, lower-level method (byte count).

## 7. Secret scan never ran, output looked clean

- **Symptom:** a gitleaks container scan printed nothing alarming.
- **Cause:** Git Bash rewrote the container path `/scan` into `C:/Program Files/Git/scan`;
  gitleaks exited with an error that the pipeline's `grep` filtered out.
- **Fix:** `MSYS_NO_PATHCONV=1`; assert exit code 0 and the "no leaks found" line.
- **Rule:** confirm the tool ran (rule 2 in SKILL.md).

## 8. Patterns starting with `--` became options

- **Symptom:** a provenance check reported "0 of 58" identical CSS declarations; the true
  answer was 58 of 58.
- **Cause:** `grep -qxF "--color-primary: ..."` parsed the pattern as an option; errors went
  to stderr and every comparison counted as "no match".
- **Fix:** `grep -qxF -e "$pattern"` (or `--` before patterns).
- **Rule:** always use `-e`/`--` for data-derived patterns and arguments.

## 9. Defense in depth hid an untested rule

- **Symptom:** disabling the push guard's "only this branch" rule left every guard test
  green (found by deliberately mutating the script).
- **Cause:** all "bad" test refs also carried forbidden history, so a second rule rejected
  them; no test exercised the branch-name rule alone.
- **Fix:** add cases that violate exactly one rule (a different branch and a tag, both
  on clean history).
- **Rule:** mutation-test critical scripts: break one rule at a time in a copy, confirm
  exactly the matching test fails, and verify each mutation was actually applied.

## 10. A test that compared two things at once

- **Symptom:** a test "proved" Secure cookies are withheld over HTTP by replaying a cookie
  against `localhost`.
- **Cause:** the cookie belonged to a different hostname, so it would be withheld anyway.
- **Fix:** same hostname, change only the scheme (HTTPS → HTTP).
- **Rule:** one variable per test (rule 5 in SKILL.md).
