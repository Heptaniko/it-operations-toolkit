import json
import unittest

from dashboard.data import latest_by_module, load_reports, overview_metrics, validate_report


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


if __name__ == "__main__":
    unittest.main()
