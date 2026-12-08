#!/usr/bin/env bash
# Bootstrap a machine for coding agents with the full, ml, or swe profile.
#
#   curl -fsSL https://raw.githubusercontent.com/immanuel-peter/dotfiles/main/setup.sh | bash
#
# From a checkout: ./setup.sh [--profile full|ml|swe]
#
# Override the GitHub source with DOTFILES_REPO / DOTFILES_REF if needed.
set -euo pipefail

DOTFILES_REPO="${DOTFILES_REPO:-immanuel-peter/dotfiles}"
DOTFILES_REF="${DOTFILES_REF:-main}"
ARCHIVE_URL="https://github.com/${DOTFILES_REPO}/archive/${DOTFILES_REF}.tar.gz"

export DOTFILES_REPO DOTFILES_REF
# Child installers skip "run the next script" hints while this orchestrator
# is about to run them.
export DOTFILES_SETUP=1

ROOT=""
CLEANUP_DIR=""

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

usage() {
  printf 'Usage: %s [--profile full|ml|swe]\n' "${BASH_SOURCE[0]:-bash -s --}"
}

cleanup() {
  if [[ -n "$CLEANUP_DIR" && -d "$CLEANUP_DIR" ]]; then
    rm -rf "$CLEANUP_DIR"
  fi
}
trap cleanup EXIT

download() {
  local url="$1"
  local dest="$2"
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL "$url" -o "$dest"
  elif command -v wget >/dev/null 2>&1; then
    wget -qO "$dest" "$url"
  else
    die "Need curl or wget to fetch ${url}"
  fi
}

require_cmd() {
  command -v "$1" >/dev/null 2>&1 || die "Missing required command: $1 ($2)"
}

set_git_global_if_unset() {
  local key="$1"
  local value="$2"
  if git config --global --get "$key" >/dev/null 2>&1; then
    ok "${key} already set"
    return
  fi
  git config --global "$key" "$value"
  ok "${key} set to ${value}"
}

configure_git_identity() {
  info "Git identity"
  set_git_global_if_unset user.name "immanuel-peter"
  set_git_global_if_unset user.email "immanuel.peter1@gmail.com"
}

is_checkout() {
  local dir="$1"
  [[ -f "$dir/deps/install-apt.sh" \
    && -f "$dir/deps/install-hf.sh" \
    && -f "$dir/deps/install-rclone.sh" \
    && -f "$dir/deps/install-node.sh" \
    && -f "$dir/deps/install-mcp-tools.sh" \
    && -f "$dir/agents/install.sh" \
    && -f "$dir/agents/configure.sh" \
    && -f "$dir/agents/configure.mjs" \
    && -f "$dir/skills/install.sh" \
    && -f "$dir/machine-info.sh" ]]
}

# Checkout next to this script, or a fetched tarball of DOTFILES_REPO@DOTFILES_REF.
# `curl …/setup.sh | bash` has no script path, so that path always fetches.
resolve_root() {
  local src="${BASH_SOURCE[0]:-}"
  local dir=""
  if [[ -n "$src" && -f "$src" ]]; then
    dir="$(cd "$(dirname "$src")" && pwd)"
  fi

  if [[ -n "$dir" ]] && is_checkout "$dir"; then
    ROOT="$dir"
    return
  fi

  info "No local checkout — fetching ${DOTFILES_REPO}@${DOTFILES_REF}"
  local tmp archive candidate extracted
  tmp="$(mktemp -d "${TMPDIR:-/tmp}/dotfiles-setup.XXXXXX")"
  CLEANUP_DIR="$tmp"
  archive="${tmp}/src.tar.gz"
  download "$ARCHIVE_URL" "$archive"

  tar -xzf "$archive" -C "$tmp"

  extracted=""
  for candidate in "$tmp"/*; do
    if [[ -d "$candidate" ]] && is_checkout "$candidate"; then
      extracted="$candidate"
      break
    fi
  done
  [[ -n "$extracted" ]] || die "Archive from ${ARCHIVE_URL} is missing bootstrap files"

  ROOT="$extracted"
  ok "Fetched repo into ${ROOT}"
}

run_installer() {
  local label="$1"
  local script="$2"
  shift 2
  [[ -f "$script" ]] || die "Missing ${script}"
  # </dev/null so a curl|bash of this file cannot have its stdin eaten by a child.
  bash "$script" "$@" </dev/null || die "${label} failed"
}

main() {
  local profile=full
  if (( $# )); then
    case "$1" in
      -h|--help) usage; return ;;
      --profile)
        if (( $# != 2 )); then
          usage >&2
          return 1
        fi
        profile="$2"
        ;;
      *) usage >&2; exit 1 ;;
    esac
  fi
  case "$profile" in
    full|ml|swe) ;;
    *) die "Unknown profile: ${profile}. Choose full, ml, or swe." ;;
  esac

  printf '%s\n' "${C_BOLD}Dotfiles setup${C_RESET}"
  printf '%s\n\n' "${C_DIM}Profile: ${profile}${C_RESET}"

  require_cmd git "needed to set user.name and user.email"

  resolve_root
  if [[ -z "$CLEANUP_DIR" ]]; then
    printf '%s\n\n' "${C_DIM}source: ${ROOT}${C_RESET}"
  else
    printf '%s\n\n' "${C_DIM}source: ${DOTFILES_REPO}@${DOTFILES_REF}${C_RESET}"
  fi

  configure_git_identity
  echo
  run_installer "Apt packages" "${ROOT}/deps/install-apt.sh"
  echo
  if [[ "$profile" != swe ]]; then
    run_installer "HF CLI install" "${ROOT}/deps/install-hf.sh"
    echo
    run_installer "rclone install" "${ROOT}/deps/install-rclone.sh"
    echo
  fi
  run_installer "Node install" "${ROOT}/deps/install-node.sh"
  echo
  run_installer "Agents install" "${ROOT}/agents/install.sh"
  echo
  local configure_args=(all)
  if [[ "$profile" == ml ]]; then
    configure_args+=(--no-browser)
  else
    run_installer "Browser tools install" "${ROOT}/deps/install-mcp-tools.sh"
    echo
  fi
  run_installer "Agent configuration" "${ROOT}/agents/configure.sh" "${configure_args[@]}"
  echo
  run_installer "Skills install" "${ROOT}/skills/install.sh"
  echo

  info "Setup complete (${profile})"
  ok "Open a new shell so nvm's node is on PATH"
  echo
  info "Machine info"
  bash "${ROOT}/machine-info.sh" </dev/null || warn "Machine info failed"
}

main "$@"
