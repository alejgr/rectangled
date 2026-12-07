#!/bin/sh
set -eu

binary=$1
limit_bytes=${BENCH_MAX_BYTES:-2000000}
limit_rss=${BENCH_MAX_RSS_KIB:-20480}
limit_cpu=${BENCH_MAX_CPU:-0}
samples=${BENCH_SAMPLES:-3}
interval=${BENCH_INTERVAL:-2}
bytes=$(stat -f %z "$binary")
printf 'Binary size: %s bytes (limit %s)\n' "$bytes" "$limit_bytes"
[ "$bytes" -le "$limit_bytes" ] || exit 1
[ "${BENCH_SIZE_ONLY:-0}" != 1 ] || exit 0

if [ -n "${BENCH_PID:-}" ]; then
    pid=$BENCH_PID
    case "$pid" in *[!0-9]*|0) printf 'BENCH_PID must be a positive numeric PID.\n' >&2; exit 1 ;; esac
else
    "$binary" &
    pid=$!
    trap 'kill -TERM "$pid" 2>/dev/null || true; wait "$pid" 2>/dev/null || true' EXIT
fi
trap 'exit 130' INT
trap 'exit 143' TERM
i=0
while [ "$i" -lt "$samples" ]; do
    sleep "$interval"
    if ! kill -0 "$pid" 2>/dev/null; then
        printf 'Daemon exited before sampling. Check the service status and Accessibility permission.\n' >&2
        exit 1
    fi
    if ! ps -o rss=,%cpu= -p "$pid" | awk -v rss="$limit_rss" -v cpu="$limit_cpu" '
        NF == 2 { printf "Idle RSS: %d KiB; CPU: %.1f%%\n", $1, $2; found = 1; valid = $1 <= rss && $2 <= cpu }
        END { if (!found || !valid) exit 1 }
    '; then
        printf 'Idle sample exceeded the benchmark limits or was unavailable.\n' >&2
        exit 1
    fi
    i=$((i + 1))
done
