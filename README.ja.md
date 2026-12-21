<p align="center">
  <img src="./docs/assets/app-icon.png" width="96" alt="Cloud Disk Analyzer アイコン" />
</p>

<h1 align="center">Cloud Disk Analyzer（日本語 README）</h1>

<p align="center">
  <strong>ローカルストレージだけでなく、クラウド上の未ダウンロードファイルもダウンロードせずに容量確認・分析できる、プライバシー重視の macOS 向けツールです。</strong>
</p>

<p align="center">
  <a href="./README.md">English README</a> ·
  <a href="./ROADMAP.md">ロードマップ</a> ·
  <a href="./PRIVACY.md">プライバシー方針</a> ·
  <a href="./SECURITY.md">セキュリティ方針</a> ·
  <a href="./LICENSE">MIT License</a>
</p>

---

## 操作デモ（架空のダミーデータ）

![Cloud Disk Analyzer デモ](./docs/assets/demo.gif)

*画面内のファイル名・フォルダ名・容量はすべて架空のサンプルデータです。*

---

## 解決できる問題

macOS で **iCloud Drive・Google Drive・Dropbox・OneDrive** を使いながら、大量の動画素材や AI 開発環境を扱っていると、次の問題に直面します：

1. **クラウド上にしかないフォルダの容量が分からない**（調べようとすると誤って大容量ダウンロードが始まってしまう）。
2. **一般的な容量分析ツールでは「クラウド上の論理容量」と「この Mac に実在する占有容量」が混ざる**。
3. **外部通信やテレメトリー、誤削除リスク** が不安で、大事な同期フォルダに使いにくい。

Cloud Disk Analyzer は、**外部通信ゼロ・ダウンロードゼロ・完全読み取り専用** で、Finder 操作のまま容量の全体像を即座に可視化します。

![クラウド容量とローカル容量の比較](./docs/assets/comparison-cloud-vs-local.png)

---

## 既存の容量分析ツールとの違い

| 観点 | 従来の容量分析ツール | Cloud Disk Analyzer |
| --- | --- | --- |
| **未ダウンロードファイルの容量** | `0 B` 扱い、または意図せずダウンロードが発生 | **0 B ダウンロードのまま** 論理サイズ（`st_size`）を表示 |
| **Apple TN3150 非ダウンロード保証** | 未対応のものが多い | `IOPOL_MATERIALIZE_DATALESS_FILES_OFF` + `SF_DATALESS` フォルダ `FTS_SKIP` + `EDEADLK` 分類 |
| **論理容量と実使用量の区別** | 1つの数値に混在しやすい | **クラウド容量（`st_size`）** と **ローカル実使用量（`st_blocks * 512`）** を常に分離 |
| **Finder 連携** | 別ウィンドウで毎回スキャン | Finder ウィンドウ直下の軽量フローティングバー＋CLI（`--print`） |
| **外部通信・テレメトリー** | ツールによりあり | **完全オフライン・テレメトリーゼロ・読み取り専用** |
| **依存ライブラリ** | 大きなランタイム・多数の依存 | **外部依存ゼロ**（Objective-C + AppKit + OS標準 `libsqlite3` のみ） |

![機能紹介](./docs/assets/feature-overview.png)

---

## スクリーンショット

![Finder フローティングバーのスクリーンショット](./docs/assets/screenshot-finder-bar.png)

---

## 対応 OS・クラウドサービス

### 対応 OS・アーキテクチャ
- **macOS 13 (Ventura) 以降**
- **Apple Silicon (`arm64`)・Intel Mac (`x86_64`) 両対応**（`./scripts/build.sh --universal` で Universal Binary を生成可能）
- ソースビルドには Xcode Command Line Tools（`clang`）が必要

### クラウドサービス対応状況

| サービス | 未ダウンロード容量の取得 | ローカル実使用量 | 契約容量（ローカル読取専用） | 対応状況 |
| --- | --- | --- | --- | --- |
| **ローカルストレージ (APFS / HFS+)** | 対象外 | 対応 | ボリューム空き容量 | 対応済み |
| **iCloud Drive** (`~/Library/Mobile Documents/`) | 対応（`SF_DATALESS` + `st_size`） | 対応 | 未実装 | 対応済み（フォルダ・選択単位） |
| **Google Drive for desktop** (`~/Library/CloudStorage/GoogleDrive-*`) | 対応（通常ファイル） | 対応 | 対応（ローカル `metadata_sqlite_db` を読取専用で参照） | 対応済み（Google Docs 等は不明として計上） |
| **Dropbox (File Provider)** (`~/Library/CloudStorage/Dropbox*`) | 対応 | 対応 | ローカル `~/.dropbox/info.json` からプラン容量を表示（Basic/Plus/Pro） | 対応済み |
| **OneDrive (File Provider)** (`~/Library/CloudStorage/OneDrive*`) | 対応（File Provider メタデータ経由） | 対応 | 未実装 | 一部対応（容量計測のみ） |
| **Box / Nextcloud / S3 / その他クラウド API** | 未実装 | ローカル分のみ | 未実装 | 未対応 |

> 上記に記載のないクラウドサービスは未対応です。クラウド API 連携は現在未実装であり、すべて端末内のファイルシステムメタデータとローカル DB（読取専用）のみを参照します。

---

## インストール・アンインストール方法

### 方法 1：ソースからビルド（推奨・Gatekeeper 警告なし）

