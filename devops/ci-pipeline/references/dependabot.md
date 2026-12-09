# Dependabot

```yaml
version: 2
updates:
  - package-ecosystem: github-actions
    directory: /
    schedule: { interval: weekly }
    cooldown: { default-days: 14 }       # same rule as manual pinning

  - package-ecosystem: npm
    directory: /frontend
    schedule: { interval: weekly }
    cooldown: { default-days: 14 }
    groups:
      frontend-minor-and-patch: { update-types: [minor, patch] }

  - package-ecosystem: uv
    directory: /backend
    schedule: { interval: weekly }
    cooldown: { default-days: 14 }
    groups:
      backend-minor-and-patch: { update-types: [minor, patch] }

  - package-ecosystem: docker
    directories: [/backend, /frontend]
    schedule: { interval: weekly }
```

## Triage the first wave

Enabling Dependabot on an existing project usually opens several **major** updates at
once. CI runs on each, but green CI is not the whole decision:

| Update | Typical decision |
| --- | --- |
| Runtime major beyond the project pin (Node image, `@types/node`) | Close, or upgrade the pin (`.nvmrc`, base images, types) together in one change |
| Half of a coupled pair (`react-dom` without `react`) | Do not merge; plan the framework upgrade as its own change |
| Base image minor/major (Python, nginx) | Merge if CI is green; check release notes for breaking defaults |
| Lint/tooling majors | Merge if CI is green; may need config changes |

Reduce noise for majors you upgrade deliberately:

```yaml
    ignore:
      - dependency-name: "node"
        update-types: ["version-update:semver-major"]
      - dependency-name: "react*"
        update-types: ["version-update:semver-major"]
```
