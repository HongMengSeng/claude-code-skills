import json
import re
import sys
import os
from datetime import datetime
from pathlib import Path

data = json.load(sys.stdin)

tool_name = data.get("tool_name", "")
tool_input = data.get("tool_input", {}) or {}

cwd = Path(data.get("cwd", ".")).resolve()

# ── 日志 ──────────────────────────────────────────
log_dir = cwd / ".claude" / "logs"
log_dir.mkdir(parents=True, exist_ok=True)
log_file = log_dir / "audit.log"


def log_action(result: str, reason: str = ""):
    ts = datetime.now().strftime("%Y-%m-%d %H:%M:%S")
    with open(log_file, "a", encoding="utf-8") as f:
        f.write(f"[{ts}] [{result}] tool={tool_name} | {reason}\n")


def block(reason: str):
    print(f"⛔ 自动审查已拦截：{reason}", file=sys.stderr)
    log_action("BLOCKED", reason)
    sys.exit(2)


def warn(reason: str):
    print(f"⚠️  审查警告：{reason}", file=sys.stderr)
    log_action("WARN", reason)


def norm_path(p: str) -> Path:
    try:
        path = Path(p)
        if not path.is_absolute():
            path = cwd / path
        return path.resolve()
    except Exception:
        return Path(p)


# ── 1. Bash 命令审查 ─────────────────────────────
if tool_name == "Bash":
    cmd = tool_input.get("command", "")

    # 危险命令模式
    dangerous_patterns = [
        # 系统级破坏
        r"\brm\s+-rf\s+(/|~|\$HOME|[A-Za-z]:\\)",
        r"\bdel\s+/[sfq]+\s+[A-Za-z]:\\",
        r"\brmdir\s+/[sfq]+\s+[A-Za-z]:\\",
        r"\bformat\s+[A-Za-z]:",
        r"\bdiskpart\b",
        r"\bmkfs\b",
        r"\bdd\s+if=",
        r"\bshutdown\b.*/s",
        r"\bchmod\s+-R\s+777\b",
        r"\bchown\s+-R\b",
        r"\bsudo\s+rm\b",
        # 远程执行
        r"\bcurl\b.*[\|]\s*(bash|sh|powershell|pwsh|zsh)",
        r"\bwget\b.*[\|]\s*(bash|sh|powershell|pwsh|zsh)",
        r"\bInvoke-Expression\b",
        r"\biex\b",
        r"\bpowershell\b.*-EncodedCommand",
        # Git 破坏
        r"\bgit\s+push\s+--force\b",
        r"\bgit\s+reset\s+--hard\b",
        r"\bgit\s+clean\s+-fdx\b",
        r"\bgit\s+checkout\s+\.\b",
        # MySQL 高危
        r"\bDROP\s+(DATABASE|TABLE|INDEX|VIEW|PROCEDURE|FUNCTION)\b",
        r"\bTRUNCATE\s+TABLE\b",
        r"\bDELETE\s+FROM\b.*\bWHERE\b",
        r"\bUPDATE\b.*\bSET\b(?!.*\bWHERE\b)",
    ]

    for pattern in dangerous_patterns:
        if re.search(pattern, cmd, re.IGNORECASE):
            block(f"命令命中危险规则: {cmd[:120]}")

    # 敏感关键词
    sensitive_keywords = [
        ".env", "id_rsa", "id_ed25519", "secret", "token", "password",
        "api_key", "apikey", "app_secret", "connectionstrings",
    ]

    for kw in sensitive_keywords:
        if kw.lower() in cmd.lower():
            warn(f"命令涉及敏感关键词「{kw}」: {cmd[:100]}")
            # 对于直接读取/显示敏感文件则拦截
            if re.search(rf"(cat|type|get-content|print|echo)\s+.*{re.escape(kw)}", cmd, re.IGNORECASE):
                block(f"禁止读取敏感文件（含{kw}）: {cmd[:100]}")

    log_action("PASS", cmd[:100])

# ── 2. 文件写入 / 编辑审查 ─────────────────────
if tool_name in ["Write", "Edit", "MultiEdit", "NotebookEdit"]:
    file_path = (
        tool_input.get("file_path")
        or tool_input.get("path")
        or tool_input.get("filename")
        or ""
    )

    if file_path:
        p = norm_path(file_path)

        protected_dir_parts = {
            ".git", ".vscode", ".idea", ".claude/hooks",
            "node_modules", "bin", "obj", "__pycache__",
        }

        if any(part in p.parts for part in protected_dir_parts):
            block(f"禁止直接修改受保护目录: {p}")

        protected_files = {
            ".env", ".env.local", ".env.production",
            ".env.development", ".env.example",
            "appsettings.Production.json",
            "package-lock.json", "pnpm-lock.yaml", "yarn.lock",
        }

        if p.name in protected_files:
            block(f"禁止自动修改敏感/锁定文件: {p}")

        # 禁止写自身（防止绕过审查）
        if p.name == "safety_audit.py" and ".claude/hooks" in str(p):
            block("禁止自动修改审查脚本自身")

    log_action("PASS", f"write/edit: {file_path}")

# ── 3. 读取审查（可选） ─────────────────────────
if tool_name == "Read":
    file_path = tool_input.get("file_path", "")
    if file_path:
        p = norm_path(file_path)
        # 对敏感文件读取仅警告，不拦截（用户可能需要查看）
        sensitive_configs = {".env", ".env.local", ".env.production", "appsettings.Production.json"}
        if p.name in sensitive_configs:
            warn(f"读取敏感配置文件: {p}")

# 默认放行
sys.exit(0)
