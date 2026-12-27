"""Measure Antigravity rules/skills/MCP token share over recent conversations."""

from __future__ import annotations

import argparse
from datetime import datetime, timezone
import json
from pathlib import Path


def _load_disabled_plugins(config_dir: Path) -> set[str]:
    """Return plugin directory names explicitly disabled in config.json."""
    cfg_path = config_dir / "config.json"
    if not cfg_path.is_file():
        return set()
    try:
        data = json.loads(cfg_path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError):
        return set()
    plugins = data.get("plugins", {})
    if not isinstance(plugins, dict):
        return set()
    return {
        name for name, info in plugins.items()
        if isinstance(info, dict) and info.get("enabled") is False
    }


def discover_plugin_dirs(config_dir: Path) -> list[Path]:
    """Return enabled plugin directories from global plugins and plugins.json."""
    disabled = _load_disabled_plugins(config_dir)
    dirs: list[Path] = []
    global_plugins = config_dir / "plugins"
    if global_plugins.is_dir():
        dirs.extend(
            p for p in global_plugins.iterdir()
            if p.is_dir() and p.name not in disabled
        )

    plugins_json = config_dir / "plugins.json"
    if plugins_json.is_file():
        data = json.loads(plugins_json.read_text(encoding="utf-8"))
        for entry in data.get("entries", []):
            base = Path(entry.get("path", ""))
            for name in entry.get("include_only", []):
                if name in disabled:
                    continue
                candidate = base / name
                if candidate.is_dir():
                    dirs.append(candidate)
    return dirs


def estimate_rules_tokens(plugin_dirs: list[Path]) -> int:
    """Estimate token count for all active plugin rules (~3 chars/token)."""
    chars = 0
    for pdir in plugin_dirs:
        rules_dir = pdir / "rules"
        if rules_dir.is_dir():
            for md_file in rules_dir.glob("*.md"):
                chars += len(md_file.read_text(encoding="utf-8", errors="ignore"))
    return round(chars / 3)


def estimate_skills_tokens(plugin_dirs: list[Path], config_dir: Path | None = None) -> int:
    """Estimate token count for plugin and standalone skill frontmatter descriptions."""
    skill_roots = [pdir / "skills" for pdir in plugin_dirs]
    if config_dir is not None:
        skill_roots.append(config_dir / "skills")
    chars = 0
    for skills_dir in skill_roots:
        if not skills_dir.is_dir():
            continue
        for skill_md in skills_dir.glob("*/SKILL.md"):
            text = skill_md.read_text(encoding="utf-8", errors="ignore")
            if text.startswith("---"):
                end = text.find("---", 3)
                if end != -1:
                    chars += (end - 3) + len(str(skill_md)) + 10
    return round(chars / 3)


def estimate_mcp_tokens(mcp_dir: Path) -> int:
    """Estimate token count for lazy MCP tool declarations."""
    if not mcp_dir.is_dir():
        return 0
    chars = 0
    for server_dir in mcp_dir.iterdir():
        if server_dir.is_dir():
            chars += len(server_dir.name) + 8
            for tool_file in server_dir.glob("*.json"):
                chars += len(tool_file.stem) + 4
    return round(chars / 3)


def _parse_iso_epoch(ts: str) -> float | None:
    if not ts:
        return None
    try:
        return datetime.fromisoformat(ts.replace("Z", "+00:00")).timestamp()
    except ValueError:
        return None


def collect_transcript_usage(
    brain_dir: Path, cutoff_epoch: float
) -> tuple[int, int, int, int, int]:
    """Sum token counts from PLANNER_RESPONSE steps since cutoff_epoch."""
    convs = steps = total_in = total_cache = total_out = 0
    if not brain_dir.is_dir():
        return (0, 0, 0, 0, 0)

    for transcript in brain_dir.glob("*/.system_generated/logs/transcript.jsonl"):
        if transcript.stat().st_mtime < cutoff_epoch:
            continue
        conv_steps = 0
        with transcript.open(encoding="utf-8", errors="ignore") as fh:
            for line in fh:
                if "PLANNER_RESPONSE" not in line:
                    continue
                try:
                    obj = json.loads(line)
                except json.JSONDecodeError:
                    continue
                if "input_tokens" not in obj:
                    continue
                step_ts = _parse_iso_epoch(str(obj.get("created_at", "")))
                if step_ts is not None and step_ts < cutoff_epoch:
                    continue
                conv_steps += 1
                total_in += int(obj.get("input_tokens") or 0)
                total_cache += int(obj.get("cache_read_tokens") or 0)
                total_out += int(obj.get("output_tokens") or 0)
        if conv_steps > 0:
            convs += 1
            steps += conv_steps
    return (convs, steps, total_in, total_cache, total_out)


def compute_report(
    config_dir: Path,
    antigravity_dir: Path,
    days: int,
    threshold_pct: float,
    now_epoch: float | None = None,
) -> dict[str, int | float | bool]:
    """Compute customization share report over the trailing window."""
    now = now_epoch if now_epoch is not None else datetime.now(timezone.utc).timestamp()
    cutoff = now - days * 86400

    plugin_dirs = discover_plugin_dirs(config_dir)
    rules_tokens = estimate_rules_tokens(plugin_dirs)
    skills_tokens = estimate_skills_tokens(plugin_dirs, config_dir)
    mcp_tokens = estimate_mcp_tokens(antigravity_dir / "mcp")
    overhead_per_step = rules_tokens + skills_tokens + mcp_tokens

    convs, steps, total_in, total_cache, total_out = collect_transcript_usage(
        antigravity_dir / "brain", cutoff
    )
    total_tokens = total_in + total_cache + total_out
    overhead_total = overhead_per_step * steps
    overhead_pct = round((overhead_total / total_tokens) * 100, 1) if total_tokens else 0.0
    in_sum = total_in + total_cache
    cache_hit_pct = round((total_cache / in_sum) * 100, 1) if in_sum else 0.0

    return {
        "days": days,
        "conversations": convs,
        "steps": steps,
        "rules_tokens": rules_tokens,
        "skills_tokens": skills_tokens,
        "mcp_tokens": mcp_tokens,
        "overhead_per_step": overhead_per_step,
        "overhead_total": overhead_total,
        "total_tokens": total_tokens,
        "overhead_pct": overhead_pct,
        "cache_hit_pct": cache_hit_pct,
        "threshold_pct": threshold_pct,
        "exceeds_threshold": overhead_pct > threshold_pct,
    }


def main() -> None:
    parser = argparse.ArgumentParser(description="Measure Antigravity rules token share.")
    parser.add_argument("--days", type=int, default=7)
    parser.add_argument("--threshold", type=float, default=20.0)
    args = parser.parse_args()

    gemini_dir = Path.home() / ".gemini"
    report = compute_report(
        config_dir=gemini_dir / "config",
        antigravity_dir=gemini_dir / "antigravity",
        days=args.days,
        threshold_pct=args.threshold,
    )
    print(json.dumps(report))


if __name__ == "__main__":
    main()
