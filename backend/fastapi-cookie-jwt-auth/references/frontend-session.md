# React session handling (TanStack Query)

The cookie is httpOnly, so the app asks the server who is signed in.

```ts
export const ME_KEY = ["auth", "me"] as const;

export function useCurrentUser() {
  return useQuery({
    queryKey: ME_KEY,
    queryFn: async ({ signal }) => {
      try { return await apiGet<User>("/auth/me", undefined, signal); }
      catch (e) { if (e instanceof ApiError && e.status === 401) return null; throw e; }
    },
    staleTime: Infinity,
  });
}

// App: gate on the current user
if (me.isPending) return <Loading />;
if (!me.data) return <Login serviceError={me.isError} />;
return <Home user={me.data} onSignOut={() => logout.mutate()} />;
```

## Switching sessions: do not remove the query you are subscribed to

```ts
export function setSessionUser(queryClient: QueryClient, user: User | null) {
  // Drop the previous session's data, but KEEP the current-user query object.
  queryClient.removeQueries({ predicate: (q) => q.queryKey[0] !== ME_KEY[0] });
  queryClient.setQueryData(ME_KEY, user);
}
```

Bug this prevents: `queryClient.removeQueries()` (or `clear()`) followed by
`setQueryData(ME_KEY, user)` creates a *new* query object; the root component's observer
still watches the removed one, so login succeeds on the server but the screen stays on
the login form until reload. Unit tests of the API and of rendering both pass; only a
browser test (or the observer test below) catches it.

Use `setSessionUser` in login `onSuccess`, logout `onSettled`, and the global handler:

```ts
const queryClient: QueryClient = new QueryClient({
  queryCache: new QueryCache({
    onError: (error) => {
      if (error instanceof ApiError && error.status === 401) setSessionUser(queryClient, null);
    },
  }),
  defaultOptions: { queries: {
    refetchOnWindowFocus: false,
    retry: (n, e) => !(e instanceof ApiError && e.status < 500) && n < 2,   // never retry 4xx
  } },
});
```

Fetch with `credentials: "include"` (needed if the API is ever on another origin; harmless
same-origin).

## Regression test

```ts
const client = new QueryClient();
client.setQueryData(ME_KEY, null);
const observer = new QueryObserver(client, { queryKey: ME_KEY, enabled: false });
const seen: unknown[] = [];
observer.subscribe((r) => seen.push(r.data));
setSessionUser(client, user);
expect(seen[seen.length - 1]).toEqual(user);   // fails with removeQueries()/clear()
```

## Login form details

`autocomplete="username"` / `"current-password"`, `role="alert"` for errors, distinct
messages for 401 (wrong credentials), 422 (missing fields), and other failures
(service unavailable); disable the button while pending.
