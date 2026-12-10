#!/usr/bin/env bash
## AgentsManagerSessionKillCheck's stand-in CLI with a helper server, a tool command whose child ignores TERM, and a
## supervised member of its own. Takes: a folder, and rigStandSeconds and RIG_HOLD in the environment. Gives: one file
## a process there, holding its pid: server, tool, hung, supervisor, brought.
sleep "$rigStandSeconds" > /dev/null 2>&1 < /dev/null &
echo "$!" > "$1/server"
bash -c 'python3 -I -B "$RIG_HOLD" ignore-term-pid "$1" 14400 ; :' rig-tool "$1/hung" > /dev/null 2>&1 < /dev/null &
echo "$!" > "$1/tool"
bash -c 'sleep "$rigStandSeconds" > /dev/null 2>&1 < /dev/null & echo "$!" > "$1" ; wait' rig-supervisor "$1/brought" > /dev/null 2>&1 < /dev/null &
echo "$!" > "$1/supervisor"
wait
