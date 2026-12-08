# Dotfiles

```bash
curl -fsSL https://raw.githubusercontent.com/immanuel-peter/dotfiles/main/setup.sh | bash
```

Replace `bash` with `bash -s -- --profile ml` for model and data tools, or `bash -s -- --profile swe` for browser tools.

Installs and configures:

- **Git:** `user.name` and `user.email` (if unset)
- **Apt (Debian/Ubuntu):** `cloudflared`, `gh`, `bat`, `fd`, `rg`, `micro`, `python3-venv`, `libatomic1`
- **Tools:** `hf`, `rclone`, `nvm` + Node LTS, `agent-browser` + Chrome (Playwright MCP)
- **Agents:** `claude`, `codex`, `opencode`, `grok`, `muse`, `t3` (CLIs, settings, MCPs, instructions)
- **Skills:** `~/.agents/skills` (symlinked to `~/.claude/skills`)
