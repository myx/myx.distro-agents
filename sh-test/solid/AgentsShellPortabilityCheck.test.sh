#!/usr/bin/env bash
## Structural check on two shell.md faults, over every shell and include file of the package, so neither lands unseen:
##   1. `\|` alternation in a grep or a BRE sed pattern: BSD reads it as a literal `|`, so the pattern matches nothing on FreeBSD
##      and macOS while GNU on Linux matches. The portable forms are `grep -e A -e B`, `grep -E 'A|B'` and `sed -E`. Under -E a
##      `\|` is a literal `|` everywhere, so a grep or sed given -E is no finding.
##   2. a bare `case` pattern right inside `$( )` or `<( )`: bash 3.2 closes the substitution at the pattern's own `)`. The
##      portable form is `(pattern)`.
## Each finding is a file and a line. A control of each broken form is fed first, so a clean result is a result, and a control of
## the -E form, which must not be found.
## Offline: one awk pass over the package's files.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPkg="$MDLT_ORIGIN/myx/myx.distro-agents"
[ -d "$rigPkg/sh-lib" ] || { echo "⛔ ERROR: no package at $rigPkg -- refusing to report a result" >&2 ; exit 1 ; }
rigScan='
	FNR == 1 { inSub = 0 ; }
	/^[[:space:]]*#/ { next ; }
	/(grep|sed)[^|;]*\\\|/ { if ( match( $0, /(grep|sed)[^|;]*\\\|/ ) && substr( $0, RSTART, RLENGTH ) !~ /[[:space:]]-[[:alpha:]]*E/ ) { print FILENAME ":" FNR ": \\| alternation in a grep or BRE sed pattern" ; } }
	/\$\( *case |<\( *case / { if ( $0 ~ /\$\( *case .* in [^(;]*[^(;[:space:]]\) / || $0 ~ /<\( *case .* in [^(;]*[^(;[:space:]]\) / ) { print FILENAME ":" FNR ": bare case pattern inside a substitution" ; } }
'
rigControl="$( printf '%s\n' "x=\"\$( printf a | grep 'a\\|b' )\"" 'y="$( case "$v" in a*) echo 1 ;; esac )"' "z=\"\$( printf a | grep -q -E 'a \\| b' )\"" | LC_ALL=C awk "$rigScan" | LC_ALL=C awk 'END { print NR ; }' )"
[ "$rigControl" = 2 ] || { echo "⛔ ERROR: the scan does not see its two controls (saw $rigControl) -- refusing to report a result" >&2 ; exit 1 ; }
rigFound="$( find "$rigPkg/sh-lib" "$rigPkg/sh-scripts" -type f \( -name '*.sh' -o -name '*.include' \) -exec awk "$rigScan" {} + 2> /dev/null )"
if [ -n "$rigFound" ] ; then
	printf '%s\n' "$rigFound" | sed "s#^$rigPkg/##"
	echo "⛔ SHELL PORTABILITY CHECK FAILED: $( printf '%s\n' "$rigFound" | LC_ALL=C awk 'END { print NR ; }' ) finding(s)" >&2
	exit 1
fi
echo "SHELL_PORTABILITY: OK (2 controls seen, the -E control passed over, every shell and include file of the package scanned)"
