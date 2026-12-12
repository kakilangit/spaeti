#!/bin/sh
# Runs runner-cleanup.sh over a fake runner and checks what survives. Touches only a temp dir: the commands
# that would reach the host (docker, apt-get, journalctl, pgrep) are stubbed.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin"
for c in docker apt-get journalctl pgrep; do printf '#!/bin/sh\nexit 1\n' >"$tmp/bin/$c"; chmod +x "$tmp/bin/$c"; done

r=$tmp/base/actions-runner-x
src=$r/.cargo/registry/src/index
cache=$r/.cargo/registry/cache/index
old() { touch -t 200607240000 "$@"; } # the mtime cargo gives unpacked files
fail() { echo "FAIL: $*" >&2; exit 1; }
crate() { mkdir -p "$src/$1"; echo ok >"$src/$1/.cargo-ok"; echo '[package]' >"$src/$1/Cargo.toml"; old "$src/$1/Cargo.toml"; }
# a crate is either whole or gone: a marker without a manifest is what breaks cargo
whole() { for c in "$src"/*; do [ ! -d "$c" ] || [ -f "$c/Cargo.toml" ] || fail "$1: half a crate left: $c"; done; }
run() { PATH="$tmp/bin:$PATH" RUNNER_BASE="$tmp/base" CLEAN_WARN_PCT="$1" CLEAN_HARD_PCT=101 sh "$here/runner-cleanup.sh" >"$tmp/log" || { cat "$tmp/log"; fail "exit status"; }; }

mkdir -p "$cache" "$r/target/debug" "$r/_work/_temp"
crate good-1.0.0
mkdir -p "$src/broken-1.0.0"; echo ok >"$src/broken-1.0.0/.cargo-ok"
echo x >"$cache/old.crate"; old "$cache/old.crate"
echo x >"$cache/new.crate"
echo x >"$r/target/debug/from-source"; old "$r/target/debug/from-source"
echo x >"$r/target/debug/fresh"

# below WARN: only the damaged crate goes
run 101
[ -f "$src/good-1.0.0/Cargo.toml" ] || fail "below warn: good crate removed"
[ ! -e "$src/broken-1.0.0" ] || fail "below warn: broken crate kept"
[ -f "$cache/old.crate" ] || fail "below warn: cache pruned"

# over WARN with a target in use: sources go whole, old files in the target stay
run 0
whole "over warn"
[ ! -e "$src" ] || fail "over warn: unpacked sources kept"
[ -f "$r/target/debug/from-source" ] || fail "over warn: a single file was deleted from a used target"
[ ! -e "$cache/old.crate" ] || fail "over warn: old .crate kept"
[ -f "$cache/new.crate" ] || fail "over warn: new .crate removed"

# over WARN with a target nobody wrote to: the whole dir goes
old "$r/target/debug/fresh"
run 0
[ ! -e "$r/target" ] || fail "over warn: unused target kept"
[ -z "$(find "$tmp/base" -name '*.trash.*')" ] || fail "trash left behind"
echo "ok"
