.PHONY: help install scan parse report clean run-app build-image

ROOT := $(CURDIR)
REPORTS_DIR := $(ROOT)/reports
export REPORTS_DIR
export ROOT

help:
	@echo "Security scanning pipeline"
	@echo ""
	@echo "  make install      Install Python app deps (local dev)"
	@echo "  make scan         Run all scanners (requires CLI tools)"
	@echo "  make parse        Parse reports -> summary.json"
	@echo "  make report       Generate HTML report"
	@echo "  make run-app      Run Flask app locally"
	@echo "  make build-image  Build Docker image"
	@echo "  make clean        Remove report artifacts"

install:
	pip install -r app/requirements.txt
	pip install pip-audit checkov 2>/dev/null || true

scan:
	bash scripts/run-all-scans.sh

parse:
	bash scripts/parse-results.sh

report:
	bash scripts/generate-report.sh

run-app:
	cd app && python main.py

build-image:
	docker build -t security-scanning-pipeline:local ./app

clean:
	rm -rf reports/*.json reports/*.sarif reports/*.html reports/summary.json 2>/dev/null || true
