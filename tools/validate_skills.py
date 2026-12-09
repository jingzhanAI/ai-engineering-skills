#!/usr/bin/env python3
"""Validate every skill in this repository. Standard library only.

Checks per skill folder (any directory containing SKILL.md):
  - YAML frontmatter with `name` and `description`
  - name: lowercase letters, digits, hyphens, <= 64 chars, equals the folder name, unique
  - description: 20..1024 characters
  - relative Markdown links in all .md files resolve
  - shell scripts have a shebang and pass `bash -n`
  - no unfinished placeholders (TODO, TBD, FIXME)
Repository-wide privacy checks (this repository is public):
  - email addresses only at example.com/.org or GitHub noreply
  - no Palantir Foundry hostnames or resource IDs (ri.*.<uuid>)

Usage: python tools/validate_skills.py [repo-root]
Exit status 0 when everything passes, 1 otherwise.
"""

from __future__ import annotations

import re
import shutil
import subprocess
import sys
from pathlib import Path

NAME_RE = re.compile(r"^[a-z0-9]+(-[a-z0-9]+)*$")
LINK_RE = re.compile(r"\[[^\]]*\]\(([^)\s]+)\)")
PLACEHOLDER_RE = re.compile(r"\b(TODO|TBD|FIXME)\b")
EMAIL_RE = re.compile(r"[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}")
ALLOWED_EMAIL_RE = re.compile(r"@(example\.(com|org)|users\.noreply\.github\.com|anthropic\.com)$")
IDENTIFIER_RE = re.compile(
    r"[a-z0-9-]+\.[a-z0-9-]+\.palantirfoundry\.com|ri\.[a-z0-9-]+\.[a-z0-9-]+\.[a-z0-9-]+\.[0-9a-f]{8}-"
)
SKIP_DIRS = {".git", "node_modules", ".venv", "__pycache__"}
TEXT_SUFFIXES = {".md", ".sh", ".py", ".css", ".conf", ".jsonc", ".json", ".yml", ".yaml", ".toml", ".txt"}


def parse_frontmatter(text: str) -> dict[str, str] | None:
    if not text.startswith("---\n"):
        return None
    end = text.find("\n---", 4)
    if end == -1:
        return None
    fields: dict[str, str] = {}
    for line in text[4:end].splitlines():
        if line and not line.startswith((" ", "\t", "#")) and ":" in line:
            key, value = line.split(":", 1)
            fields[key.strip()] = value.strip().strip('"').strip("'")
    return fields


def iter_files(root: Path):
    for path in root.rglob("*"):
        if path.is_file() and not SKIP_DIRS.intersection(path.relative_to(root).parts):
            yield path


def main() -> int:
    root = Path(sys.argv[1] if len(sys.argv) > 1 else ".").resolve()
    errors: list[str] = []
    names: dict[str, Path] = {}
    bash = shutil.which("bash")

    skills = sorted(p.parent for p in root.rglob("SKILL.md") if not SKIP_DIRS.intersection(p.parts))
    for skill in skills:
        rel = skill.relative_to(root)
        meta = parse_frontmatter((skill / "SKILL.md").read_text(encoding="utf-8"))
        if meta is None:
            errors.append(f"{rel}/SKILL.md: missing YAML frontmatter")
            continue
        name, desc = meta.get("name", ""), meta.get("description", "")
        if not NAME_RE.match(name) or len(name) > 64:
            errors.append(f"{rel}: invalid name {name!r}")
        if name != skill.name:
            errors.append(f"{rel}: name {name!r} must equal folder name {skill.name!r}")
        if name in names:
            errors.append(f"{rel}: duplicate name {name!r} (also {names[name]})")
        names[name] = rel
        if not 20 <= len(desc) <= 1024:
            errors.append(f"{rel}: description must be 20..1024 characters (has {len(desc)})")

        for md in skill.rglob("*.md"):
            text = md.read_text(encoding="utf-8")
            for target in LINK_RE.findall(text):
                if re.match(r"^[a-z]+:|^#", target):
                    continue
                if not (md.parent / target.split("#", 1)[0]).exists():
                    errors.append(f"{md.relative_to(root)}: broken link {target}")
        for path in skill.rglob("*"):
            if path.is_file() and path.suffix in TEXT_SUFFIXES:
                for n, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
                    if PLACEHOLDER_RE.search(line):
                        errors.append(f"{path.relative_to(root)}:{n}: unfinished placeholder")
        for script in skill.rglob("*.sh"):
            first = script.read_text(encoding="utf-8").splitlines()[:1]
            if not first or not first[0].startswith("#!"):
                errors.append(f"{script.relative_to(root)}: missing shebang")
            if bash:
                result = subprocess.run([bash, "-n", str(script)], capture_output=True, text=True)
                if result.returncode:
                    errors.append(f"{script.relative_to(root)}: bash -n failed: {result.stderr.strip()}")

    for path in iter_files(root):
        if path.suffix not in TEXT_SUFFIXES or path.name == "validate_skills.py":
            continue
        text = path.read_text(encoding="utf-8", errors="replace")
        for email in set(EMAIL_RE.findall(text)):
            if not ALLOWED_EMAIL_RE.search(email):
                errors.append(f"{path.relative_to(root)}: non-placeholder email address")
        if IDENTIFIER_RE.search(text):
            errors.append(f"{path.relative_to(root)}: platform identifier found")

    for error in errors:
        print(f"ERROR  {error}")
    print(f"{len(skills)} skill(s) checked, {len(errors)} error(s).")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
