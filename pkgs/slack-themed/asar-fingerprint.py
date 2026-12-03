"""Check or update the fingerprints a macOS Electron app keeps of its app.asar.

The first is the SHA-256 of the asar's JSON header, stored in Info.plist and
compared at launch by the EnableEmbeddedAsarIntegrityValidation fuse.

Electron 45 added a second: a SHA-256 of the whole ElectronAsarIntegrity dict,
baked into a slot in Electron Framework that starts with SENTINEL and holds a
used flag, a version byte and the digest. When the slot is used, a plist that
doesn't match it fails the launch the same way a stale header hash does.
"""

import hashlib
import plistlib
import stat
import struct
import sys
from pathlib import Path

ENTRY = "Resources/app.asar"
FRAMEWORK = "Contents/Frameworks/Electron Framework.framework/Versions/A/Electron Framework"
SENTINEL = b"AGbevlPCksUGKNL8TSn7wGmJEuJsXb2A"
USED = len(SENTINEL)
VERSION = USED + 1
DIGEST = VERSION + 1
DIGEST_SIZE = 32
SLOT_VERSION = 1


def header_hash(asar: Path) -> str:
    with asar.open("rb") as file:
        prefix = file.read(16)
        size = struct.unpack("<I", prefix[12:16])[0]
        return hashlib.sha256(file.read(size)).hexdigest()


def dict_digest(integrity: dict[str, dict[str, str]]) -> bytes:
    digest = hashlib.sha256()
    for key in sorted(integrity):
        for part in (key, integrity[key]["algorithm"], integrity[key]["hash"]):
            digest.update(part.encode())
    return digest.digest()


def find_slot(binary: bytes) -> int | None:
    start = binary.find(SENTINEL)
    if start == -1:
        return None
    if binary.find(SENTINEL, start + 1) != -1:
        raise SystemExit(f"{FRAMEWORK}: asar integrity sentinel appears more than once")
    if binary[start + USED] != 1:
        return None
    version = binary[start + VERSION]
    if version != SLOT_VERSION:
        raise SystemExit(f"{FRAMEWORK}: unknown asar integrity slot version {version}")
    return start


def main() -> int:
    action, app = sys.argv[1], Path(sys.argv[2])
    plist_path = app / "Contents/Info.plist"
    plist = plistlib.loads(plist_path.read_bytes())
    integrity = plist["ElectronAsarIntegrity"]
    entry = integrity[ENTRY]
    actual = header_hash(app / "Contents" / ENTRY)
    framework = app / FRAMEWORK
    binary = framework.read_bytes()
    slot = find_slot(binary)

    if action == "check":
        if entry["algorithm"] != "SHA256" or entry["hash"] != actual:
            print(f"{ENTRY}: fingerprint scheme changed: {entry}", file=sys.stderr)
            return 1
        baked = binary[slot + DIGEST : slot + DIGEST + DIGEST_SIZE] if slot is not None else None
        if baked is not None and baked != dict_digest(integrity):
            print(f"{FRAMEWORK}: integrity digest scheme changed", file=sys.stderr)
            return 1
        return 0

    entry["hash"] = actual
    plist_path.write_bytes(plistlib.dumps(plist))

    if slot is not None:
        patched = bytearray(binary)
        patched[slot + DIGEST : slot + DIGEST + DIGEST_SIZE] = dict_digest(integrity)
        framework.chmod(framework.stat().st_mode | stat.S_IWUSR)
        framework.write_bytes(patched)
    return 0


if __name__ == "__main__":
    sys.exit(main())
