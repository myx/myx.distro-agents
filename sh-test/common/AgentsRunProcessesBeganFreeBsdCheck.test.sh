#!/usr/bin/env bash
## Behavioural check: AgentsToolsRunProcessesBegan reads its columns on a FreeBSD-shaped `ps`, which takes one column from
## a comma-joined `-o a=,b=,c=` list, so every column is given as its own `-o`. Held, against a `ps` stub of this check's own:
##   1. the process given comes back as `<pid> <start>`, its start read from lstart
##   2. no `ps -o` in the package joins empty-header columns with commas
## Offline, and with no rig folder: the stub is a shell function.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
## The stub answers as FreeBSD does: a comma-joined -o list yields its first column only.
ps(){
	local cols="" pids="" pid col line
	while [ $# -gt 0 ] ; do
		case "$1" in
			-o) case "$2" in *=,*) cols="${cols}${2%%=,*} " ;; *) cols="${cols}${2%=} " ;; esac ; shift 2 ;;
			-p) pids="$2" ; shift 2 ;;
			*) shift ;;
		esac
	done
	for pid in ${pids//,/ } ; do
		line=""
		for col in $cols ; do
			case "$col" in pid) line="$line $pid" ;; stat) line="$line Ss" ;; lstart) line="$line Mon Dec  7 00:00:00 2026" ;; esac
		done
		echo "$line"
	done
}
rigFail=0
. "$rigPackage/sh-lib/run/AgentsTools.RunProcessesBegan.decl.include"
rigOut="$( echo 4242 | AgentsToolsRunProcessesBegan )"
if [ "$rigOut" = "4242 Mon_Dec_7_00:00:00_2026" ] ; then
	echo "✅ 1. the start is read on a FreeBSD-shaped ps: $rigOut"
else
	echo "❌ 1. the start is not read on a FreeBSD-shaped ps: '$rigOut'" ; rigFail=1
fi
rigJoined="$( grep -rnE 'ps .*-o [a-z]+=,' "$rigPackage/sh-lib" )"
if [ -z "$rigJoined" ] ; then
	echo "✅ 2. no comma-joined empty-header ps -o in sh-lib"
else
	echo "❌ 2. comma-joined empty-header ps -o remain:" ; echo "$rigJoined" | head -5 ; rigFail=1
fi
exit "$rigFail"
