import json
import os
import subprocess
import sys
import time
from pathlib import Path

WPA = "fi.w1.wpa_supplicant1"
ROOT = "/fi/w1/wpa_supplicant1"


def bus(*args: str) -> str:
    return subprocess.check_output(["busctl", "--timeout=3", "--json=short", *args], text=True)


def supplicant() -> str:
    reply = bus(
        "call",
        "org.freedesktop.DBus",
        "/org/freedesktop/DBus",
        "org.freedesktop.DBus",
        "GetNameOwner",
        "s",
        WPA,
    )
    return str(json.loads(reply)["data"][0])


def networks(owner: str) -> dict[str, bool]:
    interfaces = bus("get-property", owner, ROOT, WPA, "Interfaces")
    result = {}
    for interface in json.loads(interfaces)["data"]:
        reply = bus(
            "get-property",
            owner,
            interface,
            f"{WPA}.Interface",
            "Networks",
            "State",
            "CurrentNetwork",
        )
        paths, state, current = (json.loads(line)["data"] for line in reply.splitlines())
        for path in paths:
            result[path] = state == "completed" and path == current
    return result


def network_settings(owner: str, path: str) -> tuple[str, str]:
    reply = bus("get-property", owner, path, f"{WPA}.Network", "Properties")
    properties = json.loads(reply)["data"]
    value = properties.get("bgscan")
    return properties["ssid"]["data"], json.loads(value["data"]) if value else ""


def set_bgscan(owner: str, path: str, value: str) -> None:
    bus(
        "set-property",
        owner,
        path,
        f"{WPA}.Network",
        "Properties",
        "a{sv}",
        "1",
        "bgscan",
        "s",
        value,
    )


def reconcile(directory: Path, playing: bool) -> None:
    saved = directory / "paused.json"
    if not playing and not saved.exists():
        return

    # Both a restarted supplicant and a new network can reuse a D-Bus object path.
    owner = supplicant()
    paused: dict[str, str] = json.loads(saved.read_text()) if saved.exists() else {}
    keep = set()
    for path, connected in networks(owner).items():
        ssid, value = network_settings(owner, path)
        key = f"{owner}:{path}:{ssid}"
        if playing and connected:
            keep.add(key)
            if value:
                paused[key] = value
                # ExecStopPost must be able to undo even an interrupted write.
                save(saved, paused)
                set_bgscan(owner, path, "")
                print("Paused Wi-Fi background scans for Moonlight", flush=True)
        elif key in paused and not value:
            set_bgscan(owner, path, paused[key])
            print("Restored Wi-Fi background scans", flush=True)

    if paused.keys() - keep:
        save(saved, {key: paused[key] for key in paused.keys() & keep})


def save(saved: Path, paused: dict[str, str]) -> None:
    if not paused:
        saved.unlink(missing_ok=True)
        return
    tmp = saved.with_suffix(".tmp")
    tmp.write_text(json.dumps(paused))
    tmp.replace(saved)


def main() -> None:
    directory = Path(os.environ["RUNTIME_DIRECTORY"])
    if sys.argv[1:] == ["restore"]:
        reconcile(directory, False)
        return

    while True:
        # Steam can open multiple clients. The kernel truncates .moonlight-wrapped.
        running = subprocess.run(
            ["pgrep", "-u", "shane", "-x", r"moonlight|\.moonlight-wrap"],
            stdout=subprocess.DEVNULL,
            check=False,
        )
        try:
            reconcile(directory, running.returncode == 0)
        except subprocess.CalledProcessError:
            # The interface or network can disappear between D-Bus calls.
            print("Wi-Fi state changed or unavailable, retrying", flush=True)
        time.sleep(5)


if __name__ == "__main__":
    main()
