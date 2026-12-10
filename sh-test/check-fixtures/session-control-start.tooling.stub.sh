#!/bin/sh
## Takes any arguments, with RIG_TMP: says in stand-in.<pid> what it was started with, speaks once on each output, then waits.
rigSay="$RIG_TMP/stand-in.$$"
{
	printf 'args: %s\n' "$*"
	env | LC_ALL=C grep -E '^(MDAT_SPAWN_[A-Z_]*|MDAT_SESSION_ID|MDAT_SESSION_THREAD|MDAT_CONVERSATION_THREADS|harnessSessionId|harnessAgent|CLAUDE_CODE_SESSION_ID)=' | sed 's/^/env: /'
	env | LC_ALL=C grep -E '^(MMDAPP|RIG_KEPT)=' | sed -e 's/=.*$//' -e 's/^/kept: /'
	for rigFd in 5 9 ; do ( : >&"$rigFd" ) 2> /dev/null && printf 'descriptor %s: open\n' "$rigFd" || printf 'descriptor %s: closed\n' "$rigFd" ; done
	[ /dev/fd/0 -ef /dev/null ] && printf 'input: /dev/null\n' || printf 'input: other\n'
} > "$rigSay"
echo "the stand-in $$ speaks on its output"
echo "the stand-in $$ speaks on its errors" >&2
exec sleep 600
