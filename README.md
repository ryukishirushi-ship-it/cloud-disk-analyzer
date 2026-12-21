# Cloud Disk Analyzer

[日本語版 README はこちら (README.ja.md)](./README.ja.md)

**A local-first, privacy-focused macOS storage analyzer that inspects both local disk usage and undownloaded cloud-only files—without triggering downloads.**

Cloud Disk Analyzer shows the logical cloud size and the actual local disk usage of files and folders selected in macOS Finder (or via CLI), while preventing macOS from materializing (downloading) cloud-only (`dataless`) files.

---

## Features

- **Zero-download inspection**: Uses `setiopolicy_np(IOPOL_TYPE_VFS_MATERIALIZE_DATALESS_FILES, IOPOL_SCOPE_PROCESS, IOPOL_MATERIALIZE_DATALESS_FILES_OFF)` so macOS never downloads cloud-only placeholders during measurement.
- **Logical vs. physical size**: Separates logical file size (`st_size`, total cloud size) from actual local disk blocks (`st_blocks * 512`, space consumed on your Mac).
- **Finder floating bar & optional menu bar**: Displays size info directly below the active Finder window for selected items or the current folder.
- **Standalone CLI mode**: Inspect paths from Terminal (`--print`) with machine-readable tab-separated output.
- **100% local & offline**: Zero network requests, zero telemetry, zero external dependencies (uses only macOS system frameworks and system `libsqlite3`).
- **Honest unknown reporting**: When a file's size cannot be determined (e.g., Google Docs pointers like `.gdoc`/`.gsheet`, zero-byte dataless stubs, or unreadable paths), it is explicitly reported as unavailable/unknown—never guessed.

---

## Demo Output (Synthetic Example)

All paths and sizes below are synthetic sample data:

```text
$ ./build/CloudDiskAnalyzer --print /tmp/demo-workspace/project-alpha
/tmp/demo-workspace/project-alpha	cloud=4.2 GB	local=1.1 GB	files=128	cloudOnly=84	unknown=2
```

Finder bar display example (synthetic):

```text
project-alpha   Cloud 4.2 GB / Local 1.1 GB (2 unknown)        Google Drive Total 120 GB / Local 18 GB
```

---

## Supported OS & Cloud Services

### Operating System
- **macOS 13 (Ventura) or later** (Apple Silicon and Intel)
- Requires Xcode Command Line Tools (`clang`) to build from source

### Cloud Storage Support Status

| Service | Undownloaded File Size | Local Disk Usage | Account Quota (Local Read-Only) | Status |
| --- | --- | --- | --- | --- |
| **Local Storage (APFS / HFS+)** | N/A | Supported | Volume free space | Supported |
| **iCloud Drive** (`~/Library/Mobile Documents/`) | Supported (via `SF_DATALESS` + `st_size`) | Supported | Not implemented | Supported (folder/selection level) |
| **Google Drive for desktop** (`~/Library/CloudStorage/GoogleDrive-*`) | Supported (regular files) | Supported | Supported (reads local `metadata_sqlite_db` read-only) | Supported (Google Docs/Sheets/Slides reported as unknown) |
| **Dropbox (File Provider)** (`~/Library/CloudStorage/Dropbox*`) | Supported | Supported | Plan capacity inferred from local `~/.dropbox/info.json` (Basic/Plus/Pro) | Supported |
| **OneDrive (File Provider)** (`~/Library/CloudStorage/OneDrive*`) | Supported (via File Provider metadata) | Supported | Not implemented | Partial (size inspection only) |
| **Box / Nextcloud / S3 / Other cloud APIs** | Not implemented | Local files only | Not implemented | Not supported |

> Note: Cloud services that are not listed as supported above are **not** supported. Cloud API integration is not currently implemented; all inspection is performed strictly via local filesystem metadata and local desktop client databases.

---

## Installation (Build from Source)

1. Install Xcode Command Line Tools if you do not have `clang`:
   ```bash
   xcode-select --install
   ```
2. Clone the repository and build:
   ```bash
   git clone https://github.com/ryukishirushi-ship-it/cloud-disk-analyzer.git
   cd cloud-disk-analyzer
   ./scripts/build.sh
   ```
3. (Optional) Install `Cloud Disk Analyzer.app` to `~/Applications`:
   ```bash
   ./scripts/build.sh --install
   ```
4. Launch the app:
   ```bash
   open "build/Cloud Disk Analyzer.app"
   ```
   - On first launch, macOS will ask for **Automation permission** so Cloud Disk Analyzer can read the active Finder window position and selection.
   - To quit the app when the menu bar icon is hidden, open the app bundle a second time.
   - To show the menu bar icon:
     ```bash
     defaults write org.clouddiskanalyzer.app showMenuBar -bool YES
     ```

### CLI Usage

```bash
# Measure one or more paths (tab-separated output)
./build/CloudDiskAnalyzer --print /path/to/folder

# Standalone single-shot CLI summary
./build/cloud-size --print /path/to/folder
```

---

## Security & Privacy Design

- **Local-first**: All analysis runs locally on your Mac. No filenames, paths, or sizes are ever sent over the network.
- **No network connections**: The binary makes zero HTTP/HTTPS or socket connections.
- **Read-only access**: Never deletes, moves, or modifies user files. Reads local SQLite metadata strictly with `SQLITE_OPEN_READONLY`.
- **No symlink traversal**: Uses `FTS_PHYSICAL | FTS_NOCHDIR` so symbolic links pointing outside the target directory are never followed.
- **Dataless protection**: Process-wide `IOPOL_MATERIALIZE_DATALESS_FILES_OFF` prevents accidental cloud downloads. If the OS refuses to set this policy, the process exits immediately without reading files.

See [PRIVACY.md](./PRIVACY.md) and [SECURITY.md](./SECURITY.md) for full details.

---

## Known Limitations

- **macOS only**: Relies on macOS-specific APIs (`setiopolicy_np`, `SF_DATALESS`, AppKit, AppleEvents for Finder). Windows and Linux are not supported.
- **Google Workspace native files** (`.gdoc`, `.gsheet`, `.gslides`, etc.) are server-side documents with no meaningful local byte size; they are counted as `unknown`.
- **Zero-byte dataless stubs**: Some File Provider providers report `st_size == 0` for certain undownloaded items; these are counted as `unknown` rather than `0 B`.
- **Finder selection cap**: Up to 300 selected items in Finder are inspected at once to keep UI responsiveness smooth.
- **iCloud Drive root scan**: Scanning the entire `~/Library/Mobile Documents/` root automatically is disabled by design to avoid heavy background traversal; select specific folders instead.
- **Local client DB schema changes**: Google Drive quota reading depends on the local `DriveFS` SQLite format and may gracefully stop showing quota if Google changes its internal schema.
- **Ad-hoc code signing**: Local builds are ad-hoc signed; macOS Gatekeeper may require building locally or allowing execution in System Settings.

---

## Contributing & License

- Contributions are welcome! Please read [CONTRIBUTING.md](./CONTRIBUTING.md) before submitting a pull request.
- Licensed under the [MIT License](./LICENSE).
