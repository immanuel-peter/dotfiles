#!/usr/bin/env bash
set -euo pipefail

usage() {
  printf 'Usage: %s [all|claude|codex|opencode|cursor|t3] [--no-browser]\n' "${BASH_SOURCE[0]:-bash -s --}"
}

client=all
if (( $# )) && [[ "$1" != --no-browser ]]; then
  client="${1:-all}"
  shift
fi
case "$client" in
  -h|--help) usage; exit 0 ;;
  all|claude|codex|opencode|cursor|t3) ;;
  *) usage >&2; exit 1 ;;
esac
if (( $# > 1 )) || [[ $# == 1 && "$1" != --no-browser ]]; then
  usage >&2
  exit 1
fi

for nvm_sh in "${NVM_DIR:-$HOME/.nvm}/nvm.sh" "$HOME/.nvm/nvm.sh" /opt/homebrew/opt/nvm/nvm.sh /usr/local/opt/nvm/nvm.sh; do
  if [[ -s "$nvm_sh" ]]; then
    NVM_DIR="$(dirname "$nvm_sh")"
    export NVM_DIR
    set +u
    # shellcheck source=/dev/null
    . "$nvm_sh"
    set -u
    break
  fi
done
if ! command -v node >/dev/null 2>&1 || ! command -v npm >/dev/null 2>&1; then
  printf 'Agent configuration requires Node.js and npm. Run deps/install-node.sh first.\n' >&2
  exit 1
fi

workspace="$(mktemp -d "${TMPDIR:-/tmp}/dotfiles-configure.XXXXXX")"
trap 'rm -rf "$workspace"' EXIT

source_dir=""
if [[ -n "${BASH_SOURCE[0]:-}" && -f "${BASH_SOURCE[0]}" ]]; then
  source_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
fi

if [[ -z "$source_dir" || ! -f "${source_dir}/configure.mjs" ]]; then
  repo="${DOTFILES_REPO:-immanuel-peter/dotfiles}"
  ref="${DOTFILES_REF:-main}"
  archive="https://github.com/${repo}/archive/${ref}.tar.gz"
  printf '==> Fetching agent configs from %s@%s\n' "$repo" "$ref"
  curl -fsSL "$archive" -o "${workspace}/source.tar.gz"
  tar -xzf "${workspace}/source.tar.gz" -C "$workspace"
  for candidate in "$workspace"/*/agents; do
    if [[ -f "$candidate/configure.mjs" ]]; then
      source_dir="$candidate"
      break
    fi
  done
  if [[ -z "$source_dir" || ! -f "${source_dir}/configure.mjs" ]]; then
    printf 'Agent configs missing in %s\n' "$archive" >&2
    exit 1
  fi
fi

case "$client" in
  all) packages=(jsonc-parser@3.3.1 @decimalturn/toml-patch@3.3.5) ;;
  codex) packages=(@decimalturn/toml-patch@3.3.5) ;;
  *) packages=(jsonc-parser@3.3.1) ;;
esac

npm install --prefix "$workspace" --no-save --no-package-lock --ignore-scripts --no-audit --no-fund --prefer-offline --loglevel=error "${packages[@]}" >/dev/null
node "$source_dir/configure.mjs" "$client" "$workspace" "$@"
