"""Exercise the Linux inventory exporter with safe and unsafe inventories."""
import copy, json, pathlib, subprocess, sys, tempfile, unittest
ROOT = pathlib.Path(__file__).resolve().parents[1]
class InventoryTests(unittest.TestCase):
    def run_config(self, data):
        with tempfile.TemporaryDirectory() as temp:
            p = pathlib.Path(temp) / "runners.json"
            p.write_text(json.dumps(data), encoding="utf-8")
            return subprocess.run([sys.executable, str(ROOT/"linux/config.py"), str(p)],
                                  capture_output=True, text=True)
    def test_inventory(self):
        data = json.loads((ROOT/"config/runners.json").read_text(encoding="utf-8"))
        result = self.run_config(data)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("ci-server", result.stdout)
        for case in ("desktop", "count", "injection", "checksum"):
            bad = copy.deepcopy(data)
            if case == "desktop": bad["windows"]["labels"].remove("desktop")
            if case == "count": bad["linux"]["names"].pop()
            if case == "injection": bad["linux"]["labels"].append("$(touch /tmp/injected)")
            if case == "checksum": bad["linux"]["sha256"] = ""
            with self.subTest(case=case):
                self.assertNotEqual(self.run_config(bad).returncode, 0)
                self.assertEqual(self.run_config(bad).stdout, "")
if __name__ == "__main__":
    unittest.main()
