"""Unit tests for measure_rules_quota."""

from __future__ import annotations

import json
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "scripts"))
import measure_rules_quota as mrq


class TestMeasureRulesQuota(unittest.TestCase):
    """Verify plugin discovery, token estimation, and transcript aggregation."""

    def test_compute_report_exceeds_threshold(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            config_dir = root / "config"
            agy_dir = root / "antigravity"

            # Global plugin with 900 chars (~300 tokens)
            rule_file = config_dir / "plugins" / "global-plug" / "rules" / "AGENTS.md"
            rule_file.parent.mkdir(parents=True)
            rule_file.write_text("x" * 900, encoding="utf-8")

            # Extra plugin via plugins.json with skill frontmatter
            extra = root / "extra_repo" / "my-plug"
            skill_file = extra / "skills" / "demo" / "SKILL.md"
            skill_file.parent.mkdir(parents=True)
            skill_file.write_text("---\nname: demo\n---\nbody", encoding="utf-8")

            plugins_json = config_dir / "plugins.json"
            plugins_json.write_text(
                json.dumps({"entries": [{"path": str(root / "extra_repo"), "include_only": ["my-plug"]}]}),
                encoding="utf-8",
            )

            # Transcript with 2 steps @ 1000 total tokens each -> 300+/1000 > 20%
            log_file = agy_dir / "brain" / "conv1" / ".system_generated" / "logs" / "transcript.jsonl"
            log_file.parent.mkdir(parents=True)
            lines = [
                json.dumps({
                    "type": "PLANNER_RESPONSE",
                    "created_at": "2026-12-15T10:00:00Z",
                    "input_tokens": 500,
                    "cache_read_tokens": 400,
                    "output_tokens": 100,
                }),
                json.dumps({
                    "type": "PLANNER_RESPONSE",
                    "created_at": "2026-12-15T10:01:00Z",
                    "input_tokens": 200,
                    "cache_read_tokens": 700,
                    "output_tokens": 100,
                }),
                # Old step outside 7-day window should be ignored
                json.dumps({
                    "type": "PLANNER_RESPONSE",
                    "created_at": "2026-11-01T10:00:00Z",
                    "input_tokens": 90000,
                    "cache_read_tokens": 0,
                    "output_tokens": 0,
                }),
            ]
            log_file.write_text("\n".join(lines), encoding="utf-8")

            now_epoch = mrq._parse_iso_epoch("2026-12-15T12:00:00Z")
            report = mrq.compute_report(config_dir, agy_dir, days=7, threshold_pct=20.0, now_epoch=now_epoch)

            self.assertEqual(report["conversations"], 1)
            self.assertEqual(report["steps"], 2)
            self.assertEqual(report["rules_tokens"], 300)
            self.assertEqual(report["total_tokens"], 2000)
            self.assertEqual(report["exceeds_threshold"], True)

    def test_disabled_plugins_excluded_and_standalone_skills_counted(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            config_dir = root / "config"
            agy_dir = root / "antigravity"

            # Disabled plugin should be ignored
            disabled_skill = config_dir / "plugins" / "off-plug" / "skills" / "s1" / "SKILL.md"
            disabled_skill.parent.mkdir(parents=True)
            disabled_skill.write_text("---\nname: s1\ndescription: " + "z" * 300 + "\n---\n", encoding="utf-8")
            (config_dir / "config.json").write_text(
                json.dumps({"plugins": {"off-plug": {"enabled": False}}}),
                encoding="utf-8",
            )

            # Standalone skill under config/skills should be counted
            standalone = config_dir / "skills" / "solo" / "SKILL.md"
            standalone.parent.mkdir(parents=True)
            standalone.write_text("---\nname: solo\ndescription: short\n---\n", encoding="utf-8")

            report = mrq.compute_report(config_dir, agy_dir, days=7, threshold_pct=20.0)
            self.assertGreater(report["skills_tokens"], 0)
            self.assertLess(report["skills_tokens"], 100)

    def test_empty_brain_returns_zero_without_error(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            report = mrq.compute_report(root / "cfg", root / "agy", days=7, threshold_pct=20.0)
            self.assertEqual(report["steps"], 0)
            self.assertEqual(report["overhead_pct"], 0.0)
            self.assertEqual(report["exceeds_threshold"], False)


if __name__ == "__main__":
    unittest.main()
