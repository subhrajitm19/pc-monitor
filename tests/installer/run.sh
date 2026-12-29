#!/usr/bin/env bash
# Runs the installer tests in a network of their own, because the helper listens on port 8086. Needs Linux, pwsh 7,
# node 18+, git, zip, iproute2 and util-linux. Usage: bash tests/installer/run.sh [part of a test name]
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
map=(); [ "$(id -u)" = 0 ] || map=(-r)
unshare "${map[@]}" -n bash -c 'ip link set lo up; exec node --test --test-reporter=spec --test-name-pattern="$1" "$2"' _ "${1:-.}" "$here/installer.test.cjs"
