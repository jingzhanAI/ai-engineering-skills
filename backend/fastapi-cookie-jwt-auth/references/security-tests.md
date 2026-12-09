# Security tests

Backend (pytest + TestClient; set `JWT_SECRET` before importing the app):

| Test | Expectation |
| --- | --- |
| Hash is not the password, verifies correctly | `$argon2...`; right → True; wrong/None → False |
| Token round trip | `decode(create(42)) == 42` |
| Expired token | rejected |
| Tampered signature | rejected |
| Token signed with another key | rejected |
| `alg: none` token | rejected |
| Login success | 200, user JSON without password fields; `Set-Cookie` has `HttpOnly`, `SameSite=lax`, `Path=/api` |
| Wrong password vs unknown user | identical 401 body; no `Set-Cookie` |
| Inactive user | cannot log in; existing session stops working immediately |
| Logout | 204; cookie cleared; `/auth/me` → 401 |
| Bearer flow | `/auth/token` form → token → protected endpoint 200 |
| Every data endpoint without auth | 401 (parametrize over the list) |
| Health endpoint | public 200 |
| Role restriction | restricted role → 403 on the guarded router; allowed elsewhere |

Fixtures: an anonymous client, a `login(username)` factory returning a signed-in client
(cookie jar), and a default signed-in privileged client so existing data tests keep working.

End to end (real browser, headless Chromium/Edge via the DevTools protocol):

1. Signed-out visitor sees the login page.
2. Wrong password shows the error.
3. `document.cookie` is empty (cookie is httpOnly).
4. Correct login shows the app and the user's name.
5. Reload keeps the session.
6. Sign out returns to the login page.
7. Restricted role sees the degraded UI for forbidden data.

Run the same flow behind HTTPS with `Secure` cookies when the app is deployed or
developed behind TLS proxies.
