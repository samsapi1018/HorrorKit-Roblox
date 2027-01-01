"""Run HorrorKit's headless checks without modifying the checkout."""
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]


def run(*command):
    print("Running", *command, flush=True)
    result = subprocess.run(command, cwd=ROOT)
    if result.returncode:
        raise SystemExit(result.returncode)


def check_links():
    # Check relative inline links and the simple headings used by these guides.
    count = 0
    for page in sorted(ROOT.rglob("*.md")):
        if "node_modules" in page.parts:
            continue
        for link in re.findall(r"\]\(([^)]+)\)", page.read_text(encoding="utf-8")):
            if "://" in link or link.startswith("mailto:"):
                continue
            name, _, anchor = link.partition("#")
            target = page.parent / name if name else page
            if target.is_dir() and not anchor:
                count += 1
                continue
            if not target.is_file():
                raise SystemExit(f"{page.relative_to(ROOT)} links to a missing file: {link}")
            if anchor:
                headings = re.findall(r"^#+ (.+)$", target.read_text(encoding="utf-8"), re.MULTILINE)
                if anchor not in {title.lower().replace(" ", "-") for title in headings}:
                    raise SystemExit(f"{page.relative_to(ROOT)} links to a missing heading: {link}")
            count += 1
    print(f"Checked {count} local documentation links.")


if __name__ == "__main__":
    lua = os.environ.get("LUA") or shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        raise SystemExit("Install Lua 5.4 or set LUA to its executable path.")
    for suite in ("run", "stress", "studio", "showcase"):
        run(lua, f"tests/{suite}.lua")
    run(sys.executable, "tools/build_studio.py", "--check")
    check_links()
