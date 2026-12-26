#!/usr/bin/env awk

# Takes `<pid> <parent pid>` lines, the process list, with -v rootPid.
# Gives rootPid and every process under it, one pid a line, level by level, each parent ahead of its children.
{ underList[$2] = underList[$2] " " $1 ; }
END { queueText = rootPid ; while ( queueText != "" ) { queueCount = split( queueText, nowList, " " ) ; queueText = "" ; for ( queueAt = 1 ; queueAt <= queueCount ; queueAt++ ) { print nowList[queueAt] ; queueText = queueText underList[nowList[queueAt]] ; } ; } ; }
