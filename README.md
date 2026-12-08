# Dotfiles

```bash
curl -fsSL https://raw.githubusercontent.com/immanuel-peter/dotfiles/main/setup.sh | bash
```

Pass `--profile ml` or `--profile swe` with `bash -s --` when piping the script, or run `./setup.sh --profile ml` from a checkout.

```bash
curl -fsSL https://raw.githubusercontent.com/immanuel-peter/dotfiles/main/setup.sh | bash -s -- --profile ml
```

All profiles set Git identity if unset, install nvm and Node LTS, and set up the Claude, Codex, OpenCode, Grok, Muse, and T3 CLIs, agent configs, and skills. On Debian and Ubuntu they also install `cloudflared`, `gh`, `bat`, `fd`, `rg`, `micro`, `python3-venv`, and `libatomic1`.

| Profile | Additional tools |
| --- | --- |
| `full` (default) | `hf`, `rclone`, and browser tools |
| `ml` | `hf` and `rclone` |
| `swe` | `agent-browser`, Chrome, and browser MCP configuration |

The `ml` profile skips browser installation and preserves any browser MCP entries already in your config.
