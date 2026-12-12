#!/bin/sh
# runner-cleanup.sh: keep a self-hosted GitHub Actions runner host (Debian VM or macOS) from filling its disk.
# POSIX sh, Linux and macOS. Run by a systemd timer or cron (see Makefile); safe to run by hand:  runner-cleanup.sh [--dry-run]
#
# Tiers, each only when it is safe:
#   always      docker: stopped containers >24h, unused images >72h, build cache over 10 GB; apt cache and journal (Linux); runner _diag logs >14d
#   idle        no job running (no Runner.Worker): runner _work/_temp >1d, cargo incremental dirs >3d
#   >= WARN %   idle: unpacked registry sources, downloaded .crate files older than 30d, target dirs unused for 7d
#   >= HARD %   idle: whole cargo target dirs and registries, docker system prune -a, build cache -a
# Never delete single files inside a tree cargo manages (registry/src, target): cargo unpacks crates with a 2006
# mtime, so an age test empties fresh crates, keeps their .cargo-ok marker, and every later build fails with
# "failed to find <crate> in path source". Such trees go whole, moved aside first so a new job never sees half.
# Jobs can write inside their runner dir, and this runs as root on Linux: every delete goes through `ours`, which
# resolves symlinks and `..` and refuses anything that is not strictly inside a runner dir.
# A running job is never touched; at HARD with a job running it says so and exits 2. Volumes and the runners themselves are never touched.
# Env: RUNNER_BASE (dir holding actions-runner-*), CLEAN_WARN_PCT=80, CLEAN_HARD_PCT=92, RUN_IF_PCT (do nothing below this use), CLEAN_LOG.
set -u
# cron has a minimal PATH; appended, so what the caller set up still wins
PATH=$PATH:/usr/local/bin:/opt/homebrew/bin

DRY=0
case "${1:-}" in
  '') ;;
  --dry-run) DRY=1 ;;
  *) echo "usage: runner-cleanup.sh [--dry-run]" >&2; exit 64 ;;
esac
OS=$(uname -s)
if [ -z "${RUNNER_BASE:-}" ]; then
  if [ "$OS" = Darwin ]; then RUNNER_BASE=$HOME; else RUNNER_BASE=/home/runner; fi
fi
WARN=${CLEAN_WARN_PCT:-80}
HARD=${CLEAN_HARD_PCT:-92}
RUN_IF=${RUN_IF_PCT:-0}
LOG=${CLEAN_LOG:-}

log() { printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*"; }
pct() { df -Pk "$RUNNER_BASE" | awk 'NR==2 { gsub("%", "", $5); print $5 }'; }
free_gb() { df -Pk "$RUNNER_BASE" | awk 'NR==2 { printf "%.1f", $4 / 1048576 }'; }
# run a command, or only print it with --dry-run; a failing step never stops the rest
act() {
  if [ "$DRY" = 1 ]; then log "dry-run: $*"; else "$@" >/dev/null 2>&1 || log "step failed (continuing): $*"; fi
}
# only pgrep's "nothing matched" means idle: a missing or failing pgrep must not look like it
busy() {
  pgrep -f 'Runner.Worker' >/dev/null 2>&1
  [ $? -ne 1 ]
}
# true when $1 is a directory that really lies inside a runner dir
ours() {
  real=$(cd "$1" 2>/dev/null && pwd -P) || return 1
  case "$real" in "$BASE_REAL"/actions-runner-*/?*) return 0 ;; esac
  log "refusing $1: it resolves to $real, outside the runner dirs"
  return 1
}
# the guard every delete passes: asked again each time, since a job can start mid-run
may_delete() { [ -d "$1" ] && ours "$1" && { [ "$DRY" = 1 ] || ! busy; }; }
# delete files older than N days under a dir, then its empty directories
prune_old() { # dir days
  may_delete "$1" || return 0
  if [ "$DRY" = 1 ]; then
    n=$(find "$real" -type f -mtime +"$2" 2>/dev/null | wc -l | tr -d ' ')
    log "dry-run: would delete $n file(s) older than $2d under $1"
  else
    find "$real" -type f -mtime +"$2" -delete 2>/dev/null
    find "$real" -mindepth 1 -type d -empty -delete 2>/dev/null
  fi
}
drop() { # dir: remove it whole; the rename first makes it vanish at once for a job that starts now
  may_delete "$1" || return 0
  if [ "$DRY" = 1 ]; then log "dry-run: would remove $1 ($(du -sk "$real" 2>/dev/null | awk '{printf "%.1f GB", $1 / 1048576}'))"; return 0; fi
  mv "$real" "$real.trash.$$" 2>/dev/null || { log "step failed (continuing): move $1"; return 0; }
  rm -rf "$real.trash.$$" || log "step failed (continuing): remove $real.trash.$$"
}
# what an interrupted run left behind
sweep() { # runner dir
  [ "$DRY" = 1 ] || find "$1" -maxdepth 6 -name '*.trash.[0-9]*' -prune -exec rm -rf {} + 2>/dev/null
}
# unpacked crates without a manifest are broken and cargo does not unpack them again: remove, cargo will
heal() { # runner dir
  for c in "$1"/.cargo/registry/src/*/*; do
    [ -d "$c" ] && [ ! -f "$c/Cargo.toml" ] || continue
    log "broken crate source: $c"
    drop "$c"
  done
}
unused() { # dir days: true when it was read in full and nothing in it was written for that long
  [ -d "$1" ] && recent=$(find "$1/" -type f -mtime -"$2" 2>/dev/null) && [ -z "$recent" ]
}
target_dir() { # runner dir -> its CARGO_TARGET_DIR from .env, else <dir>/target
  t=$(sed -n 's/^CARGO_TARGET_DIR=//p' "$1/.env" 2>/dev/null | tail -1 | tr -d "\"'")
  [ -n "$t" ] && echo "$t" || echo "$1/target"
}

BASE_REAL=$(cd "$RUNNER_BASE" 2>/dev/null && pwd -P) || { log "runner base $RUNNER_BASE does not exist"; exit 1; }
if [ -n "$LOG" ]; then exec >>"$LOG" 2>&1; fi

before=$(pct)
[ "$before" -lt "$RUN_IF" ] && exit 0
log "start: $RUNNER_BASE at ${before}% ($(free_gb) GB free), warn ${WARN}% hard ${HARD}%$([ "$DRY" = 1 ] && echo ', dry-run')"

# ---- always -----------------------------------------------------------------
if command -v docker >/dev/null 2>&1 && docker info >/dev/null 2>&1; then
  act docker container prune -f --filter until=24h
  act docker image prune -af --filter until=72h
  # the flag was --keep-storage until Docker 29, which renamed it
  if docker builder prune --help 2>&1 | grep -q reserved-space; then keep=--reserved-space; else keep=--keep-storage; fi
  act docker builder prune -f --filter until=24h "$keep" 10GB
fi
if [ "$OS" = Linux ]; then
  command -v apt-get >/dev/null 2>&1 && act apt-get clean
  command -v journalctl >/dev/null 2>&1 && act journalctl --vacuum-size=200M
fi
for d in "$RUNNER_BASE"/actions-runner-*; do
  [ -d "$d/_diag" ] && [ "$DRY" = 0 ] && ours "$d/_diag" && find "$real" -type f -name '*.log' -mtime +14 -delete 2>/dev/null
done

# ---- idle only --------------------------------------------------------------
if busy; then
  now=$(pct)
  log "a job is running: file cleanup skipped"
  if [ "$now" -ge "$HARD" ]; then log "WARNING: ${now}% used and a job is running: nothing more can be freed now"; exit 2; fi
  log "done: ${before}% -> ${now}%"
  exit 0
fi

for d in "$RUNNER_BASE"/actions-runner-*; do
  [ -d "$d" ] || continue
  sweep "$d"
  prune_old "$d/_work/_temp" 1
  heal "$d"
  t=$(target_dir "$d")
  if may_delete "$t"; then
    if [ "$DRY" = 1 ]; then log "dry-run: would remove cargo incremental dirs older than 3d under $t"
    else find "$real" -maxdepth 3 -type d -name incremental -mtime +3 -prune -exec rm -rf {} + 2>/dev/null; fi
  fi
done

# ---- over WARN: stale build output ------------------------------------------
if [ "$(pct)" -ge "$WARN" ]; then
  log "at $(pct)%: removing stale build output"
  for d in "$RUNNER_BASE"/actions-runner-*; do
    [ -d "$d" ] || continue
    t=$(target_dir "$d")
    unused "$t" 7 && drop "$t"
    # .crate files carry their download time, and each one is whole: age is safe here
    prune_old "$d/.cargo/registry/cache" 30
    drop "$d/.cargo/registry/src"
  done
fi

# ---- over HARD: everything that can be rebuilt ------------------------------
if [ "$(pct)" -ge "$HARD" ]; then
  log "at $(pct)%: emptying target dirs and registries (the next builds are cold)"
  for d in "$RUNNER_BASE"/actions-runner-*; do
    [ -d "$d" ] || continue
    drop "$(target_dir "$d")"
    drop "$d/.cargo/registry"
    for x in "$d"/_work/_temp/*; do drop "$x"; done
  done
  # -a removes images and containers a job that just started may be about to use
  if ! busy && command -v docker >/dev/null 2>&1 && docker info >/dev/null 2>&1; then
    act docker system prune -af
    act docker builder prune -af
  fi
fi

after=$(pct)
log "done: ${before}% -> ${after}% ($(free_gb) GB free)"
[ "$after" -ge "$HARD" ] && { log "WARNING: still at ${after}%: the disk is too small or something else fills it (du -xh --max-depth=2 /)"; exit 2; }
exit 0
