#!/usr/bin/env awk

# Takes the rows of the kept spawned-sessions rendering. Gives the session id of each row that is running, or remote and unclosed, once each, a word at a time, each followed by a space.
NF == 13 && $2 != "-" && ( $12 == "running" || ( $12 == "remote" && $13 == "unclosed" ) ) && ! seenSession[$2]++ { printf "%s ", $2 ; }
