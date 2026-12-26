#!/usr/bin/env bash
# Builds CraCore on Linux and runs its tests. Run inside the machine, after setup-vm.sh.
#   scripts/linux/test-cracore.sh build          # sources only
#   scripts/linux/test-cracore.sh build-tests    # sources and tests
#   scripts/linux/test-cracore.sh test [args]    # swift test, extra args passed on
# The build folder is on the machine's own disk ($CRA_LINUX_BUILD, default ~/cra-build), not in
# the checkout, so a Mac build of the same checkout is left alone.
set -uo pipefail

here=$(cd "$(dirname "$0")/../.." && pwd)
# shellcheck disable=SC1091
[ -f "${SWIFTLY_HOME_DIR:-$HOME/.local/share/swiftly}/env.sh" ] && . "${SWIFTLY_HOME_DIR:-$HOME/.local/share/swiftly}/env.sh"
scratch=${CRA_LINUX_BUILD:-$HOME/cra-build}
mode=${1:-build}
shift || true

case "$mode" in
  build)       swift build --package-path "$here/Packages/CraCore" --scratch-path "$scratch" "$@" ;;
  build-tests) swift build --package-path "$here/Packages/CraCore" --scratch-path "$scratch" --build-tests "$@" ;;
  test)        swift test --package-path "$here/Packages/CraCore" --scratch-path "$scratch" "$@" ;;
  *) echo "usage: test-cracore.sh build|build-tests|test [swift args]" >&2; exit 2 ;;
esac
