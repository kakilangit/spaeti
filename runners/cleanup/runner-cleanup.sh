#!/bin/sh
# runner-cleanup.sh: keep a self-hosted GitHub Actions runner host (Debian VM or macOS) from filling its disk.
# POSIX sh, Linux and macOS. Run by cron (see Makefile); safe to run by hand:  runner-cleanup.sh [--dry-run]
#
# Tiers, each only when it is safe:
#   always      docker: stopped containers >24h, unused images >72h, build cache over 10 GB; apt cache and journal (Linux); runner _diag logs >14d
#   idle        no job running (no Runner.Worker): runner _work/_temp >1d, cargo incremental dirs >3d
#   >= WARN %   idle: unpacked registry sources, downloaded .crate files older than 30d, target dirs unused for 7d
#   >= HARD %   idle: whole cargo target dirs and registries, docker system prune -a, build cache -a
# Never delete single files inside a tree cargo manages (registry/src, target): cargo unpacks crates with a 2006
# mtime, so an age test empties fresh crates, keeps their .cargo-ok marker, and every later build fails with
# "failed to find <crate> in path source". Such trees go whole, moved aside first so a new job never sees half.
# A running job is never touched; at HARD with a job running it says so and exits 2. Volumes and the runners themselves are never touched.
# Env: RUNNER_BASE (dir holding actions-runner-*), CLEAN_WARN_PCT=80, CLEAN_HARD_PCT=92, RUN_IF_PCT (do nothing below this use), CLEAN_LOG.
set -u

DRY=0
[ "${1:-}" = "--dry-run" ] && DRY=1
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
busy() { pgrep -f 'Runner.Worker' >/dev/null 2>&1; }
# delete files older than N days under a dir, then its empty directories
prune_old() { # dir days
  [ -d "$1" ] || return 0
  if [ "$DRY" = 1 ]; then
    n=$(find "$1" -type f -mtime +"$2" 2>/dev/null | wc -l | tr -d ' ')
    log "dry-run: would delete $n file(s) older than $2d under $1"
  else
    find "$1" -type f -mtime +"$2" -delete 2>/dev/null
    find "$1" -mindepth 1 -type d -empty -delete 2>/dev/null
  fi
}
wipe() { # dir: remove the contents, keep the dir
  [ -d "$1" ] || return 0
  if [ "$DRY" = 1 ]; then log "dry-run: would empty $1 ($(du -sk "$1" 2>/dev/null | awk '{printf "%.1f GB", $1 / 1048576}'))"
  else find "$1" -mindepth 1 -maxdepth 1 -exec rm -rf {} + 2>/dev/null; fi
}
drop() { # dir: remove it whole; the rename first makes it vanish at once for a job that starts now
  [ -d "$1" ] || return 0
  if [ "$DRY" = 1 ]; then log "dry-run: would remove $1"; return 0; fi
  if mv "$1" "$1.trash.$$" 2>/dev/null; then rm -rf "$1.trash.$$" 2>/dev/null; else log "step failed (continuing): move $1"; fi
}
# unpacked crates without a manifest are broken and cargo does not unpack them again: remove, cargo will
heal() { # runner dir
  for c in "$1"/.cargo/registry/src/*/*; do
    [ -d "$c" ] && [ ! -f "$c/Cargo.toml" ] || continue
    log "broken crate source: $c"
    drop "$c"
  done
}
unused() { # dir days: true when nothing in it was written for that long
  [ -d "$1" ] && [ -z "$(find "$1" -type f -mtime -"$2" 2>/dev/null | head -n 1)" ]
}
target_dir() { # runner dir -> its CARGO_TARGET_DIR from .env, else <dir>/target
  t=$(sed -n 's/^CARGO_TARGET_DIR=//p' "$1/.env" 2>/dev/null | tail -1 | tr -d "\"'")
  [ -n "$t" ] && echo "$t" || echo "$1/target"
}
# only ever touch paths inside the runner base: a bad .env must not point rm at /
inside() { case "$1" in "$RUNNER_BASE"/*) return 0 ;; *) return 1 ;; esac; }

[ -d "$RUNNER_BASE" ] || { log "runner base $RUNNER_BASE does not exist"; exit 1; }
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
  [ -d "$d/_diag" ] && [ "$DRY" = 0 ] && find "$d/_diag" -type f -name '*.log' -mtime +14 -delete 2>/dev/null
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
  [ -d "$d/_work/_temp" ] && prune_old "$d/_work/_temp" 1
  heal "$d"
  t=$(target_dir "$d")
  inside "$t" || { log "skipping $d: target dir $t is outside $RUNNER_BASE"; continue; }
  if [ -d "$t" ]; then
    if [ "$DRY" = 1 ]; then log "dry-run: would remove cargo incremental dirs older than 3d under $t"
    else find "$t" -maxdepth 3 -type d -name incremental -mtime +3 -prune -exec rm -rf {} + 2>/dev/null; fi
  fi
done

# ---- over WARN: stale build output ------------------------------------------
if [ "$(pct)" -ge "$WARN" ]; then
  log "at $(pct)%: removing stale build output"
  for d in "$RUNNER_BASE"/actions-runner-*; do
    [ -d "$d" ] || continue
    t=$(target_dir "$d")
    inside "$t" && unused "$t" 7 && drop "$t"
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
    t=$(target_dir "$d")
    inside "$t" && wipe "$t"
    wipe "$d/.cargo/registry"
    wipe "$d/_work/_temp"
  done
  if command -v docker >/dev/null 2>&1 && docker info >/dev/null 2>&1; then
    act docker system prune -af
    act docker builder prune -af
  fi
fi

after=$(pct)
log "done: ${before}% -> ${after}% ($(free_gb) GB free)"
[ "$after" -ge "$HARD" ] && { log "WARNING: still at ${after}%: the disk is too small or something else fills it (du -xh --max-depth=2 /)"; exit 2; }
exit 0
