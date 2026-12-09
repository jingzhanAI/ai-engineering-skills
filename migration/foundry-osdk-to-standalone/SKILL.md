---
name: foundry-osdk-to-standalone
description: Migrate a Palantir Foundry Developer Console / OSDK React application to a standalone stack (React + TypeScript frontend, FastAPI + PostgreSQL backend, Docker), preserving UI, design system, and business logic. Use when analyzing or executing an exit from Foundry-hosted OSDK apps, generated SDKs, Ontology object types, or Foundry OAuth.
---

# Foundry OSDK App → Standalone Full Stack

Outcome: the same screens and business rules running on your own backend and database,
with no Foundry dependencies, credentials, or identifiers left, and every phase
verifiable on its own.

## Workflow

1. **Inventory** with `scripts/scan-foundry-artifacts.sh <repo>`: platform files,
   `@osdk/*` dependencies, the generated `@<app>/sdk` package and the object types it
   exports, hook usage, OAuth, meta tags, and masked identifiers. Interpret the results
   with [references/osdk-inventory.md](references/osdk-inventory.md).
2. **Explain before changing** (often requested): architecture, data flow
   (browser → OAuth → OSDK client → Ontology API), reusable vs platform-bound code.
3. **Plan in phases** and confirm with the user; see
   [references/phased-plan.md](references/phased-plan.md).
4. **Recreate the Ontology slice the app uses**: tables from the properties actually
   `$select`-ed, business rules from `where` clauses and aggregations, one REST endpoint
   per hook call. Mapping patterns: [references/hook-adapter.md](references/hook-adapter.md).
5. **Swap the data layer with adapters** that return the OSDK hooks' shape, so UI code
   changes only at call sites.
6. **Finish with** `scripts/scan-foundry-artifacts.sh --check <repo>` (exit 0), then
   publish with isolated history (see the `secure-repository-migration` skill if
   available).

## Facts that shape the plan

- The generated SDK is installed from the organization's private Foundry registry
  (`.npmrc` with a token); it will not install outside Foundry. Recover object types and
  properties from imports and `$select` lists in the app code instead.
- Apps are often read-only: check for Actions and Query functions before designing
  write endpoints.
- Foundry enforces row-level permissions; a standalone app must replace them
  (authentication + roles), or explicitly document that it does not.
- Treat platform hostnames, ontology/repository/application RIDs, and OAuth client IDs
  as confidential identifiers; template files may be Apache-2.0, but code generated
  inside the platform needs an ownership decision before publication.
