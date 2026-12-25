#!/usr/bin/env bash
## Static and behavioural check of the load guards. A guard `type F || . X` stops reloading X only where X defines F, itself or through
## a file X loads at its top level. A guard naming a function that X does not define reloads X on every pass, and the call after it
## finds nothing. Held:
##   1. every guard in sh-lib and sh-scripts names a function its file defines, itself or through its top-level loads
##   2. no file names AgentsToolsRegistryFile: a registry's path is written where it is used
##   3. --intern-context-show answers: the function its guard names is defined
## Red before the change: the context show's file defined no function, and the registry path had a helper.
## Offline: reads the package tree, and runs one read-only operation.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPkg="$MDLT_ORIGIN/myx/myx.distro-agents"
rigPass=0 ; rigFail=0
rigAssert(){ ## what, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 )) ; fi
}

echo "-- 1. every guard names a function its file defines --"
rigUndefined="$( cd "$rigPkg" && find sh-lib sh-scripts -type f \( -name '*.include' -o -name '*.sh' \) -print | LC_ALL=C sort | LC_ALL=C xargs awk '
	FNR == 1 { fileName = FILENAME ; fileSet[ fileName ] = 1 ; }
	match( $0, /^[ \t]*[A-Za-z_][A-Za-z0-9_]*\(\)/ ) { nameText = substr( $0, RSTART, RLENGTH ) ; sub( /^[ \t]*/, "", nameText ) ; sub( /\(\)$/, "", nameText ) ; defineSet[ fileName SUBSEP nameText ] = 1 ; }
	/^(type [A-Za-z_][A-Za-z0-9_]* > \/dev\/null 2>&1 \|\| )?\. "\$MDLT_ORIGIN\/myx\/myx\.distro-agents\/sh-lib\// {
		targetPath = $0 ; sub( /^.*\/myx\.distro-agents\//, "", targetPath ) ; sub( /".*$/, "", targetPath ) ; loadList[ fileName, ++loadCount[ fileName ] ] = targetPath ;
	}
	match( $0, /type [A-Za-z_][A-Za-z0-9_]* > \/dev\/null 2>&1 \|\| \. "\$MDLT_ORIGIN\/myx\/myx\.distro-agents\/sh-lib\/[^"]+"/ ) {
		guardText = substr( $0, RSTART, RLENGTH ) ; nameText = guardText ; sub( /^type /, "", nameText ) ; sub( / .*$/, "", nameText ) ;
		targetPath = guardText ; sub( /^.*\/myx\.distro-agents\//, "", targetPath ) ; sub( /"$/, "", targetPath ) ;
		guardList[ ++guardCount ] = fileName " " nameText " " targetPath ;
	}
	function isReached( startFile, nameText,    stackList, stackDepth, seenSet, nodeName, stepAt ) {
		stackDepth = 1 ; stackList[ 1 ] = startFile ;
		while ( stackDepth > 0 ) {
			nodeName = stackList[ stackDepth-- ] ;
			if ( nodeName in seenSet ) continue ;
			seenSet[ nodeName ] = 1 ;
			if ( ( nodeName SUBSEP nameText ) in defineSet ) return 1 ;
			for ( stepAt = 1 ; stepAt <= loadCount[ nodeName ] ; stepAt++ ) stackList[ ++stackDepth ] = loadList[ nodeName, stepAt ] ;
		}
		return 0 ;
	}
	END {
		for ( guardAt = 1 ; guardAt <= guardCount ; guardAt++ ) {
			split( guardList[ guardAt ], partList, " " ) ;
			if ( !( partList[ 3 ] in fileSet ) ) { print partList[ 1 ] ": " partList[ 2 ] " -> " partList[ 3 ] " (no such file)" ; continue ; }
			if ( !isReached( partList[ 3 ], partList[ 2 ] ) ) print partList[ 1 ] ": " partList[ 2 ] " -> " partList[ 3 ] ;
		}
	}
' | LC_ALL=C sort -u | tr '\n' ';' )"
rigAssert "guards whose file defines no such function" "$rigUndefined" ""

echo "-- 2. a registry's path is written where it is used --"
rigAssert "files naming AgentsToolsRegistryFile" \
	"$( grep -rlF 'AgentsToolsRegistryFile' "$rigPkg/sh-lib" "$rigPkg/sh-scripts" | sed "s|^$rigPkg/||" | tr '\n' ' ' )" ""

echo "-- 3. the context show answers --"
rigShow="$( "$rigPkg/sh-scripts/DistroAgentsTools.fn.sh" --intern-context-show < /dev/null 2> /dev/null )" ; rigShowRc=$?
rigAssert "rc and first line" "$rigShowRc ${rigShow%%:*}" "0 team-member"

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ REGISTRY FILE INLINE CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2 ; exit 1
fi
printf 'REGISTRY_FILE_INLINE: OK (%d assertions, offline)\n' "$rigPass"
