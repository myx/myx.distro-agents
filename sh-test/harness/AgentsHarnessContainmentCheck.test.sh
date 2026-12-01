#!/usr/bin/env bash
## Behavioural check on access-root containment, in BOTH polarities. A parse
## check and a structural check cannot see behaviour: a change that
## canonicalised the candidate path but not the roots passed both and still
## broke `--access-root <symlink>`. This exercises the real function PAIR --
## the defect lived in their composition -- against a real symlink fixture,
## offline: no host, no network, no credential.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHarness="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib/harness/AgentsUniversalHarness.sh"
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-harness-text.include.sh" || exit 1
[ -f "$rigHarness" ] || { echo "⛔ ERROR: harness not found at the origin this workspace resolves: $rigHarness" >&2 ; exit 1 ; }

rigExtract(){
	LC_ALL=C awk -v fnName="$1" '
		$0 ~ "^" fnName "\\(\\)\\{" { inFn=1 ; }
		inFn { print ; }
		inFn && /^\}/ { exit ; }
	' <( rigHarnessCat )
}
## Refusing to report is this block's whole job. A guard naming only one of the
## two functions let a rename through and printed PASS lines for a run that
## tested nothing; and a name is not a function, so `type -t` below is the only
## test that asks bash what it actually ended up with.
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}

## A definition, not a fragment: opens with the name asked for and closes on the
## column-0 brace rigExtract stops at.
rigBraceTail=$'\n}'
rigRequireWhole(){ ## name, extracted source
	case "$2" in
		"$1"'(){'*) ;;
		*) rigRefuse "could not extract $1 from $rigHarness" ;;
	esac
	case "$2" in
		*"$rigBraceTail") ;;
		*) rigRefuse "extracted $1 stops before its closing brace -- a fragment, not a definition" ;;
	esac
}

rigResolveDirSrc="$( rigExtract AgentsHarnessResolveDir )"
rigPathAllowedSrc="$( rigExtract AgentsHarnessPathAllowed )"
rigRequireWhole AgentsHarnessResolveDir "$rigResolveDirSrc"
rigRequireWhole AgentsHarnessPathAllowed "$rigPathAllowedSrc"

## rigRun supplies the root through $harnessRoots, the name the harness reads
## it from; renaming that in the harness lands here as well as in the self-check.
case "$rigPathAllowedSrc" in
	*harnessRoots*) ;;
	*) rigRefuse "the extracted AgentsHarnessPathAllowed no longer reads \$harnessRoots, which is the name this rig supplies the roots under" ;;
esac

rigSrc="$rigResolveDirSrc"$'\n'"$rigPathAllowedSrc"
eval "$rigSrc" || rigRefuse "the extracted source did not evaluate"

## Only bash can say whether what was eval'd is callable; the guards above exist
## to name WHICH way the extraction went wrong.
for rigFn in AgentsHarnessResolveDir AgentsHarnessPathAllowed ; do
	[ "$( type -t "$rigFn" 2>/dev/null )" = function ] || rigRefuse "$rigFn is not a function after evaluating the extracted source"
done

. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsHarnessContainmentCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/real" "$rigTmp/outside"
echo MARKER > "$rigTmp/real/target.txt"
echo SECRET > "$rigTmp/outside/secret.txt"
ln -s real "$rigTmp/link"

rigFails=0
rigRun(){ ## root, path, expected
	AgentsHarnessResolveDir "$1" rigRootReal
	harnessRoots="$rigRootReal"
	if AgentsHarnessPathAllowed "$2" ; then rigGot=ALLOW ; else rigGot=REFUSE ; fi
	if [ "$rigGot" = "$3" ] ; then
		printf '  PASS  %-6s  root=%-12s path=%s\n' "$rigGot" "${1#$rigTmp/}" "${2#$rigTmp/}"
	else
		printf '  FAIL  got=%-6s want=%-6s root=%-12s path=%s\n' "$rigGot" "$3" "${1#$rigTmp/}" "${2#$rigTmp/}"
		rigFails=$(( rigFails + 1 ))
	fi
}

echo "-- MUST ALLOW (a refusal here locks an agent out of its own grant) --"
rigRun "$rigTmp/real" "$rigTmp/real/target.txt" ALLOW
rigRun "$rigTmp/link" "$rigTmp/link/target.txt" ALLOW
rigRun "$rigTmp/link" "$rigTmp/real/target.txt" ALLOW
rigRun "$rigTmp/real" "$rigTmp/link/target.txt" ALLOW
rigRun "$rigTmp/real" "$rigTmp/real" ALLOW
echo "-- MUST REFUSE (an allow here is an escape) --"
rigRun "$rigTmp/real" "/" REFUSE
rigRun "$rigTmp/real" "/etc/passwd" REFUSE
rigRun "$rigTmp/real" "$rigTmp" REFUSE
rigRun "$rigTmp/real" "$rigTmp/outside/secret.txt" REFUSE
rigRun "$rigTmp/real" "$rigTmp/real/../outside/secret.txt" REFUSE
rigRun "$rigTmp/real" "relative/path" REFUSE
rigRun "$rigTmp/real" "" REFUSE

## Several roots, one a line, as the harness holds them; a root is never a prefix of a name, only of a path.
rigRunRoots(){ ## roots (one a line), path, expected
	harnessRoots="$1"
	if AgentsHarnessPathAllowed "$2" ; then rigGot=ALLOW ; else rigGot=REFUSE ; fi
	if [ "$rigGot" = "$3" ] ; then
		printf '  PASS  %-6s  roots=%s path=%s\n' "$rigGot" "$( printf '%s' "$1" | LC_ALL=C tr '\n' ',' )" "${2#$rigTmp/}"
	else
		printf '  FAIL  got=%-6s want=%-6s roots=%s path=%s\n' "$rigGot" "$3" "$( printf '%s' "$1" | LC_ALL=C tr '\n' ',' )" "${2#$rigTmp/}"
		rigFails=$(( rigFails + 1 ))
	fi
}
AgentsHarnessResolveDir "$rigTmp/real" rigRootReal
AgentsHarnessResolveDir "$rigTmp/outside" rigOutsideReal
echo "-- SEVERAL ROOTS --"
rigRunRoots "$rigOutsideReal"$'\n'"$rigRootReal" "$rigTmp/real/target.txt" ALLOW
rigRunRoots "$rigOutsideReal"$'\n\n'"$rigRootReal"$'\n' "$rigTmp/real" ALLOW
rigRunRoots "${rigRootReal%l}"$'\n'"$rigOutsideReal" "$rigTmp/real/target.txt" REFUSE
rigRunRoots "$rigRootReal/target.txt/" "$rigTmp/real/target.txt" REFUSE
## A path check writes no file: under bash 3.2 a here-string is a file, which a file size limit of nothing refuses.
echo "-- MUST ALLOW WITH NO FILE WRITTEN --"
rigGot="$( ulimit -f 0 ; trap '' XFSZ ; harnessRoots="$rigOutsideReal"$'\n'"$rigRootReal" ; if AgentsHarnessPathAllowed "$rigTmp/real/target.txt" ; then echo ALLOW ; else echo REFUSE ; fi )"
if [ "$rigGot" = ALLOW ] ; then
	printf '  PASS  ALLOW   with no file written\n'
else
	printf '  FAIL  got=%-6s want=ALLOW  with no file written\n' "$rigGot" ; rigFails=$(( rigFails + 1 ))
fi

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ CONTAINMENT CHECK FAILED: $rigFails case(s)" >&2 ; exit 1
fi
echo "CONTAINMENT: OK (both polarities)"
