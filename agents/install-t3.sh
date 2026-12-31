#!/usr/bin/env bash
# Install T3 Code (nightly).
# https://github.com/pingdotgg/t3code/blob/main/docs/user/install.md
#
#   ./agents/install-t3.sh
#
# The vendor script is POSIX sh. T3CODE_CHANNEL must be set on that shell.
# On Debian and Ubuntu the CLI needs libatomic.so.1 from the libatomic1 package.
# Sign-in stays with each provider CLI. Start the app with `t3`.
# On Linux, literal `export *_KEY|*_TOKEN|*_PAT=` lines in ~/.bashrc are copied to
# T3's service.env. Lines that need shell expansion are skipped.
set -euo pipefail

die() {
  printf '%s\n' "$*" >&2
  exit 1
}

command -v curl >/dev/null 2>&1 || die "Missing required command: curl"

libatomic_present() {
  local libs="" status=""
  if command -v ldconfig >/dev/null 2>&1; then
    libs="$(ldconfig -p 2>/dev/null || true)"
    if grep -q 'libatomic\.so\.1' <<< "$libs"; then
      return 0
    fi
  fi
  if command -v dpkg-query >/dev/null 2>&1; then
    status="$(dpkg-query -W -f='${Status}' libatomic1 2>/dev/null || true)"
    if [[ "$status" == "install ok installed" ]]; then
      return 0
    fi
  fi
  return 1
}

# The vendor installer runs the downloaded binary. Without libatomic.so.1 that
# check fails after the download. deps/install-apt.sh installs the same package.
ensure_libatomic() {
  [[ "$(uname -s)" == Linux ]] || return 0
  libatomic_present && return 0
  if ! command -v apt-get >/dev/null 2>&1; then
    printf 'libatomic.so.1 not found and apt-get is missing; the T3 Code CLI may fail to start\n' >&2
    return 0
  fi

  printf '==> Installing libatomic1\n'
  local -a elevate=()
  if (( EUID != 0 )); then
    command -v sudo >/dev/null 2>&1 || die "Need root or sudo to install libatomic1"
    sudo -n true </dev/null || die "Need passwordless or cached sudo. Run sudo -v separately, then retry."
    elevate=(sudo -n)
  fi

  "${elevate[@]}" env DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=a \
    apt-get update </dev/null
  "${elevate[@]}" env DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=a \
    apt-get install -y -o Dpkg::Options::=--force-confdef \
      -o Dpkg::Options::=--force-confold libatomic1 </dev/null
  libatomic_present || die "libatomic1 install finished but libatomic.so.1 is still missing"
}

sync_service_env() {
  [[ "$(uname -s)" == Linux && -f "$HOME/.bashrc" ]] || return 0
  local root="${T3CODE_HOME:-$HOME/.t3}" vars tmp
  root="${root/#\~/$HOME}"
  vars="$(sed -nE 's/^export ([A-Z0-9_]+_(KEY|TOKEN|PAT)=[^$`]*)$/\1/p' "$HOME/.bashrc")"
  if [[ -z "$vars" ]]; then
    printf 'No keys exported in ~/.bashrc; add them and rerun install-t3.sh to fill service.env\n' >&2
    return 0
  fi

  mkdir -p "$root"
  tmp="$(mktemp "$root/service.env.XXXXXX")"
  if [[ -f "$root/service.env" ]]; then
    awk -F= 'NR == FNR { names[$1]; next } !($1 in names)' <(printf '%s\n' "$vars") "$root/service.env" > "$tmp"
  fi
  printf '%s\n' "$vars" >> "$tmp"
  mv "$tmp" "$root/service.env"
  printf 'Copied %s keys to %s. If the service is running, run: t3 service restart\n' "$(wc -l <<< "$vars" | tr -d ' ')" "$root/service.env"
}

ensure_libatomic
curl -fsSL https://t3.codes/install.sh | T3CODE_CHANNEL=nightly sh
sync_service_env
