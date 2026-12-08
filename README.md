# Dotfiles

Bootstrap a machine for coding agents.

```bash
curl -fsSL https://raw.githubusercontent.com/immanuel-peter/dotfiles/main/setup.sh | bash
```

Sets git identity (if unset), then runs:

| Script | Purpose |
| --- | --- |
| `deps/install-apt.sh` | Debian/Ubuntu packages (`cloudflared`, `gh`, `bat`, `fd`, `rg`, `micro`, `python3-venv`, `libatomic1`) |
| `deps/install-hf.sh` | Hugging Face CLI (`hf`) |
| `deps/install-rclone.sh` | `rclone` |
| `deps/install-node.sh` | `nvm` + Node LTS |
| `agents/install.sh` | Agent CLIs (`claude`, `codex`, `opencode`, `grok`, `muse`, `t3`) |
| `deps/install-mcp-tools.sh` | `agent-browser` and Chrome for Playwright MCP |
| `agents/configure.sh` | Agent settings, MCP servers, and global instructions (`claude`, `codex`, `opencode`, `cursor`, `t3`) |
| `skills/install.sh` | Skills into `~/.agents/skills` (symlinked to `~/.claude/skills`) |
| `machine-info.sh` | System and GPU summary |

Any script can be run standalone via the same `curl ... | bash` pattern (pass `-s -- <client>` to `agents/configure.sh` for one client). Sign in to each client separately.

## MCP environment variables

Export as needed before starting an agent: `HF_TOKEN`, `GITHUB_MCP_PAT`, `PERPLEXITY_API_KEY`, `ALPHAXIV_API_KEY`.
