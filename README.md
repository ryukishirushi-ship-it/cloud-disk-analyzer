<p align="center">
  <img src="./docs/assets/app-icon.png" width="96" alt="Cloud Disk Analyzer Icon" />
</p>

<h1 align="center">Cloud Disk Analyzer</h1>

<p align="center">
  <strong>Local-first, privacy-focused macOS storage analyzer for both local disks and undownloaded cloud-only files — with zero downloads.</strong>
</p>

<p align="center">
  <a href="./README.ja.md">日本語版 README (Japanese)</a> ·
  <a href="./ROADMAP.md">Roadmap</a> ·
  <a href="./PRIVACY.md">Privacy</a> ·
  <a href="./SECURITY.md">Security</a> ·
  <a href="./LICENSE">MIT License</a>
</p>

---

## Demo (Synthetic Data)

![Cloud Disk Analyzer Demo](./docs/assets/demo.gif)

*All filenames, folder names, and capacities shown in visuals are synthetic sample data.*

---

## What Problem Does It Solve?

If you work with **iCloud Drive, Google Drive for desktop, Dropbox, or OneDrive** on macOS — especially with large video footage, photo archives, or AI development environments — you quickly hit a painful blind spot:

1. **You cannot see how big cloud-only folders really are** without risking accidental downloads that eat your SSD and bandwidth.
2. **Standard disk analyzers blur logical size and local disk usage**, making it hard to tell whether a 64 GB folder is sitting on your SSD or only in the cloud.
3. **Many cleanup tools phone home, bundle telemetry, or offer risky direct deletion** near synced cloud roots.

Cloud Disk Analyzer solves this directly inside your macOS Finder workflow (and Terminal CLI) with **zero network calls** and **zero unintended downloads**.

![Cloud vs Local Comparison](./docs/assets/comparison-cloud-vs-local.png)

---

## How It Differs from Traditional Disk Analyzers

| Capability | Traditional Disk Analyzers | Cloud Disk Analyzer |
| --- | --- | --- |
| **Undownloaded cloud-only size** | Often reports `0 B` or triggers downloads | Reads logical `st_size` with **0 B downloaded** |
| **Apple TN3150 non-materialization** | Frequently absent | Process-wide `IOPOL_MATERIALIZE_DATALESS_FILES_OFF` + `SF_DATALESS` `FTS_SKIP` + `EDEADLK` handling |
| **Cloud vs. Local separation** | Single combined figure | Always separates **Cloud logical (`st_size`)** and **Local physical (`st_blocks * 512`)** |
| **Finder integration** | Separate heavy window | Lightweight floating HUD bar directly under Finder + CLI (`--print`) |
| **Network / Telemetry** | Varies | **100% offline, zero telemetry, read-only** |
| **Dependencies** | Large runtimes / third-party packages | **Zero third-party dependencies** (native Objective-C + AppKit + system `libsqlite3`) |

![Feature Overview](./docs/assets/feature-overview.png)

---

## Screenshot

![Finder Floating Bar Screenshot](./docs/assets/screenshot-finder-bar.png)

---

## Supported OS & Cloud Services

### Operating System & Architecture
- **macOS 13 (Ventura) or later**
- **Apple Silicon (`arm64`) and Intel (`x86_64`)** — Universal Binary supported via `./scripts/build.sh --universal`
- Requires Xcode Command Line Tools (`clang`) to build from source

### Cloud Storage Support Status

| Service | Undownloaded File Size | Local Disk Usage | Account Quota (Local Read-Only) | Status |
| --- | --- | --- | --- | --- |
| **Local Storage (APFS / HFS+)** | N/A | Supported | Volume free space | Supported |
| **iCloud Drive** (`~/Library/Mobile Documents/`) | Supported (`SF_DATALESS` + `st_size`) | Supported | Not implemented | Supported (folder/selection level) |
| **Google Drive for desktop** (`~/Library/CloudStorage/GoogleDrive-*`) | Supported (regular files) | Supported | Supported (reads local `metadata_sqlite_db` read-only) | Supported (Google Docs/Sheets/Slides reported as unknown) |
| **Dropbox (File Provider)** (`~/Library/CloudStorage/Dropbox*`) | Supported | Supported | Plan capacity inferred from local `~/.dropbox/info.json` (Basic/Plus/Pro) | Supported |
| **OneDrive (File Provider)** (`~/Library/CloudStorage/OneDrive*`) | Supported (via File Provider metadata) | Supported | Not implemented | Partial (size inspection only) |
| **Box / Nextcloud / S3 / Other cloud APIs** | Not implemented | Local files only | Not implemented | Not supported |

> Unlisted cloud services are **not** supported. Cloud API integration is not currently implemented; all inspection is performed locally via filesystem metadata and read-only local client databases.

---

## Installation & Uninstallation

### Option 1: Build from Source (Recommended — No Gatekeeper Friction)

Building locally signs the app on your own Mac and requires no third-party runtimes:

```bash
xcode-select --install   # if clang is not installed yet
git clone https://github.com/ryukishirushi-ship-it/cloud-disk-analyzer.git
cd cloud-disk-analyzer
./scripts/build.sh --install
```

To build a Universal Binary (`arm64` + `x86_64`):

