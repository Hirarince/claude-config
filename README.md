# claude-config

Claude Code のユーザー設定（`~/.claude/`）を管理するリポジトリ。
どの環境でも同じ設定を使えるようにする。

## 構成

| パス | 配置先 | 内容 |
|---|---|---|
| `settings.json` | `~/.claude/settings.json` | ユーザー設定 |
| `statusline.sh` | `~/.claude/statusline.sh` | ステータスライン（要 `jq`, `git`） |
| `agents/` | `~/.claude/agents/` | 自作サブエージェント |
| `commands/` | `~/.claude/commands/` | 自作スラッシュコマンド |
| `hooks/` | `~/.claude/hooks/` | フック用スクリプト |
| `skills/` | `~/.claude/skills/` | 自作 skill |
| `scripts/` | — | セットアップ用スクリプト |

## 管理しないもの

- `~/.claude/.credentials.json`（認証情報）
- `~/.claude.json`（アカウント情報・プロジェクト状態を含む）
- 履歴・キャッシュ類（`history.jsonl`, `projects/`, `cache/` など）

## セットアップ

（未作成）
