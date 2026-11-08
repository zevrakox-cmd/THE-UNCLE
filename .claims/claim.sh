#!/usr/bin/env bash
# Atomic per-file edit claims for a workspace with no git.
# POSIX noclobber (>) is the atomic primitive: a second creator fails.
# Usage:
#   claim.sh claim   <rel/path> <agent-id> "<intent>"
#   claim.sh check   <rel/path>
#   claim.sh release <rel/path> <agent-id>
#   claim.sh list
# Exit codes: 0 ok, 1 already claimed by someone else, 2 not claimed by you,
#             3 unclaimed, 4 stale-claim takeover recorded.
set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CDIR="$ROOT/.claims"
STALE_SEC="${CLAIM_STALE_SEC:-900}"   # 15 min
mkdir -p "$CDIR"

key() { printf '%s' "$1" | tr '/ ' '__' | tr -cd 'A-Za-z0-9._-' ; }

age_of() {
  local now mtime
  now=$(date +%s)
  mtime=$(stat -c %Y "$1" 2>/dev/null || echo 0)
  echo $(( now - mtime ))
}

cmd="${1:-}"; path="${2:-}"

case "$cmd" in
  claim)
    agent="${3:-anonymous}"; intent="${4:-}"
    f="$CDIR/$(key "$path").claim"
    if [ -e "$f" ]; then
      owner=$(sed -n 's/^agent=//p' "$f" | head -1)
      a=$(age_of "$f")
      if [ "$owner" = "$agent" ]; then
        touch "$f"; echo "RENEWED $path by $agent (was ${a}s old)"; exit 0
      fi
      if [ "$a" -gt "$STALE_SEC" ]; then
        { echo "agent=$agent"; echo "path=$path"; echo "intent=$intent";
          echo "ts=$(date -Iseconds)"; echo "took_over_from=$owner";
          echo "took_over_age_s=$a"; } > "$f".tmp && mv -f "$f".tmp "$f"
        echo "STALE-TAKEOVER $path from '$owner' (claim was ${a}s old) by $agent"
        exit 4
      fi
      echo "HELD $path by '$owner' (${a}s old) — do not edit. Intent recorded: $(sed -n 's/^intent=//p' "$f" | head -1)"
      exit 1
    fi
    { echo "agent=$agent"; echo "path=$path"; echo "intent=$intent"; echo "ts=$(date -Iseconds)"; } > "$f" 2>/dev/null || {
      echo "RACE $path was claimed concurrently — re-check"; exit 1; }
    echo "CLAIMED $path by $agent"
    exit 0
    ;;
  check)
    f="$CDIR/$(key "$path").claim"
    [ -e "$f" ] || { echo "FREE $path"; exit 3; }
    owner=$(sed -n 's/^agent=//p' "$f" | head -1)
    echo "HELD $path by '$owner' age=$(age_of "$f")s intent=$(sed -n 's/^intent=//p' "$f" | head -1)"
    exit 0
    ;;
  release)
    agent="${3:-anonymous}"
    f="$CDIR/$(key "$path").claim"
    [ -e "$f" ] || { echo "NOTHING $path"; exit 3; }
    owner=$(sed -n 's/^agent=//p' "$f" | head -1)
    if [ "$owner" != "$agent" ]; then
      echo "NOT-YOURS $path held by '$owner' — refusing to release"; exit 2
    fi
    rm -f "$f"; echo "RELEASED $path by $agent"; exit 0
    ;;
  list)
    n=0
    for f in "$CDIR"/*.claim; do
      [ -e "$f" ] || continue
      n=$((n+1))
      printf '%-14s %-46s %ss  %s\n' \
        "$(sed -n 's/^agent=//p' "$f" | head -1)" \
        "$(sed -n 's/^path=//p' "$f" | head -1)" \
        "$(age_of "$f")" \
        "$(sed -n 's/^intent=//p' "$f" | head -1)"
    done
    echo "($n active claim(s))"
    exit 0
    ;;
  *)
    echo "usage: claim.sh {claim|check|release} <path> [agent] [intent] | list"
    exit 64
    ;;
esac
