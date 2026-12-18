"""Run the checkout's dev script in a T3 terminal and open its advertised local URL."""

import json
import os
import re
import subprocess
import sys
from pathlib import Path

LOCKFILES = {
    "pnpm": ("pnpm-lock.yaml",),
    "bun": ("bun.lock", "bun.lockb"),
    "yarn": ("yarn.lock",),
    "npm": ("package-lock.json", "npm-shrinkwrap.json"),
}
ANSI = re.compile(r"\x1b\[[0-9;]*m")
LOCAL = re.compile(
    r"\bLocal:?\s+(https?://(?:localhost|127\.0\.0\.1|\[::1\]):\d{1,5}(?:/\S*)?)(?=\s|$)",
    re.IGNORECASE,
)


def package_manager() -> str:
    try:
        package = json.loads(Path("package.json").read_text())
    except (OSError, ValueError) as error:
        sys.exit(f"Dev needs a readable package.json in {Path.cwd()}: {error}")
    scripts = package.get("scripts") if isinstance(package, dict) else None
    if not isinstance(scripts, dict) or not scripts.get("dev"):
        sys.exit("No dev script in package.json. This checkout needs a custom Project Script.")

    declared = package.get("packageManager")
    if isinstance(declared, str) and declared:
        manager = declared.partition("@")[0]
        if manager not in LOCKFILES:
            sys.exit(f"Unsupported package manager: {manager}. Use a custom Project Script.")
        return manager
    matches = [name for name, files in LOCKFILES.items() if any(Path(f).is_file() for f in files)]
    if len(matches) > 1:
        sys.exit("Multiple lockfiles. Set packageManager in package.json or use a Project Script.")
    return matches[0] if matches else "npm"


def main() -> int:
    command = [package_manager(), "run", "dev"]
    if not os.environ.get("T3CODE_THREAD_ID"):
        os.execvp(command[0], command)

    print("Dev: if the app doesn't print a Local URL, open it from Servers.", flush=True)
    with subprocess.Popen(
        command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace"
    ) as server:
        assert server.stdout is not None
        opened = False
        for line in server.stdout:
            print(line, end="", flush=True)
            if not opened and (match := LOCAL.search(ANSI.sub("", line))):
                opened = True
                url = match[1]
                try:
                    subprocess.run(["t3", "browser", "open", url], check=True, timeout=15)
                except OSError, subprocess.SubprocessError:
                    print(f"Dev: couldn't open the preview. The app is at {url}", flush=True)
        return server.wait()


if __name__ == "__main__":
    sys.exit(main())
