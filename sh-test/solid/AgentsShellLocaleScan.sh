#!/usr/bin/env bash
## AgentsShellLocaleScan.sh -- lists the breaches of shell.md's locale and range rules, one row a site: `<class>\t<file>:<line>\t<detail>`.
##   locale-noise          LC_ALL=C on a command whose result no locale changes.
##   locale-ascii-pattern  LC_ALL=C on an awk, grep or sed of ASCII literals or a fixed string: needed only where the input can hold bytes that are no valid UTF-8.
##   spelled-range         an alphabet of both cases, or the digits, spelled out where a range says the same.
##   spelled-one-case      one case spelled out where a range says the same: every entry sets C collation, so a range is exact.
##   raw-high-byte         a byte above 127 written into a bracket expression.
## A row of a pin ends with a fourth field, the column its `LC_ALL=C` begins at, which a repair reads. A grep that prints lines keeps its pin unjudged: GNU grep answers `Binary file matches` for bytes that are no valid UTF-8.
## Usage: AgentsShellLocaleScan.sh [<tree root>] [--summary]   (default root: $MDLT_ORIGIN/myx/myx.distro-agents). One awk pass a batch of files.
set -u
case "${1:-}" in
	''|--summary) scanRoot="${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}/myx/myx.distro-agents" ;;
	*) scanRoot="${1%/}" ; shift ;;
