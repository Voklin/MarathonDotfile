#!/usr/bin/env bash
set -euo pipefail

# Emit synchronized kernel CPU total ticks, per-PID CPU ticks (utime+stime), and process metadata.
awk '/^cpu / { t = 0; for (i = 2; i <= NF; i++) t += $i; printf "TOT %s\n", t; exit }' /proc/stat

awk '
{
    line = $0
    rp = match(line, /\) [^)]*$/)
    if (rp == 0) next
    pid = substr(line, 1, index(line, " (") - 1)
    rest = substr(line, rp + 2)
    n = split(rest, a, " ")
    if (n >= 13) {
        ticks = (a[12] + 0) + (a[13] + 0)
        printf "T %s %s\n", pid, ticks
    }
}
' /proc/[0-9]*/stat 2>/dev/null || true

ps -eo pid=,user=,stat=,nlwp=,%mem=,rss=,etime=,comm=,args= 2>/dev/null | awk '{ printf "P %s\n", $0 }'
