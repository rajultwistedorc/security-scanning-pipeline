#!/usr/bin/env bash
# Build a human-readable HTML report from reports/summary.json
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REPORTS="${REPORTS_DIR:-$ROOT/reports}"
SUMMARY="$REPORTS/summary.json"
OUTPUT="$REPORTS/security-report.html"

if [[ ! -f "$SUMMARY" ]]; then
  echo "Missing $SUMMARY — run parse-results.sh first" >&2
  exit 1
fi

python3 <<PY
import json
from pathlib import Path

summary_path = Path(r"$SUMMARY")
out_path = Path(r"$OUTPUT")
summary = json.loads(summary_path.read_text(encoding="utf-8"))

rows = []
for name, data in sorted(summary.get("scanners", {}).items()):
    findings = data.get("findings")
    findings_s = "—" if findings is None else str(findings)
    present = "yes" if data.get("present") else "no"
    report = data.get("report") or "—"
    rows.append(
        f"<tr><td>{name}</td><td>{present}</td><td>{findings_s}</td><td><code>{report}</code></td></tr>"
    )

html = f"""<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8"/>
  <title>Security Scan Report — {summary.get("project", "project")}</title>
  <style>
    body {{ font-family: system-ui, sans-serif; margin: 2rem; color: #1a1a1a; }}
    h1 {{ font-size: 1.5rem; }}
    table {{ border-collapse: collapse; width: 100%; max-width: 720px; }}
    th, td {{ border: 1px solid #ccc; padding: 0.5rem 0.75rem; text-align: left; }}
    th {{ background: #f4f4f4; }}
    .meta {{ color: #555; font-size: 0.9rem; }}
    .total {{ font-weight: 600; margin-top: 1rem; }}
  </style>
</head>
<body>
  <h1>Security Scan Summary</h1>
  <p class="meta">Generated: {summary.get("generated_at", "unknown")}</p>
  <table>
    <thead><tr><th>Scanner</th><th>Report present</th><th>Findings</th><th>File</th></tr></thead>
    <tbody>
      {"".join(rows)}
    </tbody>
  </table>
  <p class="total">Total findings (approx.): {summary.get("totals", {}).get("findings", 0)}</p>
  <p class="meta">Run locally: <code>make scan</code> · CI workflows under <code>.github/workflows/</code></p>
</body>
</html>
"""

out_path.write_text(html, encoding="utf-8")
print(f"Wrote {out_path}")
PY
