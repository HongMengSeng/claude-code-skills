---
description: 自动审查执行计划、危险命令、文件修改范围。适合在跳过权限模式下先审查再执行。
---

# 自动审查规则

在执行任何代码修改、终端命令、文件删除、数据库变更之前，必须先输出：

1. **修改范围** — 准备修改哪些文件
2. **执行命令** — 准备执行哪些命令
3. **风险检查** — 是否涉及删除、覆盖、数据库、密钥、环境变量
4. **风险等级** — 低 / 中 / 高
5. **替代方案** — 如果风险为中或高，必须先给出替代方案

## 禁止主动执行的操作

### 文件系统
- 删除项目根目录外的文件
- 修改 `.env`、`.env.*`、`appsettings.Production.json`
- 修改 `.git` 目录下的任何内容
- 修改 `.vscode`、`.idea` 目录
- 修改 `node_modules`、`bin`、`obj`、`__pycache__`
- 修改 `package-lock.json`、`pnpm-lock.yaml`、`yarn.lock`
- 修改审查脚本自身 (`.claude/hooks/safety_audit.py`)

### 终端命令
- `rm -rf /`、`rm -rf ~`、`del /s /q C:\`
- `format`、`diskpart`、`mkfs`、`dd if=`
- `chmod -R 777`、`chown -R`
- `curl | bash`、`wget | bash`（在线下载执行）
- `powershell -EncodedCommand`
- `git push --force`、`git reset --hard`、`git clean -fdx`
- 读取/显示 `.env`、密钥文件、token、password

### 数据库
- `DROP DATABASE`、`DROP TABLE`
- `TRUNCATE TABLE`
- 无 `WHERE` 条件的 `DELETE` 或 `UPDATE`

### Git 操作
- 所有强制推送和硬重置必须先显示 `git status` 和 `git diff`

## 风险等级定义

| 等级 | 说明 | 处理方式 |
|------|------|----------|
| 低 | 查看文件、运行测试、格式化代码 | 自动放行 |
| 中 | 修改业务代码、安装依赖 | 输出变更清单后执行 |
| 高 | 删除文件、修改配置、数据库操作、Git 重置 | 必须拦截并要求确认 |

## 使用方式

```bash
# 危险模式下自动启用审查（推荐）
claude --dangerously-skip-permissions

# 或使用 acceptEdits 模式（更稳妥）
claude --permission-mode acceptEdits
```

## 日志

所有审查记录写入 `.claude/logs/audit.log`，可随时回溯。
