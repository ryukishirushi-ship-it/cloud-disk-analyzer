# Cloud Disk Analyzer（日本語 README）

[English README is here (README.md)](./README.md)

**クラウド上の未ダウンロードファイルも、実際にダウンロードすることなく容量を確認・分析できる、ローカルファースト＆プライバシー重視の macOS 向けストレージ分析ツールです。**

macOS の Finder で選択したファイル／フォルダ（未選択時は現在開いているフォルダ）について、「クラウド上の論理容量」と「この Mac に実際に入っている物理ディスク使用量」を並べて表示します。

---

## 主な特徴

- **ダウンロードを発生させない計測**: `setiopolicy_np(IOPOL_TYPE_VFS_MATERIALIZE_DATALESS_FILES, IOPOL_SCOPE_PROCESS, IOPOL_MATERIALIZE_DATALESS_FILES_OFF)` をプロセス全体に設定し、未ダウンロード（`dataless`）ファイルが誤ってダウンロードされることをカーネルレベルで防止します。
- **論理容量と実使用量の明確な区別**: 論理ファイルサイズ（`st_size`＝クラウド上の容量）と、実際のディスク消費量（`st_blocks * 512`＝この Mac 上の消費量）を分けて表示します。
- **Finder 連動フローティングバー＆メニューバー**: Finder ウィンドウの下に容量バーを表示します（メニューバー表示も設定で有効化可能）。
- **CLI モード搭載**: ターミナルから `--print` でタブ区切りの集計結果を出力できます。
- **完全ローカル・外部通信ゼロ**: ネットワーク通信・テレメトリー・広告・外部依存ライブラリは一切ありません（macOS 標準フレームワークと標準 `libsqlite3` のみ使用）。
- **取得できない容量は推測しない**: Google ドキュメント系（`.gdoc`/`.gsheet` 等）やサイズ 0 の未ダウンロード項目、アクセス権限がない項目は推測せず、「不明 / 取得不可」として明示します。

---

## 実行例（架空のダミーデータ）

以下はすべて架空のフォルダ構成・数値による出力例です。

```text
$ ./build/CloudDiskAnalyzer --print /tmp/demo-workspace/project-alpha
/tmp/demo-workspace/project-alpha	cloud=4.2 GB	local=1.1 GB	files=128	cloudOnly=84	unknown=2
```

Finder バーの表示例（架空）：

```text
project-alpha　　クラウド 4.2 GB　／　Mac 1.1 GB（不明 2件）　　｜　　Google Drive全体　120 GB　／　Mac 18 GB
```

---

## 対応 OS・クラウドサービス

### 対応 OS
- **macOS 13 (Ventura) 以降**（Apple Silicon / Intel）
- ソースからのビルドには Xcode Command Line Tools（`clang`）が必要です

### クラウドサービス対応状況

| サービス | 未ダウンロード容量の取得 | ローカル実使用量 | 契約容量（ローカル読取専用） | 対応状況 |
| --- | --- | --- | --- | --- |
| **ローカルストレージ (APFS / HFS+)** | 対象外 | 対応 | ボリューム空き容量 | 対応済み |
| **iCloud Drive** (`~/Library/Mobile Documents/`) | 対応（`SF_DATALESS` + `st_size`） | 対応 | 未実装 | 対応済み（フォルダ・選択単位） |
| **Google Drive for desktop** (`~/Library/CloudStorage/GoogleDrive-*`) | 対応（通常ファイル） | 対応 | 対応（ローカル `metadata_sqlite_db` を読取専用で参照） | 対応済み（Google Docs 等は不明として計上） |
| **Dropbox (File Provider)** (`~/Library/CloudStorage/Dropbox*`) | 対応 | 対応 | ローカル `~/.dropbox/info.json` のプラン種別から表示（Basic/Plus/Pro） | 対応済み |
| **OneDrive (File Provider)** (`~/Library/CloudStorage/OneDrive*`) | 対応（File Provider メタデータ経由） | 対応 | 未実装 | 一部対応（容量計測のみ） |
| **Box / Nextcloud / S3 / その他クラウド API** | 未実装 | ローカル分のみ | 未実装 | 未対応 |

