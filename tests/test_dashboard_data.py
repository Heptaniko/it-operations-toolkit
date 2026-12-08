import json
import importlib.util
import unittest
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from config.settings import load_config, threshold_status, validate_config  # noqa: E402
from dashboard.data import latest_by_module, load_reports, overview_metrics, validate_report  # noqa: E402


_GENERATOR_SPEC = importlib.util.spec_from_file_location("linux_generate_json", ROOT / "linux" / "generate-json.py")
GENERATOR = importlib.util.module_from_spec(_GENERATOR_SPEC)
_GENERATOR_SPEC.loader.exec_module(GENERATOR)


def report(timestamp="2026-12-08T20:00:00Z", module="system_info"):
    return {"toolkit": "IT Operations Toolkit", "version": "2.0.0", "hostname": "TEST", "platform": "Linux", "timestamp": timestamp, "module": module, "status": "OK", "results": {}, "warnings": [], "errors": []}


class DashboardDataTests(unittest.TestCase):
    def test_common_report_schema_is_accepted(self):
        self.assertEqual(validate_report(report()), (True, None))

    def test_invalid_report_is_rejected(self):
        valid, reason = validate_report({"module": "system_info"})
        self.assertFalse(valid)
        self.assertIn("Missing common fields", reason)

    def test_loader_skips_malformed_and_keeps_good_reports(self):
        import tempfile
        from pathlib import Path
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "good.json").write_text(json.dumps(report()), encoding="utf-8")
            (root / "broken.json").write_text("{", encoding="utf-8")
            reports, errors = load_reports(root)
        self.assertEqual(len(reports), 1)
        self.assertEqual(len(errors), 1)

    def test_latest_by_module_selects_newest(self):
        latest = latest_by_module([report("2026-12-07T10:00:00Z"), report("2026-12-08T10:00:00Z")])
        self.assertEqual(latest["system_info"]["timestamp"], "2026-12-08T10:00:00Z")

    def test_overview_has_four_cards_with_three_values_each(self):
        latest = {"system_info": {"results": {"cpu_usage_percent": 12, "ram_used_percent": 34, "disks": [{"used_percent": 56}]}}}
        cards = overview_metrics(latest)
        self.assertEqual(len(cards), 4)
        self.assertTrue(all(len(card) == 3 for card in cards))
        self.assertEqual(cards[0], ("CPU", 12, "%"))
        self.assertEqual(cards[-1], ("Modules", "1/3", ""))

    def test_example_config_satisfies_shared_contract(self):
        self.assertEqual(load_config(), validate_config(load_config()))

    def test_invalid_threshold_order_is_rejected(self):
        config = load_config()
        config["monitoring"]["ram_warning"] = config["monitoring"]["ram_critical"]
        with self.assertRaisesRegex(ValueError, "thresholds"):
            validate_config(config)

    def test_invalid_config_file_is_rejected(self):
        import os
        import tempfile
        from unittest.mock import patch
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "invalid.json"
            config = load_config()
            config["network"]["timeout_ms"] = 0
            path.write_text(json.dumps(config), encoding="utf-8")
            with patch.dict(os.environ, {"ITOT_CONFIG": str(path)}):
                with self.assertRaisesRegex(ValueError, "timeout_ms"):
                    load_config()

    def test_threshold_boundaries_are_inclusive(self):
        self.assertEqual(threshold_status(79.9, 80, 90), "OK")
        self.assertEqual(threshold_status(80, 80, 90), "WARNING")
        self.assertEqual(threshold_status(90, 80, 90), "CRITICAL")

    def test_linux_service_report_uses_shared_json_contract(self):
        import os
        import tempfile
        from unittest.mock import patch
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "service.json"
            log_dir = Path(directory) / "logs"
            with patch.dict(os.environ, {"ITOT_LOGS": str(log_dir)}):
                GENERATOR.services([str(path), "backup|inactive|enabled|WARNING"])
            generated = json.loads(path.read_text(encoding="utf-8"))
            events = [json.loads(line) for line in (log_dir / "toolkit.log").read_text(encoding="utf-8").splitlines()]
        self.assertTrue(validate_report(generated)[0])
        self.assertEqual(generated["platform"], "Linux")
        self.assertEqual(generated["status"], "WARNING")
        self.assertTrue(generated["warnings"])
        self.assertEqual(events[0]["module"], "service_check")
        self.assertEqual(events[0]["level"], "WARNING")

    def test_disabled_required_linux_service_is_warning(self):
        import tempfile
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "service.json"
            GENERATOR.services([str(path), "cron|inactive|disabled|DISABLED"])
            generated = json.loads(path.read_text(encoding="utf-8"))
        self.assertEqual(generated["status"], "WARNING")
        self.assertEqual(generated["results"]["services"][0]["result"], "WARNING")

    def test_disabled_optional_linux_service_is_informational(self):
        import tempfile
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "service.json"
            GENERATOR.services([str(path), "ssh|inactive|disabled|DISABLED"])
            generated = json.loads(path.read_text(encoding="utf-8"))
        self.assertEqual(generated["status"], "OK")
        self.assertEqual(generated["results"]["services"][0]["result"], "DISABLED")

    def test_linux_network_report_uses_cross_platform_interface_shape(self):
        import tempfile
        from unittest.mock import patch
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "network.json"
            with patch.object(GENERATOR.subprocess, "check_output", return_value="eth0 UP 192.0.2.10/24\n"):
                GENERATOR.network([str(path), "192.0.2.1", "true", "true", "true", "1.1.1.1=true"])
            results = json.loads(path.read_text(encoding="utf-8"))["results"]
        self.assertEqual(results["interfaces"], [{"name": "eth0", "status": "UP", "addresses": ["192.0.2.10/24"]}])
        self.assertEqual(results["internet_targets"], [{"target": "1.1.1.1", "reachable": True}])
        self.assertIn("dns_servers", results)

    def test_linux_system_collection_failures_are_reported(self):
        import os
        import tempfile
        from unittest.mock import patch
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "system.json"
            logs = Path(directory) / "logs"
            args = [str(path), "HOST", "Linux", "kernel", "CPU", "4", "8G", "up 1 hour"]
            with patch.dict(os.environ, {"ITOT_LOGS": str(logs)}):
                with patch.object(GENERATOR.subprocess, "check_output", side_effect=OSError("command missing")):
                    GENERATOR.system(args)
            generated = json.loads(path.read_text(encoding="utf-8"))
        self.assertEqual(generated["status"], "ERROR")
        self.assertTrue(any("Storage collection failed" in item for item in generated["errors"]))
        self.assertTrue(any("Network interface collection failed" in item for item in generated["errors"]))


if __name__ == "__main__":
    unittest.main()
