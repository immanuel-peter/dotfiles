# Agents

CLI installers for the coding agents. Each script runs that vendor's installer. Sign-in stays outside these scripts.

## Scripts

| Agent | Script | CLI |
| --- | --- | --- |
| Claude Code | `install-claude.sh` | `claude` |
| Codex | `install-codex.sh` | `codex` |
| OpenCode | `install-opencode.sh` | `opencode` |
| Grok Build | `install-grok.sh` | `grok` |
| Muse Code | `install-muse.sh` | `muse` |
| T3 Code | `install-t3.sh` | `t3` |

`install.sh` runs every script, in that order, and stops on the first failure.

## Installation

Without a checkout:

```bash
curl -fsSL https://raw.githubusercontent.com/immanuel-peter/dotfiles/main/agents/install.sh | bash
```

This downloads every installer script to a temporary directory and removes it on exit. Set `DOTFILES_REPO` and `DOTFILES_REF` on the receiving `bash` to use a different source.

From a checkout:

```bash
./agents/install.sh
./agents/install-claude.sh
```

## User configuration

Run `./agents/configure.sh` to configure every supported client, or pass a client name, such as `./agents/configure.sh opencode`. The command uses the Node.js and npm installed by `deps/install-node.sh`. The first run downloads pinned config parsers from npm.

| Client | Repo files | Default destination |
| --- | --- | --- |
| `claude` | `claude/settings.json`, `claude/mcp.json`, `claude/CLAUDE.md` | `~/.claude/settings.json`, `~/.claude.json`, `~/.claude/CLAUDE.md` |
| `codex` | `codex/config.toml`, `shared/AGENTS.md` | `~/.codex/config.toml`, `~/.codex/AGENTS.md` |
| `opencode` | `opencode/opencode.jsonc`, `shared/AGENTS.md` | `~/.config/opencode/opencode.jsonc`, `~/.config/opencode/AGENTS.md` |
| `cursor` | `cursor/mcp.json` | `~/.cursor/mcp.json` |
| `t3` | `t3/settings.json` | `~/.t3/userdata/settings.json` |

The command updates repo-managed keys and server names while preserving unrelated settings and servers. It places OpenCode's missing permission defaults before existing rules and updates the managed plugin by package name. It adds a marked block to each global instruction file so reruns can update the repo's text while preserving local instructions. Changed files are backed up as `*.bak.*`.

Without a checkout, pipe the script to `bash` and use `-s --` to pass a client name. The script fetches the config files and writer from the same `DOTFILES_REPO` and `DOTFILES_REF`.

```bash
curl -fsSL https://raw.githubusercontent.com/immanuel-peter/dotfiles/main/agents/configure.sh | bash -s -- opencode
```

## MCP prerequisites

Run `./deps/install-mcp-tools.sh` for Agent Browser, Chrome for Playwright, and xurl. Export the environment variables for the MCP servers you use before starting your client.

| Variable | Server |
| --- | --- |
| `HF_TOKEN` | Hugging Face |
| `GITHUB_MCP_PAT` | GitHub |
| `PERPLEXITY_API_KEY` | Perplexity |
| `ALPHAXIV_API_KEY` | alphaXiv |
| `X_CLIENT_ID`, `X_CLIENT_SECRET` | xurl |
