# Workflow hardening

```yaml
name: CI
on:
  push:
    branches: [main]
  pull_request:
  workflow_dispatch:

permissions:
  contents: read            # least privilege; widen per job only when needed

concurrency:
  group: ci-${{ github.ref }}
  cancel-in-progress: true  # a newer push cancels the outdated run

jobs:
  example:
    runs-on: ubuntu-latest
    timeout-minutes: 15     # bound runaway jobs
    steps:
      - uses: actions/checkout@<40-char-sha> # vX.Y.Z
        with:
          persist-credentials: false        # no token left in .git/config
```

| Practice | Threat it addresses |
| --- | --- |
| `permissions: contents: read` | A compromised step cannot push, release, or edit issues |
| Pin `uses:` to full commit SHA, tag in a comment | Moved or hijacked tags |
| Prefer releases ≥ 14 days old | Freshly published malicious releases |
| Read the pinned commit's `action.yml` | Inputs renamed between majors (silent no-ops) |
| `persist-credentials: false` | Later steps or artifacts reading the git token |
| Generated per-run secrets via `$GITHUB_ENV` | Long-lived secrets in repository settings |
| Pin container images by digest (`image@sha256:...`) | Mutable image tags |
| `timeout-minutes` on every job | Hung jobs burning minutes |
| `if: failure()` log step, `if: always()` cleanup | Undiagnosable failures, leaked resources |

Generate per-run secrets:

```yaml
- name: Generate CI-only secrets
  run: |
    echo "JWT_SECRET=$(openssl rand -base64 48)" >> "$GITHUB_ENV"
    echo "DB_PASSWORD=$(openssl rand -hex 16)" >> "$GITHUB_ENV"   # hex: URL-safe
```

Local YAML check (note: PyYAML parses the key `on` as `True`; GitHub does not):

```sh
python -c "import yaml; print(list(yaml.safe_load(open('.github/workflows/ci.yml'))['jobs']))"
```
