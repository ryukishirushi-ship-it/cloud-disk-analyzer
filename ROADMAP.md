# Roadmap / ロードマップ

Cloud Disk Analyzer evolves in focused, safety-first phases. Unimplemented items below are **planned**—not yet shipped.

---

## v0.1.0 (Current — Foundation & Zero-Download Core)
- [x] Process-wide `IOPOL_MATERIALIZE_DATALESS_FILES_OFF` (Apple TN3150) + `SF_DATALESS` directory `FTS_SKIP` + `EDEADLK` classification
- [x] Logical cloud size (`st_size`) vs. local physical disk usage (`st_blocks * 512`)
- [x] Finder floating bar, optional menu bar mode, and standalone CLI (`--print`)
- [x] Read-only local quota display for Google Drive and Dropbox (zero network calls)
- [x] Bilingual UI & docs (English / Japanese), Universal Binary build (`arm64` + `x86_64`), isolated tests & CI

---

## v0.2 (Storage Diff & Safe Cache Classification)
- [ ] **Local Snapshot & Diff (`--snapshot` / `--diff`)**: Save folder size snapshots locally in SQLite and pinpoint which folders grew since the last scan (helpful for AI coding agents and media workflows).
- [ ] **Declarative Cache Classification Rules (Read-Only)**: JSON-based rule definitions for AI dev tool caches, video editor caches, build artifacts, and ML models—with strict safety categories (`safe_regenerable` vs. `project_data` vs. `unknown = never suggest`).
- [ ] **Community Rule Contributions**: Schema and validation CI so external contributors can add new app cache rules without writing native code.
- [ ] **APFS Clone / Hardlink / Purgeable Space Explanation**: Deduplicate shared blocks and clearly explain macOS purgeable space.
- [ ] **Signed & Notarized Release + Homebrew Formula/Cask**: Pending Apple Developer ID enrollment.

---

## v0.3+ (Multi-Volume & Advanced Local Analysis)
- [ ] **Offline Multi-SSD / NAS / Cloud Catalog**: Browse sizes of disconnected external drives and cloud roots from a local read-only index.
- [ ] **Safe Duplicate Detection**: Find duplicate local files while strictly excluding `SF_DATALESS` cloud-only files and APFS clones.
- [ ] **Reclaimable Space Estimator**: Estimate actual bytes freed before any user-initiated cleanup (trash-only, with `lstat` TOCTOU verification and cloud-root protection).
- [ ] **Optional Local-Only AI Summary**: Offline explanation of storage growth via local models (zero external transmission).
