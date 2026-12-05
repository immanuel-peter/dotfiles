#!/usr/bin/env bash
# Install agent-browser, Google Chrome for Playwright MCP, and xurl.
set -euo pipefail

DOTFILES_REPO="${DOTFILES_REPO:-immanuel-peter/dotfiles}"
DOTFILES_REF="${DOTFILES_REF:-main}"

# Colors (disabled when not a TTY)
if [[ -t 1 ]]; then
  C_RESET=$'\033[0m'
  C_BOLD=$'\033[1m'
  C_DIM=$'\033[2m'
  C_GREEN=$'\033[32m'
  C_YELLOW=$'\033[33m'
  C_CYAN=$'\033[36m'
else
  C_RESET='' C_BOLD='' C_DIM='' C_GREEN='' C_YELLOW='' C_CYAN=''
fi

info()  { printf '%s==>%s %s\n' "${C_BOLD}${C_CYAN}" "${C_RESET}" "$*"; }
ok()    { printf '%s  ✓%s %s\n' "${C_GREEN}" "${C_RESET}" "$*"; }
warn()  { printf '%s  !%s %s\n' "${C_YELLOW}" "${C_RESET}" "$*"; }

# Use an existing nvm so npm/agent-browser resolve in this non-interactive bash
# script. Does not install nvm or a Node version.
load_nvm() {
  local candidates=(
    "${NVM_DIR:-$HOME/.nvm}/nvm.sh"
    "${HOME}/.nvm/nvm.sh"
    "/opt/homebrew/opt/nvm/nvm.sh"
    "/usr/local/opt/nvm/nvm.sh"
  )
  local nvm_sh
  for nvm_sh in "${candidates[@]}"; do
    if [[ -s "$nvm_sh" ]]; then
      export NVM_DIR
      NVM_DIR="$(cd "$(dirname "$nvm_sh")" && pwd)"
      set +u
      # shellcheck disable=SC1090
      . "$nvm_sh"
      set -u
      return 0
    fi
  done
}

# Linux needs shared libraries; --with-deps installs them (no-op / unused on macOS).
agent_browser_install_chrome() {
  if [[ "$(uname -s)" == Linux ]]; then
    info "Installing browser binaries + Linux system deps"
    agent-browser install --with-deps
  else
    info "Downloading Chrome for Testing (agent-browser install)"
    agent-browser install
  fi
}

# agent-browser is a global CLI (not npx/uvx). Install it if missing, then
# download Chrome for Testing. On Linux, also install system deps.
ensure_agent_browser() {
  info "Checking agent-browser CLI"

  local fresh=0
  if command -v agent-browser >/dev/null 2>&1; then
    ok "agent-browser $(agent-browser --version 2>/dev/null | awk '{print $NF}')"
  else
    if ! command -v npm >/dev/null 2>&1; then
      warn "agent-browser not on PATH and npm is missing"
      warn "Install Node first: curl -fsSL https://raw.githubusercontent.com/${DOTFILES_REPO}/${DOTFILES_REF}/deps/install-node.sh | bash"
      return 0
    fi

    info "Installing agent-browser via npm -g"
    if npm install -g agent-browser; then
      ok "Installed $(command -v agent-browser)"
      fresh=1
    else
      warn "npm install -g agent-browser failed; Agent Browser MCP will not start"
      return 0
    fi
  fi

  # First install always; Linux also needs --with-deps even if the CLI was already present.
  if ((fresh)) || [[ "$(uname -s)" == Linux ]]; then
    if agent_browser_install_chrome; then
      ok "Browser binaries ready"
    else
      warn "agent-browser install failed; run it manually before using Agent Browser"
    fi
  fi
}

# Playwright MCP uses the system Google Chrome installation by default.
ensure_playwright_chrome() {
  info "Checking Google Chrome for Playwright MCP"

  local chrome_path
  local install_args=(--yes playwright install)
  case "$(uname -s)" in
    Darwin) chrome_path="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" ;;
    Linux)
      chrome_path="/opt/google/chrome/chrome"
      install_args+=(--with-deps)
      ;;
    *)
      warn "Install Google Chrome manually before using Playwright MCP on this OS"
      return 0
      ;;
  esac
  install_args+=(chrome)

  if [[ -x "$chrome_path" ]]; then
    ok "Google Chrome is already installed"
    return 0
  fi

  if ! command -v npx >/dev/null 2>&1; then
    warn "Google Chrome is missing and npx is unavailable; install Node first"
    return 0
  fi

  info "Installing Google Chrome for Playwright MCP"
  if npx "${install_args[@]}"; then
    ok "Google Chrome ready for Playwright MCP"
  else
    warn "Google Chrome install failed; Playwright MCP needs it before use"
    warn "Run: npx ${install_args[*]}"
  fi
}

# Global xurl is for the skill. The MCP server is `npx -y @xdevplatform/xurl mcp`.
# xurl reads CLIENT_ID and CLIENT_SECRET; the client configs map those from
# X_CLIENT_ID and X_CLIENT_SECRET.
ensure_xurl() {
  info "Checking xurl CLI"

  if command -v xurl >/dev/null 2>&1; then
    ok "xurl $(xurl version 2>/dev/null | awk '{print $NF}')"
  else
    if ! command -v npm >/dev/null 2>&1; then
      warn "xurl not on PATH and npm is missing"
      warn "Install Node first: curl -fsSL https://raw.githubusercontent.com/${DOTFILES_REPO}/${DOTFILES_REF}/deps/install-node.sh | bash"
      return 0
    fi

    info "Installing @xdevplatform/xurl via npm -g"
    if npm install -g @xdevplatform/xurl; then
      ok "Installed $(command -v xurl)"
    else
      warn "npm install -g @xdevplatform/xurl failed; xurl skill commands will not run"
      return 0
    fi
  fi

  if [[ -f "${HOME}/.xurl/auth.yml" || -f "${HOME}/.xurl" ]]; then
    ok "xurl credential store present (~/.xurl)"
  elif [[ -n "${X_CLIENT_ID:-}" && -n "${X_CLIENT_SECRET:-}" ]]; then
    ok "set: X_CLIENT_ID, X_CLIENT_SECRET (xurl first-run login)"
  else
    warn "xurl has no ~/.xurl credential store and X_CLIENT_ID/X_CLIENT_SECRET are unset"
    printf '%s\n' "${C_DIM}Register the app yourself, then authenticate outside an agent session:${C_RESET}"
    printf '  export X_CLIENT_ID="…"\n'
    printf '  export X_CLIENT_SECRET="…"\n'
    printf "  CLIENT_ID=\"\$X_CLIENT_ID\" CLIENT_SECRET=\"\$X_CLIENT_SECRET\" xurl auth oauth2\n"
  fi
}

load_nvm
ensure_agent_browser
ensure_playwright_chrome
ensure_xurl