```bash
./scripts/build.sh --universal
```

### Option 2: Prebuilt Archive from GitHub Releases
- Download `CloudDiskAnalyzer-v0.1.0-macos-universal.zip` and `SHA256SUMS.txt` from Releases (once published) and verify integrity:
  ```bash
  shasum -a 256 -c SHA256SUMS.txt
  ```
- **Gatekeeper note**: Prebuilt v0.1.0 archives are ad-hoc signed (not yet Apple Developer ID notarized). We **do not** recommend disabling macOS security protections; if macOS blocks an ad-hoc signed binary, please use **Option 1 (Build from Source)** until notarized releases are available.

### Uninstallation

```bash
./scripts/build.sh --uninstall
```

Or manually delete `~/Applications/Cloud Disk Analyzer.app` and run `defaults delete org.clouddiskanalyzer.app`.

---

## Basic Usage

### Finder Floating Bar (GUI)
1. Launch `Cloud Disk Analyzer.app` (`open "$HOME/Applications/Cloud Disk Analyzer.app"`).
2. Grant **Automation permission for Finder** when prompted so the app can read the active Finder window position and selection.
3. Select any file or folder in Finder (or leave nothing selected to inspect the current folder).
4. To enable the optional menu bar indicator:
   ```bash
   defaults write org.clouddiskanalyzer.app showMenuBar -bool YES
   ```
5. To quit when the menu bar icon is hidden, open `Cloud Disk Analyzer.app` a second time.

### Terminal CLI

```bash
# Tab-separated output (synthetic example path)
./build/CloudDiskAnalyzer --print /tmp/demo-workspace/project-alpha
# Output:
# /tmp/demo-workspace/project-alpha	cloud=4.2 GB	local=1.1 GB	files=128	cloudOnly=84	unknown=2

# Standalone single-shot summary CLI
./build/cloud-size --print /tmp/demo-workspace/project-alpha
```

---

## Privacy & Security Architecture

- **Zero network requests**: No HTTP/HTTPS or socket code; `otool -L` verifies zero networking frameworks are linked.
- **Fail-closed dataless protection**: Calls `setiopolicy_np(IOPOL_TYPE_VFS_MATERIALIZE_DATALESS_FILES, IOPOL_SCOPE_PROCESS, IOPOL_MATERIALIZE_DATALESS_FILES_OFF)` on startup and exits immediately if unavailable.
- **No symlink escape**: Traverses with `fts_open(..., FTS_PHYSICAL | FTS_NOCHDIR, NULL)`.
- **No `SF_DATALESS` directory descent**: Skips undownloaded directories via `FTS_SKIP` and classifies `EDEADLK` as cloud-only.
- **Read-only**: Never deletes, moves, or modifies user files. Opens Google Drive SQLite metadata strictly with `SQLITE_OPEN_READONLY`.
- **Honest reporting**: Indeterminate sizes (`.gdoc`, `.gsheet`, 0-byte dataless stubs, permission-denied folders) are reported as `unknown` — never guessed.

See [PRIVACY.md](./PRIVACY.md) and [SECURITY.md](./SECURITY.md) for details.

---

## Technical Architecture

- **Language**: Native Objective-C (`src/CloudDiskAnalyzer.m`, `src/cloud-size.m`)
- **System Frameworks**: `AppKit`, POSIX `fts(3)`, `sys/resource.h` (`setiopolicy_np`), system `libsqlite3`
- **External Dependencies**: None (0 third-party packages)
- **CI & Verification**: GitHub Actions macOS build (`clang -Wall -Wextra`), isolated dummy-data tests (`tests/run_tests.sh`), static privacy audit (`scripts/security_audit.sh`), and full-history Gitleaks secret scanning.

---

## Roadmap

Planned features for v0.2+ (not yet implemented in v0.1.0):
- Local SQLite storage snapshots & time-series **Diff** (pinpoint which folders grew since your last scan)
- Declarative, community-extensible **AI dev & video editor cache classification** (read-only safety taxonomy)
- APFS clone / hardlink / purgeable space reconciliation
- Apple Developer ID notarized releases & Homebrew distribution

See [ROADMAP.md](./ROADMAP.md) for full details.

---

## Known Limitations

- **macOS only** (relies on `setiopolicy_np`, `SF_DATALESS`, AppKit, and Finder AppleEvents).
- **Google Workspace pointers** (`.gdoc`, `.gsheet`, `.gslides`, etc.) have no local byte size and are counted as `unknown`.
- **Zero-byte dataless stubs** from some File Providers are counted as `unknown` rather than `0 B`.
- **Finder selection cap**: Up to 300 selected items in Finder are measured at once to keep UI responsive.
- **iCloud Drive root auto-scan** is disabled by design to avoid heavy background traversal; select specific folders instead.
- **Local client DB format**: Google Drive quota reading relies on the local `DriveFS` SQLite layout and gracefully hides quota if the schema changes.

---

## Contributing & License

- Pull requests, bug reports, and ideas are welcome! Please read [CONTRIBUTING.md](./CONTRIBUTING.md) and [CODE_OF_CONDUCT.md](./CODE_OF_CONDUCT.md).
- Released under the [MIT License](./LICENSE).
