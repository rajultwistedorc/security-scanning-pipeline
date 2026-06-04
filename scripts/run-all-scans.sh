#!/usr/bin/env bash
# Run all security scanners locally and write JSON/SARIF under reports/
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
REPORTS="${REPORTS_DIR:-$ROOT/reports}"
mkdir -p "$REPORTS"

log() { printf '[%s] %s\n' "$(date -u +%H:%M:%S)" "$*"; }
need() {
  if ! command -v "$1" >/dev/null 2>&1; then
    echo "Missing required tool: $1" >&2
    exit 1
  fi
}

IMAGE="${IMAGE_NAME:-security-scanning-pipeline:local}"

log "=== SAST (Semgrep) ==="
need semgrep
semgrep scan \
  --config p/python \
  --config p/flask \
  --config p/owasp-top-ten \
  --config config/semgrep-rules.yml \
  --json -o "$REPORTS/semgrep.json" \
  --sarif -o "$REPORTS/semgrep.sarif" \
  . || true

log "=== Secret scan (Gitleaks) ==="
need gitleaks
gitleaks detect \
  --source "$ROOT" \
  --config "$ROOT/config/.gitleaks.toml" \
  --report-path "$REPORTS/gitleaks.json" \
  --report-format json \
  --verbose || true

log "=== Dependency scan (Trivy FS) ==="
need trivy
trivy fs "$ROOT" \
  --config "$ROOT/config/trivy-config.yml" \
  --format json \
  --output "$REPORTS/trivy-fs.json" \
  --severity CRITICAL,HIGH,MEDIUM || true

log "=== Container scan (Trivy image) ==="
docker build -t "$IMAGE" ./app
trivy image "$IMAGE" \
  --config "$ROOT/config/trivy-config.yml" \
  --format json \
  --output "$REPORTS/trivy-image.json" \
  --severity CRITICAL,HIGH,MEDIUM || true

log "=== Python dependency audit (pip-audit) ==="
if command -v pip-audit >/dev/null 2>&1; then
  (cd app && pip-audit -r requirements.txt --format json -o "$REPORTS/pip-audit.json") || true
else
  log "pip-audit not installed; skipping"
fi

log "=== IaC scan (Checkov) ==="
need checkov
checkov -d "$ROOT" -c config/checkov-config.yml \
  -o json --output-file-path "$REPORTS/checkov.json" \
  -o sarif --output-file-path "$REPORTS/checkov.sarif" || true

log "=== DAST (OWASP ZAP baseline) — optional ==="
if command -v docker >/dev/null 2>&1; then
  docker rm -f zap-target 2>/dev/null || true
  docker run -d --name zap-target -p 5000:5000 "$IMAGE" || true
  sleep 5
  if curl -sf http://127.0.0.1:5000/health >/dev/null; then
    if docker run --rm -v "$REPORTS:/zap/wrk:rw" \
      -t owasp/zap2docker-stable zap-baseline.py \
      -t http://host.docker.internal:5000 \
      -J "$REPORTS/zap-baseline.json" \
      -r "$REPORTS/zap-baseline.html" 2>/dev/null; then
      log "ZAP baseline completed"
    else
      log "ZAP scan failed or image unavailable; skip on CI-less hosts"
    fi
  fi
  docker rm -f zap-target 2>/dev/null || true
else
  log "docker not available; skipping DAST"
fi

log "=== Parse & report ==="
REPORTS_DIR="$REPORTS" ROOT="$ROOT" "$ROOT/scripts/parse-results.sh"
REPORTS_DIR="$REPORTS" "$ROOT/scripts/generate-report.sh"

log "Done. Reports in $REPORTS"
