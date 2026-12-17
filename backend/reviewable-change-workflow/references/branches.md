# Database branches (rehearse, diff, promote or discard)

A branch is a full copy of the database. Requests that name a branch run every action
against the copy; main is untouched until someone promotes.

## SQLite implementation

```python
import sqlite3, shutil, pathlib

class BranchManager:
    def __init__(self, main_path: str, main_conn):
        self.dir = pathlib.Path(main_path).parent / "branches"
        self.dir.mkdir(exist_ok=True)
        self.main_path, self.main = main_path, main_conn
        self.conns: dict[str, sqlite3.Connection] = {}

    def create(self, name: str):
        check_name(name)                                   # ^[a-z0-9][a-z0-9-]{0,40}$
        dest = sqlite3.connect(self.dir / f"{name}.sqlite", check_same_thread=False)
        self.main.backup(dest)                             # consistent copy, even while serving
        self.conns[name] = dest

    def promote(self, name: str):
        backup = self.dir / f"{name}.main-before-promote.sqlite"
        shutil.copy(self.main_path, backup)                # always keep a way back
        self.conns[name].backup(self.main)                 # overwrite main with the branch

    def discard(self, name: str):
        self.conns.pop(name).close()
        (self.dir / f"{name}.sqlite").unlink()
```

If the main database is `:memory:`, keep branches in memory too. Reload branch files from
disk on startup so branches survive restarts.

## Routing

Dependency `get_ctx(request)`: if the header `X-Branch: <name>` (or `?branch=` for the
UI) is present and known, return the context with `conn` replaced by the branch's
connection (`dataclasses.replace`); unknown name: 404. The error handler rolls back main
**and** any branch connection.

## Endpoints

| Method and path | Purpose |
| --- | --- |
| `POST /branches` `{name}` | Create from main |
| `GET /branches` | List |
| `GET /branches/{name}/diff` | Row-level difference vs main, per table: added, removed, changed (compare by primary key) |
| `POST /branches/{name}/promote` | Backup main, then overwrite it. Only when explicitly asked |
| `DELETE /branches/{name}` | Discard |

## UI

Show a banner when a branch is active ("BRANCH: name (main database untouched)").

## Tests

- Run an action on a branch; main is unchanged; the diff lists exactly the changed rows.
- Promote; main now matches the branch and the backup file exists.
- Discard; the file is gone and requests naming it return 404.
- Restart the app; the branch is still listed.
- Missing header means main (guards against the header being ignored: mutate and watch it fail).
