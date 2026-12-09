# Pre-publication review

Review the exact set of files that will be published, plus the commit metadata.

## Export the publish set

```sh
OUT="$(mktemp -d)"
git ls-files -co --exclude-standard | while IFS= read -r f; do
  mkdir -p "$OUT/$(dirname "$f")"; cp "$f" "$OUT/$f"
done
```

Scanning the working directory instead mixes in `node_modules`, virtualenvs, build
output, and real `.env` files, producing noise and false confidence.

## Checks

| Check | Method | Pass condition |
| --- | --- | --- |
| Secrets in files | `gitleaks dir "$OUT" --redact` | exit 0, "no leaks found" |
| Secrets in history | `gitleaks git . --log-opts=<ref> --redact` | exit 0 |
| Platform identifiers | grep for hostnames, resource IDs, client IDs, internal URLs | 0 matches |
| Personal data | grep for institutional emails/domains, names, local paths | only intended matches (e.g. `example.com`) |
| Commit metadata | `git log --format='%an %ae %cn %ce' <ref>` | noreply identity only |
| Env files | `git ls-files` filter for `.env*` | only `.env.example`, secret values empty |
| Licenses | lockfiles + installed package metadata | no copyleft surprises in shipped code |
| Provenance | compare files with the original template/export | each file's origin and terms known |

Always confirm the scanner actually ran: check its exit code and summary line. Example
trap: in Git Bash, `docker run -v "$DIR:/scan"` rewrites `/scan` into a Windows path and
the scan fails silently; set `MSYS_NO_PATHCONV=1`.

## Licenses

- Classify runtime (shipped) separately from dev tooling (not shipped).
- npm: read `license` from each `node_modules/<pkg>/package.json` for non-dev entries of
  `package-lock.json`.
- Python: `importlib.metadata` `License-Expression`, `License`, or classifiers.
- Common findings: LGPL libraries used unmodified (fine for source; keep license text
  when distributing images), MPL dev tools (not shipped), missing license fields for
  platform-specific optional binaries (check upstream).

## Provenance and ownership

Classify each published file:

| Origin | Question to answer |
| --- | --- |
| Vendor/framework template | Which license? Keep attribution (e.g. Apache-2.0 notices) |
| Generated inside a vendor platform (including AI-generated) | Who owns it under the platform agreement? |
| Written by the user | Any employer/institution policy? |

Do not add a LICENSE while ownership is unresolved; keep the repository private.

## Report

Summarize per check with counts, never secret values. Include open questions
(ownership, license) as explicit decisions for the user.
