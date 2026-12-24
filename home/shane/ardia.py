"""Drive one workstation's Ardia from code, preserving argv and script stdin over SSH."""

import os
import shlex
import sys
from hashlib import sha256
from pathlib import Path

host = os.environ.get("ARDIA_HOST", "desktop")
match host:
    case "desktop":
        cli = "ardia-cli"
    case "macbook" | "macbook-air":
        cli = '"$HOME/.local/bin/ardia"'
    case _:
        sys.exit("ARDIA_HOST must be desktop, macbook or macbook-air")

# Each SSH call has a new parent process, so Ardia can't recognise a returning thread.
thread = (
    os.getenv("CODEX_THREAD_ID")
    or os.getenv("CLAUDE_CODE_SESSION_ID")
    or os.getenv("T3CODE_THREAD_ID")
    or str(Path.cwd())
)
session = os.getenv("AGENT_BROWSER_SESSION") or "code-" + sha256(thread.encode()).hexdigest()[:16]
command = f"AGENT_BROWSER_SESSION={shlex.quote(session)} exec {cli} {shlex.join(sys.argv[1:])}"
os.execvp("ssh", ["ssh", "-T", "-oBatchMode=yes", "-oConnectTimeout=8", host, command])