esac
cd "$scanRoot" 2> /dev/null || { echo "⛔ ERROR: AgentsShellLocaleScan.sh: no tree at $scanRoot" >&2 ; exit 1 ; }
## A row whose class begins `=` is a count for the summary, never a breach: a file read, a pin the locale does change, a pin not judged.
scanRows="$( find . -type f \( -name '*.sh' -o -name '*.include' \) ! -name 'AgentsShellLocaleScan*' -exec env LC_ALL=C awk '
	function rowPrint(className, lineAt, detailText, columnAt,    fileName) {
		fileName = FILENAME ; sub( /^\.\//, "", fileName ) ;
		print className "\t" fileName ":" lineAt "\t" detailText "\t" ( columnAt + 0 ) ;
	}
	function segmentOf(restText,    charAt, oneChar, quoteMode, restLength) {
		quoteMode = "" ; restLength = length( restText ) ; segmentOpen = 0 ;
		for ( charAt = 1 ; charAt <= restLength ; charAt++ ) {
			oneChar = substr( restText, charAt, 1 ) ;
			if ( quoteMode == "single" ) { if ( oneChar == quoteChar ) quoteMode = "" ; continue ; }
			if ( quoteMode == "double" ) { if ( oneChar == "\\" ) charAt++ ; else if ( oneChar == "\"" ) quoteMode = "" ; continue ; }
			if ( oneChar == quoteChar ) { quoteMode = "single" ; continue ; }
			if ( oneChar == "\"" ) { quoteMode = "double" ; continue ; }
			if ( oneChar == "\\" ) { charAt++ ; continue ; }
			if ( oneChar == "|" || oneChar == ";" || oneChar == "&" || oneChar == ")" ) return substr( restText, 1, charAt - 1 ) ;
		}
		if ( quoteMode == "single" ) segmentOpen = 1 ;
		return restText ;
	}
	function pinJudge(commandWord, segmentText, lineAt, columnAt) {
		if ( segmentText ~ /\\[[:space:]]*$/ ) { rowPrint( "=pin-not-judged", lineAt, commandWord ) ; return ; }
		if ( commandWord ~ /^(cksum|cat|head|tail|tee|cmp|mkdir|rmdir|rm|mv|cp|ln|touch|chmod|sleep|kill)$/ || ( commandWord == "wc" && segmentText ~ /[[:space:]]-[lc]+([[:space:]]|$)/ ) ) {
			rowPrint( "locale-noise", lineAt, commandWord ": no locale changes its result", columnAt ) ; return ;
		}
		if ( commandWord !~ /^(awk|grep|egrep|fgrep|sed)$/ ) {
			rowPrint( ( commandWord ~ /^(tr|sort|uniq|comm|join|ls|date|stat|cut|git|od|iconv)$/ ? "=pin-needed" : "=pin-not-judged" ), lineAt, commandWord ) ; return ;
		}
		if ( segmentText ~ /\[[^]]*[A-Za-z0-9]-[A-Za-z0-9]/ || segmentText ~ /\[:(alpha|upper|lower|alnum|punct|print|graph|cntrl):\]/ || segmentText ~ /\\[0-3][0-7][0-7]|\\x[0-9A-Fa-f]/ || segmentText ~ /(^|[^A-Za-z_])(length|substr|toupper|tolower)[[:space:]]*\(/ || segmentText ~ /%c|%-?[0-9]+s/ || ( commandWord != "awk" && segmentText ~ /[[:space:]]-[A-Za-z]*[iw]/ ) || ( commandWord == "sed" && segmentText ~ /y\// ) ) {
			rowPrint( "=pin-needed", lineAt, commandWord ) ; return ;
		}
		if ( commandWord ~ /grep$/ && segmentText !~ /[[:space:]]-[A-Za-z]*[qcl]/ ) {
			rowPrint( "=pin-not-judged", lineAt, commandWord ) ; return ;
		}
		if ( commandWord == "fgrep" || ( commandWord == "grep" && segmentText ~ /[[:space:]]-[A-Za-z]*F/ ) ) {
			rowPrint( "locale-ascii-pattern", lineAt, commandWord ": a fixed string", columnAt ) ; return ;
		}
		if ( ( commandWord == "awk" && segmentText ~ /[[:space:]]-f[[:space:]]/ ) || ( index( segmentText, quoteChar ) == 0 && index( segmentText, "$" ) > 0 ) ) {
			rowPrint( "=pin-not-judged", lineAt, commandWord ) ; return ;
		}
		rowPrint( "locale-ascii-pattern", lineAt, commandWord ": ASCII literals only", columnAt ) ;
	}
	BEGIN { quoteChar = sprintf( "%c", 39 ) ; }
	FNR == 1 { carryOpen = 0 ; rowPrint( "=file", 0, "" ) ; }
	carryOpen {
		carryText = carryText "\n" $0 ; carryLines++ ; countText = $0 ;
		if ( gsub( quoteChar, "", countText ) % 2 == 1 || carryLines > 300 ) { pinJudge( carryCommand, carryText, carryAt, carryColumn ) ; carryOpen = 0 ; }
		next ;
	}
	/^[[:space:]]*#/ { next ; }
	{
		if ( $0 ~ /\[[^]]*(ABCDEFGHIJKLMNOPQRSTUVWXYZ|abcdefghijklmnopqrstuvwxyz|0123456789)/ ) {
			upperAt = index( $0, "ABCDEFGHIJKLMNOPQRSTUVWXYZ" ) ; lowerAt = index( $0, "abcdefghijklmnopqrstuvwxyz" ) ;
			if ( ( upperAt > 0 ) == ( lowerAt > 0 ) ) rowPrint( "spelled-range", FNR, ( upperAt > 0 ? "both cases spelled out" : "the digits spelled out" ) ) ;
			else rowPrint( "spelled-one-case", FNR, ( upperAt > 0 ? "upper" : "lower" ) " case spelled out" ) ;
		}
		if ( $0 ~ /\[[^]]*\\([23][0-7][0-7]|x[89A-Fa-f][0-9A-Fa-f])/ ) rowPrint( "raw-high-byte", FNR, "a byte above 127 in a bracket expression" ) ;
		scanFrom = $0 ; scanOffset = 0 ;
		while ( ( pinAt = index( scanFrom, "LC_ALL=C " ) ) > 0 ) {
			beforeText = substr( scanFrom, 1, pinAt - 1 ) ; restText = substr( scanFrom, pinAt + 9 ) ; scanFrom = restText ; pinColumn = scanOffset + pinAt ; scanOffset = scanOffset + pinAt + 8 ;
			if ( beforeText ~ /(local|export|readonly|declare|typeset)[[:space:]]+([A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*[[:space:]]+)*$/ ) continue ;
			while ( restText ~ /^[A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*[[:space:]]+/ ) sub( /^[A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*[[:space:]]+/, "", restText ) ;
			sub( /^[[:space:]]+/, "", restText ) ;
			commandWord = restText ; sub( /[[:space:]].*$/, "", commandWord ) ; sub( /^.*\//, "", commandWord ) ; gsub( /"/, "", commandWord ) ; gsub( quoteChar, "", commandWord ) ;
			segmentText = segmentOf( restText ) ;
			if ( segmentOpen ) { carryOpen = 1 ; carryText = segmentText ; carryCommand = commandWord ; carryAt = FNR ; carryColumn = pinColumn ; carryLines = 0 ; break ; }
			pinJudge( commandWord, segmentText, FNR, pinColumn ) ;
		}
	}
' {} + )" || { echo "⛔ ERROR: AgentsShellLocaleScan.sh: the scan of $scanRoot did not finish" >&2 ; exit 1 ; }
case " $* " in
	*' --summary '*) printf '%s\n' "$scanRows" | LC_ALL=C awk -F'\t' 'NF { classCount[$1]++ ; } END { for ( className in classCount ) print "class " className " " classCount[className] ; }' | LC_ALL=C sort ;;
	*) printf '%s\n' "$scanRows" | LC_ALL=C awk -F'\t' 'NF && $1 !~ /^=/' ;;
esac
