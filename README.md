# Security Scanning Pipeline

End-to-end DevSecOps reference: SAST, container scanning, dependency auditing, secret detection, IaC policy checks, and DAST — runnable locally and in GitHub Actions.

## Layout

```
.github/workflows/   # CI: sast, container, dependency, secret, iac, dast
app/                 # Sample Flask app + Dockerfile
config/              # Semgrep, Trivy, Checkov, Gitleaks configs
iac/                 # Sample Terraform for Checkov
scripts/             # run-all-scans.sh, parse-results.sh, generate-report.sh
reports/             # Generated scan output (gitignored)
```

## Quick start

### Prerequisites

| Tool | Used for |
|------|----------|
| [Semgrep](https://semgrep.dev/docs/getting-started/) | SAST |
| [Trivy](https://aquasecurity.github.io/trivy/) | FS + image vulnerabilities |
| [Gitleaks](https://github.com/gitleaks/gitleaks) | Secrets |
| [Checkov](https://www.checkov.io/) | IaC / Dockerfile |
| [pip-audit](https://pypi.org/project/pip-audit/) | Python dependencies |
| Docker | Container build + DAST target |

### Local scans

```bash
make install    # optional: app + pip-audit/checkov
make scan       # all scanners -> reports/
make report     # HTML summary at reports/security-report.html
```

Or run individual steps:

```bash
bash scripts/run-all-scans.sh
bash scripts/parse-results.sh
bash scripts/generate-report.sh
```

### Run the sample app

```bash
make run-app
# or
make build-image && docker run --rm -p 5000:5000 security-scanning-pipeline:local
curl http://127.0.0.1:5000/health
```

## GitHub Actions

| Workflow | Scanner | Trigger |
|----------|---------|---------|
| `sast.yml` | Semgrep | push, PR |
| `container-scan.yml` | Trivy (image) | push/PR (app paths) |
| `dependency-scan.yml` | Trivy FS + pip-audit | push, PR, weekly |
| `secret-scan.yml` | Gitleaks | push, PR |
| `iac-scan.yml` | Checkov | push/PR (iac, Dockerfile) |
| `dast.yml` | OWASP ZAP baseline | PR (app), weekly, manual |

Optional: set `SEMGREP_APP_TOKEN` for Semgrep Cloud features.

SARIF uploads use `github/codeql-action/upload-sarif` where supported (requires GitHub Advanced Security on private repos).

## Configuration

- `config/semgrep-rules.yml` — custom Semgrep rules (Flask, secrets, Dockerfile)
- `config/trivy-config.yml` — severity, skip dirs, secret config path
- `config/checkov-config.yml` — frameworks and output formats
- `config/.gitleaks.toml` — allowlists and extended rules

## License

MIT — use as a template for your own pipelines.
