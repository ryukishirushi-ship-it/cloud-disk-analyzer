# Security Policy / セキュリティポリシー

## Supported Versions / サポート対象バージョン

| Version | Supported |
| --- | --- |
| 0.1.x | Yes |

## Security Architecture / セキュリティ設計方針

1. **Zero Network Footprint**: The application contains no networking code and does not open outbound connections.
2. **Kernel-Enforced Dataless Protection**: `setiopolicy_np(IOPOL_TYPE_VFS_MATERIALIZE_DATALESS_FILES, IOPOL_SCOPE_PROCESS, IOPOL_MATERIALIZE_DATALESS_FILES_OFF)` is called at startup; if it fails, the tool aborts before touching any filesystem path.
3. **No Symlink Traversal**: Directory walks use `FTS_PHYSICAL | FTS_NOCHDIR` to prevent symlink escape or infinite directory loops.
4. **Read-Only Local DB Access**: Local SQLite reads use `SQLITE_OPEN_READONLY` with a short busy timeout and bounded protobuf parsing (`i + v > n` bounds checks).
5. **Minimal Permissions**: Only macOS Automation permission for Finder is requested for the GUI mode. CLI mode requires no Automation permission.
6. **Zero Third-Party Dependencies**: Built exclusively against macOS system frameworks (`AppKit`) and system `libsqlite3`, minimizing supply-chain attack surface.

## Reporting a Vulnerability / 脆弱性の報告方法

### English
If you discover a security vulnerability, **please do not open a public GitHub issue**.

Instead, please report it privately using **GitHub Security Advisories** ("Report a vulnerability" under the repository's **Security** tab).

Please include:
- A description of the vulnerability and its potential impact
- Steps to reproduce (using synthetic/dummy paths only—never include personal data)
- Your macOS version and build commit hash

We aim to acknowledge reports within 7 days and provide a fix or mitigation plan as quickly as possible.

### 日本語
セキュリティ上の脆弱性を発見した場合は、**公開の GitHub Issue には投稿しないでください**。

リポジトリの **Security** タブにある **GitHub Security Advisories（「Report a vulnerability」）** から非公開でご報告ください。

報告時は以下の情報を含めてください（個人情報や実際のファイルパスは含めず、ダミーパスでご記載ください）：
- 脆弱性の内容と想定される影響
- 再現手順
- macOS のバージョンとビルド時のコミットハッシュ

通常 7 日以内に受領確認を行い、修正方針をご連絡します。
