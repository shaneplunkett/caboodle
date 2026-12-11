"""Swap Claude Code's house writing rules for a pointer at the persona.

Every replacement keeps the original byte length, padded with spaces, so the
Bun executable's embedded offsets stay valid and nothing needs relinking.
"""

import re
import sys
from pathlib import Path
from typing import NoReturn

NARROW = "latin-1"
WIDE = "utf-16-le"


def wide(text: str) -> bytes:
    return re.escape(text.encode(WIDE))


BLOCK = re.compile(
    rb"# Writing for the user\n"
    rb".{0,4000}?"
    rb"No closing offer, no restating what you did\.",
    re.DOTALL,
)
BLOCK_NEW = (
    "# Writing for the user\n"
    "Talk to the user the way the persona in CLAUDE.md talks; "
    "her voice and shape win here. No em-dashes."
)

RECAP = re.compile(
    wide("Before you start, say in a line what you're about to do;")
    + rb"(?:..){0,400}?"
    + wide("has the full picture."),
    re.DOTALL,
)
RECAP_NEW = "Match the persona in CLAUDE.md for how to open and close a message."

MUST_BE_GONE = ["about 20 words, with a verb", "Close with a short recap"]


def fail(message: str) -> NoReturn:
    sys.exit(f"claude-code prompts: {message}")


def swap(data: bytes, pattern: re.Pattern[bytes], new: str, encoding: str, what: str) -> bytes:
    found = pattern.search(data)
    if found is None:
        fail(f"{what}: not found")
    old = found.group(0)
    replacement = new.encode(encoding)
    space = " ".encode(encoding)
    room = len(old) - len(replacement)
    if room < 0:
        fail(f"{what}: replacement is {-room} bytes too long")
    if room % len(space):
        fail(f"{what}: {room} bytes of padding don't divide into spaces")
    print(f"claude-code prompts: {what}: {data.count(old)} copies of {len(old)} bytes")
    return data.replace(old, replacement + space * (room // len(space)))


def main(path: Path) -> None:
    data = path.read_bytes()
    data = swap(data, BLOCK, BLOCK_NEW, NARROW, "writing block")
    data = swap(data, RECAP, RECAP_NEW, WIDE, "recap sentence")
    for phrase in MUST_BE_GONE:
        for encoding in (NARROW, WIDE):
            if phrase.encode(encoding) in data:
                fail(f"{phrase!r} survived the swap as {encoding}")
    path.write_bytes(data)


if __name__ == "__main__":
    main(Path(sys.argv[1]))
