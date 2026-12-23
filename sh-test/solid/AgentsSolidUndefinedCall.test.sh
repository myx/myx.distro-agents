#!/usr/bin/env bash
## Check on the `undefined-call` and `guard-name` classes of AgentsSolidContracts.py beside this check: a call to a package
## function runs only where its defining file is loaded on the call's own path. A load in a branch covers the calls in that
## branch alone, never a call after its `fi`, never a call in its sibling branch. A guarded load names the gate of its file,
## the file's main function named as the file, or a function named by its guarded code, and nothing else.
## The class is held on a constructed package, so the result is about the detector and never about the live tree.
## Held:
##   1. control: the scan reads a constructed package of code files
##   2. a call after the `fi` of the block that loads the file is a row
##   3. a call in the `else` of the block that loads the file is a row
##   4. a call a file-scope load precedes is no row
##   5. a call its own `type <Fn> || . <file>` guard precedes is no row

##   6. an awk program's `if ( … ) { … }` is no branch: the call after it in the same function is no row
##   7. a call to a name no file defines is a row, whatever the branch state
##   8. a guard that names the gate of its file is no row when its guarded code calls another function
##   9. a guard that names a function the guarded code calls is no row
##  10. a guard that names a function of its file that is neither the gate nor called is a row
##  11. a guard that names the gate of a `.fn.sh` file is no row, while its spare guard is a row
## Red on the detector before the undefined-call fix: rows 2, 3 and 7 missing. Red on the detector before the gate rule: assertion 8 fails
## with a guard-name row at the gate guard. Red on the detector before the `.fn.sh` gate tail: assertion 11 fails with a guard-name row
## at the gate guard. The same fixture under the fixed detector passes every assertion.
## Usage: AgentsSolidUndefinedCall.test.sh [<package root>]   (default: the package at $MDLT_ORIGIN). Offline: it writes
## nothing but its own rig.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
scanHere="$( cd "${BASH_SOURCE%/*}" && pwd )"
rigDetector="$scanHere/AgentsSolidContracts.py"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigDetector" ] || rigRefuse "the detector is not beside this check: $rigDetector"
. "$scanHere/../check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSolidUndefinedCallCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
[ -n "${RIG_KEEP:-}" ] || trap 'chmod -R u+w "$rigTmp" 2>/dev/null ; rm -rf -- "$rigTmp"' EXIT

## The constructed package: two callers whose load sits in a branch, one whose load is at file scope, one whose own
## guard loads, one whose `if` is an awk program's, and the file that defines every function they call.
rigPkg="$rigTmp/pkg"
mkdir -p "$rigPkg/sh-lib/fixture" "$rigPkg/sh-scripts" "$rigPkg/sh-test" || exit 1
cat > "$rigPkg/sh-lib/fixture/defs.include" <<'FIX'
AgentsFixtureLoadedWork(){ ## a function of another file, reached only through its own load
	echo "$1"
}
FIX
cat > "$rigPkg/sh-lib/fixture/branch-caller.include" <<'FIX'
AgentsFixtureBranchCaller(){ ## -- load in a block, call after its fi
	if [ -n "${1:-}" ] ; then
		type AgentsFixtureLoadedWork > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/fixture/defs.include"
		AgentsFixtureLoadedWork "$1"
	fi
	## The call below the block that loads its file, five lines under the guard.
	AgentsFixtureLoadedWork "after-the-fi"
}
FIX
cat > "$rigPkg/sh-lib/fixture/else-caller.include" <<'FIX'
AgentsFixtureElseCaller(){ ## -- load in a block, call in its else
	if [ -n "${1:-}" ] ; then
		type AgentsFixtureLoadedWork > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/fixture/defs.include"
		AgentsFixtureLoadedWork "$1"
	else
		## The else branch never ran the load above it.
		AgentsFixtureLoadedWork "in-the-else"
	fi
}
FIX
cat > "$rigPkg/sh-lib/fixture/covered-caller.include" <<'FIX'
type AgentsFixtureLoadedWork > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/fixture/defs.include"
AgentsFixtureCoveredCaller(){ ## -- a file-scope load before the call covers it
	AgentsFixtureLoadedWork "covered"
}
FIX
cat > "$rigPkg/sh-lib/fixture/guarded-caller.include" <<'FIX'
AgentsFixtureGuardedCaller(){ ## -- the call's own guard loads its file
	type AgentsFixtureLoadedWork > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/fixture/defs.include"
	AgentsFixtureLoadedWork "guarded"
}
FIX
cat > "$rigPkg/sh-lib/fixture/awk-caller.include" <<'FIX'
AgentsFixtureAwkCaller(){ ## -- an awk program's if is no branch of the shell
	if [ -n "${1:-}" ] ; then
		type AgentsFixtureLoadedWork > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/fixture/defs.include"
		awk 'BEGIN { if ( 1 ) { print "x" ; } else { print "y" ; } ; }'
		AgentsFixtureLoadedWork "$1"
	fi
	## Below the block. The awk program's if and else above it added no branch.
	AgentsFixtureLoadedWork "after-the-awk"
}
FIX
cat > "$rigPkg/sh-lib/fixture/nowhere-caller.include" <<'FIX'
AgentsFixtureNowhereCaller(){ ## -- a call to a name no file of the package defines
	AgentsFixtureDefinedNowhere "x"
}
FIX
## A file with a gate named as the file, a function its callers call, and a function nobody calls, and three callers that guard its load.
cat > "$rigPkg/sh-lib/fixture/AgentsFixture.Gated.decl.include" <<'FIX'
AgentsFixtureGated(){ ## -- the gate: the file's main function, named as the file
	echo "gate"
}
AgentsFixtureGatedWork(){ ## -- the function the callers call
	echo "$1"
}
AgentsFixtureGatedSpare(){ ## -- a function of the file that nothing here calls
	echo "spare"
}
FIX
cat > "$rigPkg/sh-lib/fixture/gate-guard-caller.include" <<'FIX'
AgentsFixtureGateGuardCaller(){ ## -- the guard names the gate, the code calls another function
	type AgentsFixtureGated > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/fixture/AgentsFixture.Gated.decl.include"
	AgentsFixtureGatedWork "by-gate"
}
FIX
cat > "$rigPkg/sh-lib/fixture/called-guard-caller.include" <<'FIX'
AgentsFixtureCalledGuardCaller(){ ## -- the guard names the function the code calls
	type AgentsFixtureGatedWork > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/fixture/AgentsFixture.Gated.decl.include"
	AgentsFixtureGatedWork "by-call"
}
FIX
cat > "$rigPkg/sh-lib/fixture/spare-guard-caller.include" <<'FIX'
AgentsFixtureSpareGuardCaller(){ ## -- the guard names a function that is neither the gate nor called
	type AgentsFixtureGatedSpare > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/fixture/AgentsFixture.Gated.decl.include"
	AgentsFixtureGatedWork "by-spare"
}
FIX
## A .fn.sh file with a gate named as the file, a function its callers call, and a function nobody calls, and two callers that guard its load.
cat > "$rigPkg/sh-scripts/AgentsFixtureFnGate.fn.sh" <<'FIX'
AgentsFixtureFnGate(){ ## -- the gate: the file's main function, named as the file
	echo "gate"
}
AgentsFixtureFnGateWork(){ ## -- the function the callers call
	echo "$1"
}
AgentsFixtureFnGateSpare(){ ## -- a function of the file that nothing here calls
	echo "spare"
}
FIX
cat > "$rigPkg/sh-lib/fixture/fn-gate-guard-caller.include" <<'FIX'
AgentsFixtureFnGateCaller(){ ## -- the guard names the gate of a .fn.sh file, the code calls another function
	type AgentsFixtureFnGate > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/AgentsFixtureFnGate.fn.sh"
	AgentsFixtureFnGateWork "by-gate"
}
FIX
cat > "$rigPkg/sh-lib/fixture/fn-spare-guard-caller.include" <<'FIX'
AgentsFixtureFnSpareCaller(){ ## -- the guard names a function that is neither the gate nor called
	type AgentsFixtureFnGateSpare > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/AgentsFixtureFnGate.fn.sh"
	AgentsFixtureFnGateWork "by-spare"
}
FIX

rigRows="$( cd "$rigPkg" && python3 -I "$rigDetector" "$rigPkg" )" || rigRefuse "the detector failed on $rigPkg"
rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigRowsAt(){ ## file:line, class -- the details of the rows of that class (default undefined-call) at that site, joined by `; `
	awk -F'\t' -v rowAt="$1" -v rowClass="${2:-undefined-call}" '$1 == rowClass && $2 == rowAt { printf "%s%s", rowSep, $3 ; rowSep = "; " ; }' <<< "$rigRows"
}

echo "-- 1. control: the scan reads a constructed package --"
rigAssert "control: the constructed package holds a file the scan read" \
	"$( [ -s "$rigPkg/sh-lib/fixture/branch-caller.include" ] && echo read )" read

echo "-- 2. a call after the fi of the block that loads its file is a row --"
rigAssert "the call after the fi is reported, naming its defining file" \
	"[$( rigRowsAt sh-lib/fixture/branch-caller.include:7 )]" "[AgentsFixtureLoadedWork of sh-lib/fixture/defs.include is not loaded on this path]"

echo "-- 3. a call in the else of the block that loads its file is a row --"
rigAssert "the call in the else is reported, naming its defining file" \
	"[$( rigRowsAt sh-lib/fixture/else-caller.include:7 )]" "[AgentsFixtureLoadedWork of sh-lib/fixture/defs.include is not loaded on this path]"

echo "-- 4. a call a file-scope load precedes is no row --"
rigAssert "no row at the covered call" "[$( rigRowsAt sh-lib/fixture/covered-caller.include:3 )]" "[]"

echo "-- 5. a call its own guard precedes is no row --"
rigAssert "no row at the guarded call" "[$( rigRowsAt sh-lib/fixture/guarded-caller.include:3 )]" "[]"

echo "-- 6. an awk program's if is no branch --"
rigAssert "one row, at the call below the block, and none inside the block after the awk program" \
	"[$( rigRowsAt sh-lib/fixture/awk-caller.include:8 )][$( rigRowsAt sh-lib/fixture/awk-caller.include:5 )]" \
	"[AgentsFixtureLoadedWork of sh-lib/fixture/defs.include is not loaded on this path][]"

echo "-- 7. a call to a name no file defines is a row --"
rigAssert "the undefined name is reported" \
	"[$( rigRowsAt sh-lib/fixture/nowhere-caller.include:2 )]" "[AgentsFixtureDefinedNowhere is defined nowhere]"

echo "-- 8. a guard that names the gate of its file is no row --"
rigAssert "no guard-name row at the gate guard" "[$( rigRowsAt sh-lib/fixture/gate-guard-caller.include:2 guard-name )]" "[]"

echo "-- 9. a guard that names a function the guarded code calls is no row --"
rigAssert "no guard-name row at the guard of the called function" "[$( rigRowsAt sh-lib/fixture/called-guard-caller.include:2 guard-name )]" "[]"

echo "-- 10. a guard that names a function that is neither the gate nor called is a row --"
rigAssert "the spare guard is reported, naming the function the code calls" \
	"[$( rigRowsAt sh-lib/fixture/spare-guard-caller.include:2 guard-name )]" \
	"[AgentsFixtureGatedSpare guards a load whose code calls AgentsFixtureGatedWork of sh-lib/fixture/AgentsFixture.Gated.decl.include]"

echo "-- 11. a guard that names the gate of a .fn.sh file is no row, while its spare guard is a row --"
rigAssert "the spare .fn.sh guard is reported and the .fn.sh gate guard is not" \
	"[$( rigRowsAt sh-lib/fixture/fn-spare-guard-caller.include:2 guard-name )][$( rigRowsAt sh-lib/fixture/fn-gate-guard-caller.include:2 guard-name )]" \
	"[AgentsFixtureFnGateSpare guards a load whose code calls AgentsFixtureFnGateWork of sh-scripts/AgentsFixtureFnGate.fn.sh][]"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ SOLID UNDEFINED-CALL CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'SOLID_UNDEFINED_CALL: OK (%d assertions, offline)\n' "$rigPassCount"