ご自身の Mac でビルドするため、セキュリティ機能を緩める必要なく安全に起動できます：

```bash
xcode-select --install   # clang 未導入の場合
git clone https://github.com/ryukishirushi-ship-it/cloud-disk-analyzer.git
cd cloud-disk-analyzer
./scripts/build.sh --install
```

Universal Binary（Apple Silicon + Intel 両対応）をビルドする場合：

```bash
./scripts/build.sh --universal
```

### 方法 2：GitHub Releases からのダウンロード
- 公開済みリリースの `CloudDiskAnalyzer-v0.1.0-macos-universal.zip` と `SHA256SUMS.txt` を取得し、チェックサムを検証してください：
  ```bash
  shasum -a 256 -c SHA256SUMS.txt
  ```
- **Gatekeeper に関する注意**: v0.1.0 の配布アーカイブはアドホック署名（Apple 公証未取得）です。macOS のセキュリティ機能を無効化する手順は推奨していないため、警告が出る場合は **方法 1（ソースからビルド）** をご利用ください。

### アンインストール

```bash
./scripts/build.sh --uninstall
```

---

## 基本的な使用方法

### Finder 連動（GUI）
1. `Cloud Disk Analyzer.app` を起動します（`open "$HOME/Applications/Cloud Disk Analyzer.app"`）。
2. 初回のみ macOS の「オートメーション（Finder 制御）」許可が求められるため許可します。
3. Finder でファイルやフォルダを選択すると、ウィンドウの下にクラウド容量とローカル占有容量が表示されます。
4. メニューバーにも表示したい場合：
   ```bash
   defaults write org.clouddiskanalyzer.app showMenuBar -bool YES
   ```
5. メニューバー非表示時に終了したい場合は、アプリをもう一度開きます。

### ターミナル（CLI）

```bash
# タブ区切り出力（架空のパス例）
./build/CloudDiskAnalyzer --print /tmp/demo-workspace/project-alpha

# 単発サマリー出力
./build/cloud-size --print /tmp/demo-workspace/project-alpha
```

---

## プライバシー・セキュリティ方針

- **外部通信ゼロ**: ネットワーク処理コードを一切含みません（`otool -L` でも通信系フレームワーク未リンクを自動検証）。
- **フェイルクローズの非ダウンロード保証**: 起動時に `IOPOL_MATERIALIZE_DATALESS_FILES_OFF` を設定し、失敗した場合はファイルを一切読まず終了します。
- **シンボリックリンク非追従**: `FTS_PHYSICAL | FTS_NOCHDIR` により対象外のディレクトリへ脱出しません。
- **`SF_DATALESS` フォルダ不進入**: 未ダウンロードフォルダは `FTS_SKIP` で進入せず、`EDEADLK` も未ダウンロードとして分類します。
- **完全読み取り専用**: ファイルの削除・移動・改変は一切行いません。ローカル DB も `SQLITE_OPEN_READONLY` で参照します。
- **推測しない表示**: 容量が取得できない項目（`.gdoc` 等・0B スタブ・権限不足フォルダ）は `unknown`（不明）として明示します。

詳細は [PRIVACY.md](./PRIVACY.md)・[SECURITY.md](./SECURITY.md) をご覧ください。

---

## 技術構成

- **言語**: Objective-C（`src/CloudDiskAnalyzer.m`, `src/cloud-size.m`）
- **使用フレームワーク**: `AppKit`, POSIX `fts(3)`, `setiopolicy_np`, OS標準 `libsqlite3`
- **外部依存**: なし（0 件）
- **CI・品質保証**: GitHub Actions による macOS ビルド（`clang -Wall -Wextra`）・隔離テスト（`tests/run_tests.sh`）・静的プライバシー監査（`scripts/security_audit.sh`）・Gitleaks 全履歴スキャン

---

## ロードマップ（v0.2 以降・未実装）

- ローカル SQLite によるスナップショット保存＆時系列 **Diff**（前回から増えたフォルダを特定）
- 外部開発者もルールを追加できる宣言型 **AI開発・動画編集キャッシュ分類**（読み取り専用・9分類安全判定）
- APFS クローン・ハードリンク・Purgeable Space の整合性表示
- Apple Developer ID 署名・公証および Homebrew 配布対応

詳細は [ROADMAP.md](./ROADMAP.md) を参照してください。

---

## 既知の制限事項

- **macOS 専用**（macOS 固有 API に依存するため Windows / Linux は未対応）
- **Google Workspace 形式ファイル**（`.gdoc`, `.gsheet`, `.gslides` 等）はローカルに実バイト数を持たないため `unknown` 計上
- **0 バイトの未ダウンロードスタブ** は `0 B` と誤認せず `unknown` として計上
- **Finder 同時選択上限**: 応答性維持のため最大 300 項目までを計測
- **iCloud Drive 全体の自動計測** は負荷回避のため無効（フォルダ単位で選択して計測）
- **ローカル DB スキーマ依存**: Google Drive 側の仕様変更で契約容量が取得できなくなった場合は自動で非表示になります

---

## コントリビュート・ライセンス

- バグ報告や改善提案は歓迎します。[CONTRIBUTING.md](./CONTRIBUTING.md) と [CODE_OF_CONDUCT.md](./CODE_OF_CONDUCT.md) をご確認ください。
- ライセンスは [MIT License](./LICENSE) です。
