#!/usr/bin/env bash
# Install apt packages for a Linux machine.
# cloudflared, from Cloudflare's apt repository:
# https://developers.cloudflare.com/tunnel/downloads/
# gh, from GitHub's apt repository:
# https://github.com/cli/cli/blob/trunk/docs/install_linux.md
#
#   ./deps/install-apt.sh
#   curl -fsSL https://raw.githubusercontent.com/immanuel-peter/dotfiles/main/deps/install-apt.sh | bash
#
# Skips on non-Linux, and on Linux when apt-get is missing. Skips cloudflared
# when it is already on PATH. gh is installed or upgraded from the official
# repository. Also installs terminal tools, venv support for the distro's
# default Python, and libatomic1 when the T3 Code CLI's libatomic.so.1 is missing.
# sudo is used only for the apt steps.
set -euo pipefail

ELEVATE=(env)

if [[ -t 1 ]]; then
  C_RESET=$'\033[0m'
  C_BOLD=$'\033[1m'
  C_DIM=$'\033[2m'
  C_GREEN=$'\033[32m'
  C_YELLOW=$'\033[33m'
  C_RED=$'\033[31m'
  C_CYAN=$'\033[36m'
else
  C_RESET= C_BOLD= C_DIM= C_GREEN= C_YELLOW= C_RED= C_CYAN=
fi

info()  { printf '%s==>%s %s\n' "${C_BOLD}${C_CYAN}" "${C_RESET}" "$*"; }
ok()    { printf '%s  ✓%s %s\n' "${C_GREEN}" "${C_RESET}" "$*"; }
warn()  { printf '%s  !%s %s\n' "${C_YELLOW}" "${C_RESET}" "$*"; }
err()   { printf '%s  ✗%s %s\n' "${C_RED}" "${C_RESET}" "$*" >&2; }

die() {
  err "$*"
  exit 1
}

cloudflared_version() {
  cloudflared --version 2>/dev/null | awk 'NR==1 { print $3 }'
}

package_installed() {
  local status
  status="$(dpkg-query -W -f='${Status}' "$1" 2>/dev/null || true)"
  [[ "$status" == "install ok installed" ]]
}

run_apt() {
  "${ELEVATE[@]}" DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=a \
    apt-get -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold "$@" </dev/null
}

link_tool() {
  local name="$1" fallback="$2" target
  if command -v "$name" >/dev/null 2>&1; then
    return
  fi
  target="$(command -v "$fallback" || true)"
  [[ -n "$target" ]] || die "Neither $name nor $fallback is on PATH after installation"
  if [[ -e "$HOME/.local/bin/$name" || -L "$HOME/.local/bin/$name" ]]; then
    warn "$HOME/.local/bin/$name already exists; leaving it unchanged"
    return
  fi
  mkdir -p "$HOME/.local/bin"
  ln -s "$target" "$HOME/.local/bin/$name"
  if ! command -v "$name" >/dev/null 2>&1; then
    warn "Add $HOME/.local/bin to PATH to use $name"
  fi
}

install_key() (
  local key_file
  key_file="$(mktemp)"
  trap 'rm -f "$key_file"' EXIT
  curl -fsSL "$1" -o "$key_file"
  "${ELEVATE[@]}" install -D -m 0644 "$key_file" "$2"
)

configure_cloudflare_repo() {
  info "Adding Cloudflare apt repository"
  install_key https://pkg.cloudflare.com/cloudflare-main.gpg /usr/share/keyrings/cloudflare-main.gpg
  echo 'deb [signed-by=/usr/share/keyrings/cloudflare-main.gpg] https://pkg.cloudflare.com/cloudflared any main' \
    | "${ELEVATE[@]}" tee /etc/apt/sources.list.d/cloudflared.list >/dev/null
}

gh_version() {
  gh --version 2>/dev/null | awk 'NR==1 { print $3 }'
}

configure_github_repo() {
  info "Adding GitHub CLI apt repository"
  local arch
  arch="$(dpkg --print-architecture)"
  install_key https://cli.github.com/packages/githubcli-archive-keyring.gpg /etc/apt/keyrings/githubcli-archive-keyring.gpg
  echo "deb [arch=${arch} signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" \
    | "${ELEVATE[@]}" tee /etc/apt/sources.list.d/github-cli.list >/dev/null
}

main() {
  printf '%s\n' "${C_BOLD}Apt packages${C_RESET}"
  printf '%s\n\n' "${C_DIM}Terminal tools, Python venv support, libatomic1, cloudflared, and gh on Debian and Ubuntu${C_RESET}"

  if [[ "$(uname -s)" != Linux ]]; then
    ok "Not Linux ($(uname -s)); skipping apt packages"
    return
  fi

  if ! command -v apt-get >/dev/null 2>&1; then
    warn "apt-get not found; skipping apt packages"
    return
  fi

  if (( EUID != 0 )); then
    command -v sudo >/dev/null 2>&1 || die "Need root or sudo to install apt packages"
    sudo -n true </dev/null || die "Need passwordless or cached sudo. Run sudo -v separately, then retry."
    ELEVATE=(sudo -n env)
  fi

  local -a packages=(bat fd-find ripgrep micro python3-venv wget ca-certificates gh)
  if ! package_installed libatomic1; then
    packages+=(libatomic1)
  fi

  local add_cloudflare=0 add_github=0
  if ! command -v cloudflared >/dev/null 2>&1; then
    packages+=(cloudflared)
    add_cloudflare=1
  fi
  if [[ ! -f /etc/apt/sources.list.d/github-cli.list ]]; then
    add_github=1
  fi

  if (( add_cloudflare || add_github )); then
    if ! command -v curl >/dev/null 2>&1 || ! package_installed ca-certificates; then
      info "Installing prerequisites for repository downloads"
      run_apt update
      run_apt install -y curl ca-certificates
    fi
    "${ELEVATE[@]}" mkdir -p -m 0755 /etc/apt/sources.list.d
  fi

  if (( add_cloudflare )); then
    configure_cloudflare_repo
  fi
  if (( add_github )); then
    configure_github_repo
  fi

  info "Installing apt packages"
  run_apt update
  run_apt install -y "${packages[@]}"

  link_tool bat batcat
  link_tool fd fdfind
  package_installed libatomic1 || die "libatomic1 install finished but the package is not installed"
  command -v cloudflared >/dev/null 2>&1 || die "cloudflared install finished but it is not on PATH"
  command -v gh >/dev/null 2>&1 || die "gh install finished but it is not on PATH"
  ok "cloudflared $(cloudflared_version)"
  ok "gh $(gh_version)"
  info "Done"
}

main "$@"
