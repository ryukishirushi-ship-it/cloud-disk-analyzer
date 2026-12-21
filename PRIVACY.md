# Privacy Policy / プライバシー方針

## English

Cloud Disk Analyzer is designed from the ground up as a **local-first, zero-telemetry** utility.

### What We Do NOT Do
- **No network transmission**: Cloud Disk Analyzer does not send filenames, folder paths, file sizes, account identifiers, or any usage metrics to any external server.
- **No file content reading**: The analyzer inspects filesystem metadata (`stat` / `fts`) only. It never opens or reads the contents of your personal files.
- **No accidental cloud downloads**: Process-wide `IOPOL_MATERIALIZE_DATALESS_FILES_OFF` is enforced before any filesystem traversal begins.
- **No telemetry, analytics, or ads**: There are no tracking SDKs, crash-reporting beacons, or third-party analytics libraries.
- **No file modification**: The tool never deletes, moves, renames, or modifies your files.

### Local Data Accessed (Read-Only)
- **Finder selection & window bounds** (via macOS Automation / AppleEvents): Used solely in memory to know which folder/files to measure and where to position the floating bar.
- **Filesystem metadata** (`st_size`, `st_blocks`, `st_flags`): Used solely in memory to calculate logical and physical sizes.
- **Optional local client metadata**:
  - `~/Library/Application Support/Google/DriveFS/*/metadata_sqlite_db` (opened strictly with `SQLITE_OPEN_READONLY`) to display Google Drive quota without network requests.
  - `~/.dropbox/info.json` (read-only) to infer Dropbox plan capacity without network requests.
- None of this data is persisted to disk by Cloud Disk Analyzer, written to log files, or transmitted externally.

### Future Cloud API Integrations (If Ever Added)
If an optional cloud API feature is introduced in a future version:
- It will be **opt-in** with explicit user consent.
- It will use official vendor APIs and standard OAuth flows.
- Credentials will be stored exclusively in **macOS Keychain**—never in plaintext files.

---

## 日本語

Cloud Disk Analyzer は、**ローカルファースト・テレメトリーゼロ** を基本設計としています。

### 行わないこと
- **外部送信なし**: ファイル名、フォルダ構成、容量、アカウント情報、利用状況などを外部サーバーへ一切送信しません。
- **ファイル内容の無断読み取りなし**: ファイルシステムのメタデータ（`stat` / `fts`）のみを参照し、個人ファイルの中身を開いて読み取ることはありません。
- **未ダウンロードファイルの意図しないダウンロードなし**: 走査開始前にプロセス全体で `IOPOL_MATERIALIZE_DATALESS_FILES_OFF` を強制し、失敗した場合は即座に終了します。
- **テレメトリー・広告なし**: トラッキング SDK や解析ライブラリは一切含みません。
- **ファイルの無断変更・削除なし**: ユーザーのファイルを削除・移動・改変することはありません。

### 端末内で参照する情報（読み取り専用）
- **Finder の選択項目とウィンドウ位置**（macOS オートメーション経由）: 計測対象の特定とバーの表示位置計算のためだけにメモリ上で使用します。
- **ファイルシステムメタデータ**（`st_size`, `st_blocks`, `st_flags`）: 論理容量と実使用量の計算のためだけにメモリ上で使用します。
- **ローカルのクラウドクライアント情報（任意・読み取り専用）**:
  - `~/Library/Application Support/Google/DriveFS/*/metadata_sqlite_db`（`SQLITE_OPEN_READONLY` で参照）
  - `~/.dropbox/info.json`（読み取り専用）
- これらの情報をアプリ側でログファイルやデータベースへ保存したり、外部へ送信したりすることはありません。

### 将来クラウド API 連携を追加する場合の方針
将来的にクラウド API 連携を追加する場合は、利用者の明示的な許可を前提とし、公式 API・安全な認証方式・macOS Keychain による認証情報管理（平文保存禁止）を徹底します。
