#!/usr/bin/env bash
## Static check: no awk `-v name=value` of the package is fed a value that holds a newline. BSD awk refuses such a value with
## "newline in string" and exit 2, and a caller that sends awk's stderr to /dev/null then reads nothing, as --supervise-scan read no
## tracked dispatch on Darwin. A value with newlines goes to awk on stdin or through ENVIRON. Two shapes are found, both by reading:
##   1. the value written as a $'...' literal that holds \n
##   2. the value a variable that the same file assigns, or appends to, with a $'\n', unless that value is cut at a newline
## Not found, since no reading can settle it: a value a parameter or another file carries. Held on every shell file of sh-lib,
## sh-scripts and sh-test, in one awk process; red on a planted case of each shape, green on the tree.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPkg="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -d "$rigPkg/sh-lib" ] || rigRefuse "the package is not at the origin: $rigPkg"
rigTmp="$( mkdir -p "$MMDAPP/.local/temp" && mktemp -d "$MMDAPP/.local/temp/AgentsAwkValueNewlineCheck.XXXXXX" )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigPass=0 rigFail=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 )) ; fi
}
## The sites found in the files given, one `<file>:<line> <name> <shape>` a line. The $'\n' token is built in BEGIN, since a quote
## cannot stand in the program's own text.
rigScan(){ ## files...
	LC_ALL=C awk '
		BEGIN { quoteChar = sprintf( "%c", 39 ) ; nlToken = "$" quoteChar "\\n" quoteChar ; }
		## The word an assignment gives: up to the first blank or ; outside quotes and $( ), as the shell ends it.
		function wordOf( wordText,   charIndex, charText, inDouble, inSingle, parenDepth ) {
			inDouble = 0 ; inSingle = 0 ; parenDepth = 0
			for ( charIndex = 1 ; charIndex <= length( wordText ) ; charIndex++ ) {
				charText = substr( wordText, charIndex, 1 )
				if ( inSingle ) { if ( charText == quoteChar ) inSingle = 0 ; continue ; }
				if ( charText == "\\" ) { charIndex++ ; continue ; }
				if ( charText == "\"" ) { inDouble = ! inDouble ; continue ; }
				if ( charText == "$" && substr( wordText, charIndex + 1, 1 ) == "(" ) { parenDepth++ ; charIndex++ ; continue ; }
				if ( charText == ")" && parenDepth > 0 ) { parenDepth-- ; continue ; }
				if ( charText == quoteChar && ! inDouble ) { inSingle = 1 ; continue ; }
				if ( ! inDouble && parenDepth == 0 && ( charText == " " || charText == "\t" || charText == ";" || charText == ")" ) ) return substr( wordText, 1, charIndex - 1 )
			}
			return wordText
		}
		function settleSites(   siteAt ) {
			for ( siteAt = 1 ; siteAt <= siteCount ; siteAt++ ) if ( siteVar[ siteAt ] in newlineVar ) print siteWhere[ siteAt ] " " siteName[ siteAt ] " variable:" siteVar[ siteAt ]
			siteCount = 0 ; split( "", newlineVar )
		}
		FNR == 1 { settleSites() ; }
		{
			lineText = $0
			## A variable given a newline: `name=` or `name+=`, its value holding the token and no cut at a newline.
			restText = lineText
			while ( match( restText, /[A-Za-z_][A-Za-z0-9_]*\+?=/ ) ) {
				nameText = substr( restText, RSTART, RLENGTH ) ; sub( /\+?=$/, "", nameText )
				beforeChar = substr( restText, RSTART - 1, 1 )
				valueText = substr( restText, RSTART + RLENGTH )
				restText = valueText
				if ( RSTART > 1 && beforeChar ~ /[A-Za-z0-9_]/ ) continue
				## The name of a -v site is no assignment of the shell.
				if ( RSTART > 3 && substr( lineText, length( lineText ) - length( restText ) - RLENGTH - 2, 3 ) ~ /^-v[ \t]$/ ) continue
				valueText = wordOf( valueText )
				if ( index( valueText, nlToken ) && ! index( valueText, "%" nlToken ) && ! index( valueText, "#*" nlToken ) && ! index( valueText, "%%" nlToken ) ) newlineVar[ nameText ] = 1
			}
			## The -v sites of the line.
			restText = lineText
			while ( match( restText, /-v[ \t]+[A-Za-z_][A-Za-z0-9_]*=/ ) ) {
				nameText = substr( restText, RSTART, RLENGTH ) ; sub( /^-v[ \t]+/, "", nameText ) ; sub( /=$/, "", nameText )
				valueText = substr( restText, RSTART + RLENGTH )
				restText = valueText
				if ( substr( valueText, 1, 2 ) == "$" quoteChar ) {
					literalText = substr( valueText, 3 ) ; literalEnd = index( literalText, quoteChar )
					if ( literalEnd && index( substr( literalText, 1, literalEnd - 1 ), "\\n" ) ) print FILENAME ":" FNR " " nameText " literal"
					continue
				}
				if ( substr( valueText, 1, 1 ) == "\"" ) valueText = substr( valueText, 2 )
				if ( substr( valueText, 1, 1 ) != "$" ) continue
				valueText = substr( valueText, 2 ) ; bracedFlag = ( substr( valueText, 1, 1 ) == "{" ) ; if ( bracedFlag ) valueText = substr( valueText, 2 )
				if ( ! match( valueText, /^[A-Za-z_][A-Za-z0-9_]*/ ) ) continue
				varText = substr( valueText, 1, RLENGTH )
				if ( bracedFlag && index( substr( valueText, 1, index( valueText, "}" ) ), nlToken ) ) continue
				siteCount++ ; siteWhere[ siteCount ] = FILENAME ":" FNR ; siteName[ siteCount ] = nameText ; siteVar[ siteCount ] = varText
			}
		}
		END { settleSites() ; }
	' "$@"
}
## Red: a planted file of each shape, beside one that cuts its value at a newline and one fed a single line.
rigQ="'"
{
	printf '%s\n' "rigLive=\"\$( printf x )\""
	printf '%s\n' "rigTracked=\"\$( awk -v live=\$${rigQ}\\n${rigQ}\"\$rigLive\"\$${rigQ}\\n${rigQ} '{ print ; }' x )\""
	printf '%s\n' "rigList=\"one\"\$${rigQ}\\n${rigQ}\"two\""
	printf '%s\n' "awk -v names=\"\$rigList\" '{ print ; }' x"
	printf '%s\n' "rigCut=\"\${rigList%%\$${rigQ}\\n${rigQ}*}\""
	printf '%s\n' "awk -v first=\"\$rigCut\" '{ print ; }' x"
	printf '%s\n' "awk -v one=\"\$rigLive\" '{ print ; }' x"
} > "$rigTmp/Planted.include"
rigPlanted="$( rigScan "$rigTmp/Planted.include" | LC_ALL=C sed "s|$rigTmp/||" )"
rigAssert "red: the old SuperviseBoard form, a \$'\\n' literal in the value, is found" "$( printf '%s\n' "$rigPlanted" | grep -c -x -F 'Planted.include:2 live literal' )" "1"
rigAssert "red: a variable assigned with a newline, fed to -v, is found" "$( printf '%s\n' "$rigPlanted" | grep -c -x -F 'Planted.include:4 names variable:rigList' )" "1"
rigAssert "control: a value cut at a newline, and one of a single line, are not" "$( printf '%s\n' "$rigPlanted" | grep -c -E ' (first|one) ' )" "0"
## Green: the whole tree, every shell file of the three folders, in one awk process.
rigFiles=()
while IFS= read -r rigFile ; do rigFiles+=( "$rigFile" ) ; done < <( cd "$rigPkg" && find sh-lib sh-scripts sh-test -type f \( -name '*.sh' -o -name '*.include' \) | LC_ALL=C sort )
[ "${#rigFiles[@]}" -gt 100 ] || rigRefuse "the package's shell files were not listed: ${#rigFiles[@]} found"
rigFound="$( cd "$rigPkg" && rigScan "${rigFiles[@]}" )"
rigAssert "no -v of the package's ${#rigFiles[@]} shell files is fed a value that holds a newline" "${rigFound:-none}" "none"
[ "$rigFail" = 0 ] || { printf 'AWK_VALUE_NEWLINE: FAIL (%d of %d assertions)\n' "$rigFail" "$(( rigPass + rigFail ))" ; exit 1 ; }
printf 'AWK_VALUE_NEWLINE: OK (%d assertions, offline)\n' "$rigPass"
