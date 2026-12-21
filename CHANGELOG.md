# Changelog / 変更履歴

All notable changes to this project will be documented in this file.
本プロジェクトの主な変更履歴を記載します。

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.1.0] - 2026-12-22

### Added
- Initial open-source preparation of **Cloud Disk Analyzer** for macOS (`src/CloudDiskAnalyzer.m`, `src/cloud-size.m`).
- Zero-download inspection of cloud-only (`dataless`) files using `IOPOL_MATERIALIZE_DATALESS_FILES_OFF`.
- Separation of logical cloud size (`st_size`) and actual local disk usage (`st_blocks * 512`).
- Explicit unknown/unavailable reporting for indeterminate items (e.g., Google Docs pointers, zero-byte dataless stubs, unreadable entries).
- Automatic Japanese / English UI localization based on system language.
- Isolated dummy-data test suite (`tests/run_tests.sh`) and static security audit script (`scripts/security_audit.sh`).
- GitHub Actions CI workflow (macOS build, isolated tests, Gitleaks secret scan, static privacy audit) and Dependabot configuration.
- Bilingual documentation (`README.md`, `README.ja.md`, `PRIVACY.md`, `SECURITY.md`, `CONTRIBUTING.md`, `LICENSE`).