> 注意: 上記で「対応済み」としていないクラウドサービスは未対応です。クラウド API 連携は現在実装しておらず、すべて端末内のファイルシステムメタデータおよびローカルのクライアント DB（読み取り専用）のみを参照します。

---

## インストール方法（ソースからビルド）

1. `clang` が未導入の場合は Xcode Command Line Tools をインストールします：
   ```bash
   xcode-select --install
   ```
2. リポジトリをクローンしてビルドします：
   ```bash
   git clone https://github.com/ryukishirushi-ship-it/cloud-disk-analyzer.git
   cd cloud-disk-analyzer
   ./scripts/build.sh
   ```
3. （任意）`~/Applications` にインストールする場合：
   ```bash
   ./scripts/build.sh --install
   ```
4. アプリを起動します：
   ```bash
   open "build/Cloud Disk Analyzer.app"
   ```
   - 初回起動時、Finder の選択項目とウィンドウ位置を取得するため、macOS の「オートメーション」権限の許可が求められます。
   - メニューバー非表示時に終了したい場合は、アプリをもう一度開くと終了します。
   - メニューバーアイコンを表示したい場合：
     ```bash
     defaults write org.clouddiskanalyzer.app showMenuBar -bool YES
     ```

### CLI での使い方

```bash
# パスを指定して計測（タブ区切り出力）
./build/CloudDiskAnalyzer --print /path/to/folder

# 単発サマリー出力（CLI 版）
./build/cloud-size --print /path/to/folder
```

---

## セキュリティ・プライバシー設計方針

- **ローカル完結**: すべての分析は端末内で完結し、ファイル名・フォルダ構成・容量を外部に送信しません。
- **ネットワーク通信なし**: HTTP/HTTPS などの外部通信処理は一切含まれていません。
- **読み取り専用**: ファイルの削除・移動・改変は一切行いません。ローカル SQLite DB も `SQLITE_OPEN_READONLY` で参照します。
- **シンボリックリンク非追従**: `FTS_PHYSICAL | FTS_NOCHDIR` により、対象フォルダ外のファイルへ意図せず辿りません。
- **ダウンロード抑止の強制**: `IOPOL_MATERIALIZE_DATALESS_FILES_OFF` の設定に失敗した場合は、ファイルを一切読まずに即終了します。

詳細は [PRIVACY.md](./PRIVACY.md) および [SECURITY.md](./SECURITY.md) を参照してください。

---

## 既知の制限事項

- **macOS 専用**: macOS 固有 API（`setiopolicy_np`, `SF_DATALESS`, AppKit, AppleEvents）を使用しているため、Windows / Linux には対応していません。
- **Google Workspace 形式ファイル**（`.gdoc`, `.gsheet`, `.gslides` 等）はサーバー上のドキュメントでありローカルに実バイト数を持たないため、`unknown`（不明）として計上します。
- **0 バイトの未ダウンロードスタブ**: 一部の File Provider 項目で `st_size == 0` となる場合、0 B と誤認せず `unknown`（不明）として扱います。
- **Finder 選択上限**: 応答性を保つため、Finder の同時選択は最大 300 項目までを計測します。
- **iCloud Drive 全体の自動計測**: 負荷を抑えるため、`~/Library/Mobile Documents/` 全体の自動集計は行わず、選択したフォルダ単位で計測します。
- **ローカル DB スキーマ変更**: Google Drive の契約容量表示はローカル `DriveFS` SQLite の構造に依存するため、Google 側の仕様変更で取得できなくなる場合があります（その場合は非表示になります）。
- **アドホック署名**: ソースビルド時はアドホック署名となるため、初回実行時に macOS のセキュリティ確認が出る場合があります。

---

## コントリビュート・ライセンス

- 改善提案や Pull Request は歓迎します。事前に [CONTRIBUTING.md](./CONTRIBUTING.md) をご確認ください。
- ライセンスは [MIT License](./LICENSE) です。
