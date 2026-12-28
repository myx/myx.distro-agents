#!/usr/bin/env bash
## Behavioural check that the shared tooling context stops Python from writing bytecode caches beside source modules.
## Held: an import without the context writes __pycache__, while the same import after AgentsContext.decl.include writes none.
## Offline: one module in this check's own temp tree; no source file is changed.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigContext="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.decl.include"
[ -f "$rigContext" ] || { echo "⛔ ERROR: AgentsContext.decl.include is missing from the origin: $rigContext" >&2 ; exit 1 ; }
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsPythonBytecodeCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		rigPassCount=$(( rigPassCount + 1 ))
	else
		rigFailCount=$(( rigFailCount + 1 ))
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3"
	fi
}
rigImport(){ ## name, shared-context(yes|no) -- one fresh Python import, then its rc and whether it wrote a cache
	local rigDir="$rigTmp/$1" rigRc=0
	mkdir -p "$rigDir"
	printf 'value = 1\n' > "$rigDir/rig_bytecode_probe.py"
	if [ "$2" = yes ] ; then
		( unset PYTHONDONTWRITEBYTECODE
			export MMDAPP="$MMDAPP" MDLT_ORIGIN="$MDLT_ORIGIN" PYTHONPATH="$rigDir"
			. "$rigContext"
			python3 -c 'import rig_bytecode_probe' ) || rigRc=$?
	else
		( unset PYTHONDONTWRITEBYTECODE
			PYTHONPATH="$rigDir" python3 -c 'import rig_bytecode_probe' ) || rigRc=$?
	fi
	printf '%s:%s' "$rigRc" "$( [ -d "$rigDir/__pycache__" ] && printf wrote || printf none )"
}
rigAssert "control: the same import without the shared context writes bytecode" "$( rigImport control no )" "0:wrote"
rigAssert "the shared context makes the same import write no bytecode" "$( rigImport context yes )" "0:none"
if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ PYTHON BYTECODE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2
	exit 1
fi
printf 'PYTHON_BYTECODE: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
