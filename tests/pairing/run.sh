#!/usr/bin/env bash
# Pairs a simulated phone with a simulated PC, using the real Link.java, Pair.java and Scan.java unchanged.
# Windows' own encryption does not exist on Linux, so a small stand-in decrypts in front of agent.ps1, and three
# lines of its copy are changed to match (see startHelper). The Windows Yes/No box is simulated too. The phone and PC get their own private network, because the
# helper refuses to pair with its own address, and their own process list, so that runs side by side do not see each
# other's fake games. Nothing here can reach a real PC. Takes about 11 minutes.
# Usage: bash tests/pairing/run.sh [part of a test name]
# Needs Linux, pwsh 7, a JDK, gcc, node 18+, curl, iproute2 and util-linux. Set PWSH if pwsh is not on PATH.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)

if [ "${1:-}" != inside ]; then
    PWSH=$(command -v "${PWSH:-pwsh}") || { echo 'PowerShell 7 (pwsh) was not found. Set PWSH to its path.' >&2; exit 1; }
    export PWSH
    for tool in javac java gcc node curl ip unshare nsenter openssl; do
        command -v "$tool" >/dev/null || { echo "$tool was not found" >&2; exit 1; }
    done
    WORK=$(mktemp -d); export WORK
    trap 'rm -rf "$WORK"' EXIT
    src="$here/../../app/src/in/subhrajit/pcmonitor"
    mkdir "$WORK/lib"
    javac -d "$WORK/classes" "$src/Link.java" "$src/Pair.java" "$src/Scan.java" "$here/Phone.java"
    gcc -shared -fPIC -Wall -Wextra -o "$WORK/lib/wtsapi32.dll" "$here/fake-yes-box.c"
    cp "$WORK/lib/wtsapi32.dll" "$WORK/lib/kernel32.dll"
    for n in pc other; do openssl req -x509 -newkey rsa:2048 -nodes -keyout "$WORK/$n.key" -out "$WORK/$n.crt" -days 30 -subj "/CN=PC Monitor helper" 2>/dev/null; done
    map=(); [ "$(id -u)" = 0 ] || map=(-r)
    unshare "${map[@]}" -n -p -f --mount-proc bash "$here/run.sh" inside "${1:-}"
    exit
fi

unshare -n sleep infinity &
PHONE_PID=$!; export PHONE_PID
trap 'kill $PHONE_PID 2>/dev/null || true' EXIT
until [ "$(readlink "/proc/$PHONE_PID/ns/net")" != "$(readlink /proc/self/ns/net)" ]; do sleep 0.05; done
ip link set lo up
ip link add eth0 type veth peer name eth0 netns "$PHONE_PID"
ip addr add 192.168.77.1/24 dev eth0
ip link set eth0 up
ip route add default via 192.168.77.254
nsenter -t "$PHONE_PID" -n ip link set eth0 up
nsenter -t "$PHONE_PID" -n ip addr add 192.168.77.2/24 dev eth0
node --test --test-reporter=spec --test-name-pattern="${2:-.}" "$here/pairing.test.cjs"
