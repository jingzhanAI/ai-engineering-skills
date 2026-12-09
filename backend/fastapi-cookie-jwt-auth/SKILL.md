---
name: fastapi-cookie-jwt-auth
description: Add username/password authentication to a FastAPI + React (SPA) app using JWTs in httpOnly cookies, Argon2 password hashes, role-based access, and a bearer-token path for API docs and scripts, plus correct session handling in the React data layer. Use when implementing or reviewing login, sessions, or role checks in a FastAPI-backed single-page app.
---

# FastAPI Cookie JWT Authentication

Outcome: the browser holds a session it cannot read from JavaScript; every protected
endpoint checks the user from the database on each request; roles are enforced on the
server; the SPA switches cleanly between signed-out and signed-in states.

## Design

| Choice | Reason |
| --- | --- |
| JWT in an httpOnly, `SameSite=Lax`, `Path=/api` cookie; `Secure` from config | XSS cannot steal it; cross-site POSTs do not carry it; HTTPS-only where served over HTTPS |
| Same-origin `/api` via reverse proxy | No CORS; cookie stays first-party |
| JWT carries only `sub`, `iat`, `exp`; role/active read per request | Deactivation and role changes apply immediately |
| `algorithms=[...]` fixed on decode; required claims | Blocks `alg: none` and algorithm confusion |
| Argon2 hashes; dummy-hash check for unknown users; one error message | No plaintext; no username enumeration by message or timing |
| Secret validated at startup (≥ 32 chars), no default | Cannot run with a guessable key |
| `/auth/token` OAuth2 password flow | Swagger "Authorize" and scripts use bearer tokens |
| Demo users only when a demo password is supplied; CLI for real accounts | No default credentials ship |

Implementation: [references/backend-implementation.md](references/backend-implementation.md).
React side (current-user query, login/logout cache handling, global 401):
[references/frontend-session.md](references/frontend-session.md).
Test list: [references/security-tests.md](references/security-tests.md).

## Workflow

1. Add `users` table (migration), password hashing, token create/verify, settings with
   startup validation.
2. Add `get_current_user` (cookie or bearer) and `require_roles(...)`; attach them as
   router-level dependencies; leave health public.
3. Add `/auth/login`, `/auth/token`, `/auth/logout`, `/auth/me`; account CLI; optional demo users.
4. Frontend: current-user query gates the app; login page; sign-out; clear cached data on
   every session change; treat any 401 as "signed out".
5. Test the backend list and run a real-browser login → reload → sign-out flow.

## Out of scope unless asked

Rate limiting / lockout, password reset, refresh tokens, SSO. Mention them as gaps for
production rather than adding them silently.
