#!/usr/bin/env bash
# Normalize scanner outputs into reports/summary.json
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REPORTS="${REPORTS_DIR:-$ROOT/reports}"
mkdir -p "$REPORTS"

export ROOT REPORTS_DIR

python3 <<'PY'
import json
import os
from datetime import datetime, timezone
from pathlib import Path

root = Path(os.environ.get("ROOT", ".")).resolve()
reports = Path(os.environ.get("REPORTS_DIR", root / "reports"))
reports.mkdir(parents=True, exist_ok=True)

def load_json(path: Path):
    if not path.is_file():
        return None
    try:
        with path.open(encoding="utf-8") as f:
            return json.load(f)
    except (json.JSONDecodeError, OSError):
        return None

def count_semgrep(data):
    if not data:
        return 0
    return len(data.get("results", []))

def count_gitleaks(data):
    if not data:
        return 0
    return len(data)

def count_trivy(data):
    if not data:
        return 0
    total = 0
    for r in data.get("Results", []):
        total += len(r.get("Vulnerabilities") or [])
        total += len(r.get("Misconfigurations") or [])
        total += len(r.get("Secrets") or [])
    return total

def count_checkov(data):
    if not data:
        return 0
    if isinstance(data, list) and data and "results" in data[0]:
        failed = data[0]["results"].get("failed_checks", [])
        return len(failed)
    return 0

def count_pip_audit(data):
    if not data:
        return 0
    return len(data.get("vulnerabilities", data if isinstance(data, list) else []))

scanners = {
    "semgrep": {
        "file": "semgrep.json",
        "counter": count_semgrep,
    },
    "gitleaks": {
        "file": "gitleaks.json",
        "counter": count_gitleaks,
    },
    "trivy_fs": {
        "file": "trivy-fs.json",
        "counter": count_trivy,
    },
    "trivy_image": {
        "file": "trivy-image.json",
        "counter": count_trivy,
    },
    "checkov": {
        "file": "checkov.json",
        "counter": count_checkov,
    },
    "pip_audit": {
        "file": "pip-audit.json",
        "counter": count_pip_audit,
    },
}

summary = {
    "generated_at": datetime.now(timezone.utc).isoformat(),
    "project": root.name,
    "scanners": {},
    "totals": {"findings": 0, "scanners_run": 0},
}

for name, meta in scanners.items():
    path = reports / meta["file"]
    data = load_json(path)
    count = meta["counter"](data) if data is not None else None
    entry = {
        "report": str(path.relative_to(root)) if path.is_file() else None,
        "present": path.is_file(),
        "findings": count,
    }
    summary["scanners"][name] = entry
    if path.is_file():
        summary["totals"]["scanners_run"] += 1
    if count is not None:
        summary["totals"]["findings"] += count

out = reports / "summary.json"
with out.open("w", encoding="utf-8") as f:
    json.dump(summary, f, indent=2)
print(f"Wrote {out}")
PY
