#!/bin/sh
# Runs runner-cleanup.sh over a fake runner and checks what survives. Touches only a temp dir: the commands
# that would reach the host (docker, apt-get, journalctl, pgrep) are stubbed.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin"
for c in docker apt-get journalctl; do printf '#!/bin/sh\nexit 1\n' >"$tmp/bin/$c"; chmod +x "$tmp/bin/$c"; done
# PGREP_RC: 1 is idle, 0 is a running job, anything else is a broken pgrep
# PGREP_ONCE: a file; idle on the first call, busy ever after - a job that starts mid-run
printf '#!/bin/sh\nif [ -n "${PGREP_ONCE:-}" ]; then [ -f "$PGREP_ONCE" ] && exit 0; : >"$PGREP_ONCE"; fi\nexit "${PGREP_RC:-1}"\n' >"$tmp/bin/pgrep"; chmod +x "$tmp/bin/pgrep"

r=$tmp/base/actions-runner-x
src=$r/.cargo/registry/src/index
cache=$r/.cargo/registry/cache/index
old() { touch -t 200607240000 "$@"; } # the mtime cargo gives unpacked files
fail() { echo "FAIL: $*" >&2; cat "$tmp/log" >&2; exit 1; }
crate() { mkdir -p "$src/$1"; echo ok >"$src/$1/.cargo-ok"; echo '[package]' >"$src/$1/Cargo.toml"; old "$src/$1/Cargo.toml"; }
# a crate is either whole or gone: a marker without a manifest is what breaks cargo
whole() { for c in "$src"/*; do [ ! -d "$c" ] || [ -f "$c/Cargo.toml" ] || fail "$1: half a crate left: $c"; done; }
run() { # WARN HARD [args]
  w=$1 h=$2; shift 2
  PATH="$tmp/bin:$PATH" RUNNER_BASE="$tmp/base" CLEAN_WARN_PCT="$w" CLEAN_HARD_PCT="$h" CLEAN_LOG='' RUN_IF_PCT=0 \
    sh "$here/runner-cleanup.sh" "$@" >"$tmp/log" 2>&1
}
fresh() {
  rm -rf "$tmp/base" "$tmp/outside"
  mkdir -p "$cache" "$r/target/debug" "$r/_work/_temp" "$tmp/outside/keep"
  crate good-1.0.0
  mkdir -p "$src/broken-1.0.0"; echo ok >"$src/broken-1.0.0/.cargo-ok"
  echo x >"$cache/old.crate"; old "$cache/old.crate"
  echo x >"$cache/new.crate"
  echo x >"$r/target/debug/from-source"; old "$r/target/debug/from-source"
  echo x >"$r/target/debug/fresh"
  echo x >"$tmp/outside/keep/file"; old "$tmp/outside/keep/file"
  echo x >"$tmp/outside/keep/x.log"; old "$tmp/outside/keep/x.log"
}
untouched() { [ -f "$src/broken-1.0.0/.cargo-ok" ] && [ -f "$cache/old.crate" ] && [ -f "$r/target/debug/fresh" ] || fail "$1: something was deleted"; }

# below WARN: only the damaged crate goes
fresh; run 101 101 || fail "below warn: exit status"
[ -f "$src/good-1.0.0/Cargo.toml" ] || fail "below warn: good crate removed"
[ ! -e "$src/broken-1.0.0" ] || fail "below warn: broken crate kept"
[ -f "$cache/old.crate" ] || fail "below warn: cache pruned"

# over WARN with a target in use: sources go whole, old files in the target stay
run 0 101 || fail "over warn: exit status"
whole "over warn"
[ ! -e "$src" ] || fail "over warn: unpacked sources kept"
[ -f "$r/target/debug/from-source" ] || fail "over warn: a single file was deleted from a used target"
[ ! -e "$cache/old.crate" ] || fail "over warn: old .crate kept"
[ -f "$cache/new.crate" ] || fail "over warn: new .crate removed"

# over WARN with a target nobody wrote to: the whole dir goes, and so do leftovers of an interrupted run
old "$r/target/debug/fresh"; mkdir -p "$r/target.trash.1"
run 0 101 || fail "unused target: exit status"
[ ! -e "$r/target" ] || fail "over warn: unused target kept"
[ -z "$(find "$tmp/base" -name '*.trash.*')" ] || fail "trash left behind"

# over HARD: target and registry go whole (exit 2 says the disk is still full, which 0% always is)
fresh; rc=0; run 0 0 || rc=$?; [ $rc -eq 2 ] || fail "hard: exit status"
[ ! -e "$r/target" ] && [ ! -e "$r/.cargo/registry" ] || fail "hard: target or registry kept"

# a running job, or a pgrep that fails, protects everything
for rc in 0 2; do
  fresh; PGREP_RC=$rc; export PGREP_RC; run 0 0 || true; untouched "pgrep exit $rc"
done
unset PGREP_RC
fresh; rm -f "$tmp/once"; PGREP_ONCE=$tmp/once; export PGREP_ONCE; run 0 0 || true; untouched "job starting mid-run"
unset PGREP_ONCE

# dry run changes nothing; an unknown argument does not run
fresh; run 0 0 --dry-run || true; untouched "dry run"
run 0 0 --dryrun && fail "unknown argument accepted"; untouched "unknown argument"

# a job cannot aim a delete outside its runner dir, by .env or by symlink
for bad in "$tmp/outside" "$tmp/base/actions-runner-x/../../outside" "$tmp/base/" "$r"; do
  fresh; echo "CARGO_TARGET_DIR=$bad" >"$r/.env"; run 0 0 || true
  [ -f "$tmp/outside/keep/file" ] && [ -f "$r/.env" ] || fail "CARGO_TARGET_DIR=$bad deleted outside"
done
for link in target .cargo/registry/src _work/_temp _diag; do
  fresh; rm -rf "${r:?}/$link"; ln -s "$tmp/outside" "$r/$link"; run 0 101 || true; run 0 0 || true
  [ -f "$tmp/outside/keep/file" ] && [ -f "$tmp/outside/keep/x.log" ] || fail "symlink $link deleted outside"
done
echo "ok"
