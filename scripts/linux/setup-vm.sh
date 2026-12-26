#!/usr/bin/env bash
# Sets up a Linux machine to build and test CraCore: Swift's dependencies and a Swift toolchain
# through swiftly. Run inside the machine (Ubuntu or Arch), as a user with sudo.
#   scripts/linux/setup-vm.sh
set -euo pipefail

if command -v apt-get >/dev/null; then
  sudo apt-get update -qq
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq \
    binutils git gnupg2 libc6-dev libcurl4-openssl-dev libedit2 libgcc-13-dev libncurses-dev \
    libpython3-dev libsqlite3-dev libstdc++-13-dev libxml2-dev libz3-dev pkg-config tzdata \
    unzip zlib1g-dev curl ca-certificates build-essential
elif command -v pacman >/dev/null; then
  sudo pacman -Syu --noconfirm --needed \
    base-devel git gnupg curl libedit ncurses python sqlite libxml2 z3 pkgconf tzdata unzip zlib \
    libxcrypt-compat
else
  echo "setup-vm.sh: neither apt-get nor pacman found" >&2
  exit 1
fi

if ! command -v swift >/dev/null && [ ! -x "$HOME/.local/share/swiftly/bin/swiftly" ]; then
  tmp=$(mktemp -d)
  cd "$tmp"
  curl -fsSLO "https://download.swift.org/swiftly/linux/swiftly-$(uname -m).tar.gz"
  tar zxf "swiftly-$(uname -m).tar.gz"
  # swiftly knows Ubuntu, Debian, Fedora and a few more. Anywhere else (Arch) it takes Ubuntu 24.04's toolchain.
  platform=()
  command -v apt-get >/dev/null || platform=(--platform ubuntu24.04)
  ./swiftly init --quiet-shell-followup --assume-yes "${platform[@]}"
fi

# shellcheck disable=SC1091
. "${SWIFTLY_HOME_DIR:-$HOME/.local/share/swiftly}/env.sh"
swift --version
