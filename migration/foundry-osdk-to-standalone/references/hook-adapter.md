# Mapping OSDK hooks to a REST backend

## Keep the hook contract

OSDK React hooks return `{ data, isLoading, error, hasMore, fetchMore, refetch }`
(aggregations omit `hasMore`/`fetchMore`). New hooks built on TanStack Query return the
same shape, so render code is untouched:

```ts
function useList<T>(path: string, params: QueryParams, opts: { enabled?: boolean; autoFetchMore?: boolean } = {}) {
  const query = useInfiniteQuery({
    queryKey: [path, params],
    queryFn: ({ pageParam, signal }) => apiGet<Page<T>>(path, { ...params, cursor: pageParam }, signal),
    initialPageParam: undefined as string | undefined,
    getNextPageParam: (last) => last.nextCursor,
    enabled: opts.enabled ?? true,
  });
  const { hasNextPage, isFetching, fetchNextPage } = query;
  useEffect(() => {                                  // OSDK's autoFetchMore
    if (opts.autoFetchMore && hasNextPage && !isFetching) void fetchNextPage();
  }, [opts.autoFetchMore, hasNextPage, isFetching, fetchNextPage]);
  return {
    data: query.data?.pages.flatMap((p) => p.items),
    isLoading: query.isFetching,
    error: query.error ?? undefined,
    hasMore: hasNextPage,
    fetchMore: async () => { await fetchNextPage(); },
    refetch: query.refetch,
  };
}
```

Make the API client turn JSON `null` into missing fields
(`JSON.parse(text, (_k, v) => (v === null ? undefined : v))`): OSDK objects used
`undefined` for absent properties, and UI code relies on `??` defaults.

## Translating calls

| OSDK call | Backend endpoint | Notes |
| --- | --- | --- |
| `useOsdkObjects(T, { $select, orderBy, pageSize })` | `GET /api/t?pageSize&cursor` | Server fixes the order; response `{ items, nextCursor }` |
| `where: { id: { $in: ids } }` | `GET /api/t?ids=a&ids=b` | Repeated query parameter |
| `where: { $and: [...] }` with business meaning | Named endpoint, e.g. `GET /api/reservations/arrivals?day&windowDays` | Move the rule to the server (`rules.py`) |
| `useOsdkAggregation(T, { $groupBy: { status: "exact" }, $select: { $count } })` | `GET /api/t/summary` → `[{ status, count }]` | `GROUP BY` on the server |
| `useOsdkAggregation(T, { where, $select: { $count } })` | `GET /api/.../count` → `{ count }` | Reuse the same server condition as the list |
| `enabled: false` | `enabled` option | Unchanged |
| `Rooms.OsdkInstance` type | `Room` interface in `api/types.ts` | camelCase JSON keeps field names |

Serialize API responses in camelCase (Pydantic `alias_generator=to_camel`) so the UI's
property access stays identical.

## Business rules: one place

```python
def arrivals_condition(day: date, window_days: int):
    """Confirmed reservations with check-in in [day, day + window_days)."""
    return and_(
        Reservation.status == "CONFIRMED",
        Reservation.check_in >= day,
        Reservation.check_in < day + timedelta(days=window_days),
    )
```

List and count endpoints both use it, so the headline number always matches the table.
Test the boundaries (inclusive start, exclusive end, wrong status).

## Tests

- Rewrite UI tests to mock the new hooks module instead of `@osdk/react`, keeping the
  same scenarios (empty, loading, 403, populated).
- Add API-client tests (query string, null stripping, error status in the message) and
  backend tests for every rule and pagination.
