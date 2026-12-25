#!/usr/bin/env awk

# Takes -v warnText and lines. Gives, on standard error, one warning of the spawn proxy that holds warnText and the first line that opens with the mark ⛔.
index( $0, "⛔" ) == 1 && ! warnedOnce { print "⚠️ WARNING: --intern-op-agent-spawn-proxy: " warnText " " $0 > "/dev/stderr" ; warnedOnce = 1 ; }
