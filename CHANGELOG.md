# Changelog

All notable changes to PC Health Logger are documented here.
The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/)
and this project uses [Semantic Versioning](https://semver.org/).

## [1.0.0] - 2026-12-06

### Added

- `logger.ps1` sampler for CPU, RAM and free C: disk space with configurable interval, sample count and output file.
- CSV storage with invariant culture formatting.
- `Start-Health.ps1` dashboard server with `/api/info`, `/api/metrics` and a phone-friendly UI (canvas chart, range selector, auto refresh).
- Smoke test `Test-HealthLogger.ps1` and GitHub Actions CI workflow.
