# Reading an exported OSDK React app

Typical layout of a Developer Console export (template `osdk-react-app`):

| File | Role | Migration action |
| --- | --- | --- |
| `index.html` | `<meta name="osdk-*">` tags filled from `VITE_FOUNDRY_*` env vars | Remove the meta tags |
| `src/client.ts` | `createPublicOauthClient(clientId, foundryUrl, redirectUrl, {scopes})` + `createClient(foundryUrl, ontologyRid, auth)` | Delete; replace with a `fetch` wrapper |
| `src/main.tsx` | `<OsdkProvider client>` around the router | Replace with your query provider |
| `src/AuthCallback.tsx`, `/auth/callback` route | OAuth PKCE redirect handler | Delete (or replace with your auth) |
| `src/Home.tsx` (or similar) | UI + `useOsdkObjects` / `useOsdkAggregation` calls | Keep UI; swap hooks |
| Pure helpers (formatting, dates) | Platform-independent | Keep as is, with tests |
| `src/index.css` | Design tokens and styles | Keep as is |
| `components/Header`, `NextSteps`, `Osdk` | Template leftovers with Palantir branding | Delete if unused |
| `package.json` | `@osdk/*`, `@<app>/sdk`, `postinstall: osdk branch sync` | Remove; add your client libraries |
| `vite.config.ts` | `branchPlugin()` from `@osdk/vite-plugin-branch` | Remove plugin; add `/api` proxy |
| `.env.development/.production/.code-workspaces` | Foundry URL, client ID, ontology RID, redirect URL | Delete; add `.env.example` |
| `.npmrc` | Private registry + `${FOUNDRY_TOKEN}` | Delete |
| `foundry.config.json`, `ci.yml`, `.jemma/`, `.patches/`, `templateConfig.json` | Foundry hosting, CI, SDK sync, template metadata | Delete |
| `public/resources.json`, `palantir.svg` | OSDK aliases config, vendor logo | Delete |

## Recovering the data model without the generated SDK

1. Object types = names imported from `@<app>/sdk` (the scanner lists them).
2. Properties = union of `$select` arrays and fields read in render code
   (`r.checkIn`, `room.floor`), plus `$groupBy` keys.
3. Primary keys = the `xxxId` fields used for `$in` lookups and React `key`s.
4. Types: dates compared as `YYYY-MM-DD` strings → `DATE`; ISO timestamps → `TIMESTAMPTZ`;
   numeric comparisons/sorts → integers.
5. Enumerations = string literals compared in filters and UI (`"CONFIRMED"`,
   `"CHECKED_IN"`); store as strings unless the domain is closed.
6. Relationships = client-side joins (`guestIds` collected from one result, then a second
   query with `$in`): become foreign keys plus an `ids` filter endpoint.

## Where credentials hide in an export

- Remote URL of the clone: `https://user:<token>@<host>/stemma/git/...` in `.git/config`
  (short-lived clone token; revoke it and remove the remote).
- OS credential manager entry for the Foundry host.
- `.npmrc` uses `${FOUNDRY_TOKEN}` (environment variable), not a literal, but the
  registry URL still identifies the organization.
