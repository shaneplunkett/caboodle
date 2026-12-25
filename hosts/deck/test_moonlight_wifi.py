import json
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import moonlight_wifi as wifi

NETWORK = f"{wifi.ROOT}/Interfaces/4/Networks/0"
DEFAULT = "simple:30:-65:300"


class MoonlightWifiTest(unittest.TestCase):
    def setUp(self) -> None:
        self.directory = Path(self.enterContext(tempfile.TemporaryDirectory()))
        self.owner = ":1.17"
        self.ssid = "first"
        self.current = NETWORK
        self.scans = {NETWORK: DEFAULT}
        self.writes: list[tuple[str, str]] = []
        self.enterContext(patch.object(wifi, "bus", self.bus))

    def bus(self, action: str, *args: str) -> str:
        if action == "call":
            return json.dumps({"data": [self.owner]})
        owner, path, _, *properties = args
        self.assertEqual(owner, self.owner)
        if action == "set-property":
            self.assertEqual(properties[:-1], ["Properties", "a{sv}", "1", "bgscan", "s"])
            self.writes.append((path, properties[-1]))
            self.scans[path] = properties[-1]
            return ""
        if properties == ["Interfaces"]:
            return json.dumps({"data": [f"{wifi.ROOT}/Interfaces/4"]})
        if properties == ["Networks", "State", "CurrentNetwork"]:
            values = [
                list(self.scans),
                "completed" if self.current else "disconnected",
                self.current or "/",
            ]
            return "\n".join(json.dumps({"data": value}) for value in values)
        return json.dumps(
            {
                "data": {
                    "ssid": {"data": self.ssid},
                    "bgscan": {"data": json.dumps(self.scans[path])},
                }
            }
        )

    def test_last_exit_restores_exact_setting_once(self) -> None:
        wifi.reconcile(self.directory, True)
        wifi.reconcile(self.directory, True)
        self.assertEqual(self.scans[NETWORK], "")
        wifi.reconcile(self.directory, False)
        wifi.reconcile(self.directory, False)
        self.assertEqual(self.writes, [(NETWORK, ""), (NETWORK, DEFAULT)])

    def test_reconnect_uses_new_network_setting(self) -> None:
        wifi.reconcile(self.directory, True)
        self.current = ""
        wifi.reconcile(self.directory, True)
        self.assertEqual(self.scans[NETWORK], DEFAULT)
        self.current = NETWORK + "1"
        self.scans = {self.current: "simple:20:-70:120"}
        wifi.reconcile(self.directory, True)
        self.assertEqual(self.scans[self.current], "")
        wifi.reconcile(self.directory, False)
        self.assertEqual(self.scans[self.current], "simple:20:-70:120")

    def test_leave_disabled_or_externally_changed_value_alone(self) -> None:
        self.scans[NETWORK] = ""
        wifi.reconcile(self.directory, True)
        self.assertEqual(self.writes, [])
        self.scans[NETWORK] = DEFAULT
        wifi.reconcile(self.directory, True)
        self.scans[NETWORK] = "simple:10:-65:120"
        wifi.reconcile(self.directory, False)
        self.assertEqual(self.writes, [(NETWORK, "")])

    def test_different_network_can_reuse_object_path(self) -> None:
        wifi.reconcile(self.directory, True)
        self.ssid = "second"
        self.scans[NETWORK] = ""
        wifi.reconcile(self.directory, False)
        self.assertEqual(self.scans[NETWORK], "")

    def test_same_network_reapplies_its_setting_during_play(self) -> None:
        wifi.reconcile(self.directory, True)
        self.scans[NETWORK] = "simple:20:-70:120"
        wifi.reconcile(self.directory, True)
        self.assertEqual(self.scans[NETWORK], "")
        wifi.reconcile(self.directory, False)
        self.assertEqual(self.scans[NETWORK], "simple:20:-70:120")

    def test_new_supplicant_can_reuse_object_path(self) -> None:
        wifi.reconcile(self.directory, True)
        self.owner = ":1.49"
        wifi.reconcile(self.directory, False)
        self.assertEqual(self.scans[NETWORK], "")

    def test_retry_restore_after_bus_error(self) -> None:
        wifi.reconcile(self.directory, True)
        error = subprocess.CalledProcessError(1, "busctl")
        with patch.object(wifi, "set_bgscan", side_effect=error), self.assertRaises(type(error)):
            wifi.reconcile(self.directory, False)
        wifi.reconcile(self.directory, False)
        self.assertEqual(self.scans[NETWORK], DEFAULT)


if __name__ == "__main__":
    unittest.main()
