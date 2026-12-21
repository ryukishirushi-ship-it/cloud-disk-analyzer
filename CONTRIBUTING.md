# Contributing / コントリビューションガイド

Thank you for your interest in contributing to **Cloud Disk Analyzer**!
**Cloud Disk Analyzer** へのコントリビューションを歓迎します。

---

## English

### Before You Contribute
- **Privacy & Safety First**: Never introduce telemetry, external network calls without explicit opt-in, file modifications, or code that materializes dataless cloud files.
- **No Personal Data**: Never commit personal paths, usernames, email addresses, tokens, real screenshots, or real directory listings. Use synthetic dummy data for all tests and documentation.
- **Honest Behavior**: Do not document unimplemented features as supported. Report unreadable or indeterminate file sizes as unknown/unavailable rather than guessing.

### Development Workflow
1. Fork the repository and create a feature branch from `main`.
2. Build locally:
   ```bash
   ./scripts/build.sh
   ```
3. Run the isolated test suite and pre-release security audit:
   ```bash
   ./tests/run_tests.sh
   ./scripts/security_audit.sh
   ```
4. Ensure `clang -Wall -Wextra` produces zero warnings.
5. Open a Pull Request describing the motivation, changes, and verification steps.

---

## 日本語

### コントリビュート時の原則
- **プライバシーと安全性最優先**: テレメトリー、無断の外部通信、ファイル改変、未ダウンロードファイルの実体化を引き起こす変更は行わないでください。
- **個人情報・機密情報の混入禁止**: 個人のパス、ユーザー名、メールアドレス、トークン、実環境のスクリーンショットや分析結果をコミットしないでください。テストやドキュメントには必ず架空のダミーデータを使用してください。
- **誠実な仕様**: 未実装機能を実装済みとして記載しないでください。容量が取得できない項目は推測せず「不明 / 取得不可」として扱ってください。

### 開発手順
1. リポジトリをフォークし、`main` から作業ブランチを作成します。
2. ローカルでビルドします：
   ```bash
   ./scripts/build.sh
   ```
3. 隔離テストと公開前セキュリティ監査を実行します：
   ```bash
   ./tests/run_tests.sh
   ./scripts/security_audit.sh
   ```
4. `clang -Wall -Wextra` で警告が出ないことを確認します。
5. 変更理由・変更内容・確認結果を明記して Pull Request を作成してください。
