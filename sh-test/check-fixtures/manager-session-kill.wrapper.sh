#!/usr/bin/env bash
## AgentsManagerSessionKillCheck's console wrapper: it lists itself as a run of the id, then calls the operation, which
## must not signal its caller. Takes: the dispatcher, and RIG_TMP in the environment. Gives: out, err, wrapper.said there.
printf '%s %s %s\n' "$$" "$( LC_ALL=C "$RIG_TMP/bin/ps.real" -o lstart= -p $$ | LC_ALL=C awk 'NF { $1 = $1 ; gsub( / /, "_" ) ; print ; exit ; }' )" "bash -c the-console-wrapper --manager-session-kill --session-id run-w" >> "$RIG_TMP/ps.list"
wrapperRc=0
bash "$1" --manager-session-kill --session-id run-w > "$RIG_TMP/out" 2> "$RIG_TMP/err" || wrapperRc=$?
echo "rc $wrapperRc" > "$RIG_TMP/wrapper.said"
