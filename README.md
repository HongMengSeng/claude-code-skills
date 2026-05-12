# Claude Code Skills

一组用于 [Claude Code](https://claude.ai/code) 的自动化技能（Skills），提升开发效率与安全性。

## 技能列表

| 技能 | 说明 |
|------|------|
| [auto-review](./.claude/skills/auto-review/SKILL.md) | 自动审查执行计划、危险命令、文件修改范围 |
| [api-test](./.claude/skills/api-test/SKILL.md) | 自动化测试后端 API 的所有接口 |
| [reviewing-code-structure](./.claude/skills/reviewing-code-structure/SKILL.md) | 审查项目或特定功能的代码结构，输出结构概览、问题和优化方案 |

---

## auto-review — 自动审查

在 `--dangerously-skip-permissions` 模式下提供安全兜底，自动拦截危险操作。

### 安装

将以下文件放入项目的 `.claude/` 目录：

| 文件 | 用途 |
|------|------|
| `.claude/hooks/safety_audit.py` | 审查脚本 |
| `.claude/skills/auto-review/SKILL.md` | Skill 定义 |

### Hook 配置

在 `.claude/settings.json` 中添加：

```json
{
  "hooks": {
    "PreToolUse": [
      {
        "matcher": "Bash|Write|Edit|MultiEdit|NotebookEdit|Read",
        "hooks": [
          {
            "type": "command",
            "command": "python .claude/hooks/safety_audit.py",
            "timeout": 10000
          }
        ]
      }
    ]
  }
}
```

### 使用

```bash
# 建议配合 --dangerously-skip-permissions 使用
claude --dangerously-skip-permissions

# 或在 acceptEdits 模式下使用
claude --permission-mode acceptEdits
```

### 防护范围

- 阻止系统级破坏命令（`rm -rf /`、`format`、`diskpart` 等）
- 阻止危险 Git 操作（`git push --force`、`git reset --hard`）
- 阻止数据库破坏（`DROP TABLE`、无 WHERE 的 `DELETE`）
- 保护敏感文件（`.env`、密钥文件、锁文件）
- 保护审查脚本自身不被篡改
- 自动记录所有审查日志到 `.claude/logs/audit.log`

---

## api-test — API 自动化测试

对后端 API 执行集成测试，覆盖所有公共接口的响应结构和状态码。

### 安装

将 `.claude/skills/api-test/` 目录放入项目的 `.claude/skills/` 中，在 Claude Code 中调用 `/api-test` 即可。

### 使用

```bash
# 完整测试（编译 + 启动服务器 + 测试 + 清理）
./api-test.ps1

# 仅测试（跳过编译和启动，服务器已在运行）
./api-test.ps1 -SkipBuild -SkipServer
```

### 测试范围（示例）

16+ 个 API 端点，包括商品、认购、点餐、活动等模块，验证 HTTP 状态码、JSON 响应结构、字段类型。

---

## reviewing-code-structure — 项目/功能结构审查

审查项目整体架构或特定功能的代码结构，输出结构概览、发现问题和优化方案。**只做审查，不写代码。**

### 安装

将 `.claude/skills/reviewing-code-structure/` 目录放入项目的 `.claude/skills/` 中即可。

### 使用

在 Claude Code 中描述你要审查的功能或项目，Skill 会自动触发。

### 审查范围

- **项目整体架构** — 目录结构、分层方式、模块依赖
- **特定功能模块** — 搜索功能名定位相关文件，深入分析
- **支持指定路径** — 可审查任意路径下的项目

### 输出内容

- **结构概览** — 文件树 + 核心文件职责
- **架构分析** — 模式识别、依赖关系、数据流向
- **发现问题** — 位置、描述、影响
- **优化方案** — 每个问题的具体解决建议
- **风险预警** — 技术债务、维护难点

---

## 许可证

MIT
