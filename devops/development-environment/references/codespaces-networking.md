# Web apps behind Codespaces forwarded URLs

Forwarded ports are served at `https://<codespace-name>-<port>.app.github.dev` through
GitHub's HTTPS proxy. Private ports (default) require the viewer to be signed in to
GitHub. Each port is a different hostname, and browsers treat those hostnames as
different sites.

## Checklist

| Area | Requirement | Why |
| --- | --- | --- |
| API base URL | Relative `/api`, proxied by the frontend server (nginx / dev-server proxy) | One origin: no CORS, first-party cookies |
| Cross-port calls | Never call `-8000.app.github.dev` from a page on `-8080` | Different site: SameSite cookies are not sent; private-port auth applies |
| Cookies | Host-only (no `Domain`), `SameSite=Lax`, `Secure` when HTTPS | Forwarded URLs are HTTPS; Secure cookies are withheld over HTTP |
| Dev server host check | Allow `.app.github.dev` only when `CODESPACES=true` | Vite (and similar) reject unknown `Host` headers (DNS-rebinding protection) |
| Proxy headers | Trust `X-Forwarded-Proto` / `X-Forwarded-For` from the local proxy | Correct scheme for redirects and absolute URLs |
| OAuth redirect URIs | Register the forwarded URL or use a local-only auth flow | Redirect must match exactly |

Vite example:

```ts
const inCodespaces = process.env.CODESPACES === "true";
export default defineConfig({
  server: {
    port: Number(process.env.DEV_SERVER_PORT ?? 8080),
    allowedHosts: inCodespaces ? [".app.github.dev"] : undefined,
    proxy: { "/api": process.env.API_PROXY_TARGET ?? "http://localhost:8000" },
  },
});
```

## Verify without a codespace

1. **Host check:** start the dev server and send
   `curl -H "Host: x-5173.app.github.dev" http://localhost:5173/` with and without
   `CODESPACES=true` (expect 403 → 200), plus an unrelated host (expect 403 both times).
   On Windows the dev server may bind only to `::1`; use `localhost`, not `127.0.0.1`.
2. **HTTPS + hostname:** run a reverse proxy in front of the stack:

   ```
   # Caddyfile
   probe-codespace-8080.app.github.dev {
     tls internal
     reverse_proxy frontend:80
   }
   ```

   Run Caddy on the Compose network, then
   `curl -k --resolve probe-codespace-8080.app.github.dev:18443:127.0.0.1 ...`:
   login must return `Set-Cookie: ...; Secure`, and `/api/auth/me` must return 200 over HTTPS.
3. **Prove `Secure` matters correctly:** reuse the cookie jar for the *same hostname* over
   plain HTTP (expect 401). Comparing against `localhost` proves nothing: the cookie
   would be withheld for the hostname change alone.
4. **Browser:** headless Chromium/Edge with `--ignore-certificate-errors` and
   `--host-resolver-rules="MAP probe-codespace-8080.app.github.dev 127.0.0.1"`; run the
   login → reload → sign-out flow.

Still verify in a real codespace: hot-module-reload websockets through GitHub's proxy
and port visibility behavior.
