# Cross-platform pitfalls (Linux, macOS, Git Bash on Windows)

| Area | Pitfall | Portable choice |
| --- | --- | --- |
| Sorting versions | Key options override global `-r` | `sort -rV` |
| Patterns from data | Leading `-` parsed as an option | `grep -e "$p"`, `cmd -- "$arg"` |
| awk variables | `-v` processes escapes | `VAR=... awk 'ENVIRON["VAR"]'` |
| Line endings | CRLF scripts fail in Linux containers; Git Bash `grep $'\r'` unreliable | `.gitattributes`: `*.sh text eol=lf`; check with `git ls-files --eol` |
| Docker paths in Git Bash | `/path` args rewritten to Windows paths | `MSYS_NO_PATHCONV=1 docker run ...` |
| Python | `python3` may be a non-working Store alias on Windows | probe with `"$c" -c 'pass'`; allow `PYTHON` override |
| Localhost | Dev servers may bind only `::1` on Windows | use `localhost`, not `127.0.0.1` |
| `sed -i` | GNU vs BSD syntax differs | write to a temp file and `mv`, or use Python |
| `mktemp` | Template rules differ | `mktemp -d` or `mktemp "$dir/name.XXXXXX"` |
| `date` | GNU `-d` vs BSD `-j -f` | compute dates in Python |
| Arrays in `set -u` | Empty array expansion errors on older Bash | `"${arr[@]+"${arr[@]}"}"` |
| `mapfile`/assoc arrays | Bash 3.2 on macOS lacks them | require Bash ≥ 4 in the header, or avoid |
| Executable bit | Lost on Windows checkouts | invoke as `bash script.sh`; `CMD ["sh", "start.sh"]` in images |
| Output encoding | PowerShell `Set-Content` adds BOM (5.1) | write files from Bash/Python with explicit UTF-8 |

## CI is the reference platform

Run the test suite on `ubuntu-latest` in CI, and once locally on the developer's OS.
When the two disagree, investigate the platform difference before "fixing" the script.
