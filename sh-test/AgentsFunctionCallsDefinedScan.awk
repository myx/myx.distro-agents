## One process over the shell files named by LISTFILE (rows `<lib|test> TAB <path>`). Pass 1 reads every definition `Agents<Word>...()`. Pass 2 prints a row
## `<path>:<line>: <name> is called here and defined nowhere` for each call whose name no file defines. A file of kind lib (sh-lib, sh-scripts) needs a definition in
## a lib file, so a stub a check builds never covers the package; a file of kind test is covered by any definition. APPROVED holds rows `<name> TAB <reason>` that are
## skipped. A call is a name at command position (line start, after `;` `|` `&&` `||` `(` `{` `!` or a keyword, behind env assignments), a name inside a `$( )` in
## double quotes, a name opening the string after rigRun, rigCall, eval or bash -c, or the operand of type, declare -F or command -v. Not calls: comment text, variables,
## file names, script names before a colon, names continued by an expansion, case labels, and a name inside prose or a single-quoted string. A name built by eval from parts is never seen; a one-line single-quoted body is not read.
BEGIN {
	envAssign = "[A-Za-z_][A-Za-z0-9_]*=(\"[^\"]*\"|'[^']*'|[^ \t\"']*)[ \t]+$" ;
	while ( ( getline listLine < ENVIRON["LISTFILE"] ) > 0 ) { split( listLine, listParts, "\t" ) ; listCount++ ; listKind[listCount] = listParts[1] ; listPath[listCount] = listParts[2] ; }
	close( ENVIRON["LISTFILE"] ) ;
	split( ENVIRON["APPROVED"], approvedRows, "\n" ) ;
	for ( approvedAt in approvedRows ) { split( approvedRows[approvedAt], approvedParts, "\t" ) ; if ( approvedParts[1] != "" ) approvedName[ approvedParts[1] ] = 1 ; }
	for ( passNo = 1 ; passNo <= 2 ; passNo++ ) {
		for ( fileAt = 1 ; fileAt <= listCount ; fileAt++ ) {
			lineNo = 0 ; wasContinued = 0 ;
			while ( ( getline codeLine < listPath[fileAt] ) > 0 ) {
				lineNo++ ; hadContinued = wasContinued ; wasContinued = ( codeLine ~ /\\$/ ) ;
				if ( codeLine !~ /Agents[A-Z]/ ) continue ;
				sub( /(^|[ \t])#.*$/, "", codeLine ) ;
				if ( passNo == 1 ) {
					defText = codeLine ;
					while ( match( defText, /Agents[A-Z][A-Za-z0-9]*[ \t]*\(\)/ ) ) {
						defName = substr( defText, RSTART, RLENGTH ) ; defText = substr( defText, RSTART + RLENGTH ) ;
						sub( /[ \t]*\(\)$/, "", defName ) ;
						defAny[defName] = 1 ; if ( listKind[fileAt] == "lib" ) defLib[defName] = 1 ;
					}
					continue ;
				}
				callText = codeLine ; callOffset = 0 ; rowSeen = " " ;
				while ( match( callText, /Agents[A-Z][A-Za-z0-9]*/ ) ) {
					callName = substr( callText, RSTART, RLENGTH ) ;
					cmdText = substr( codeLine, 1, callOffset + RSTART - 1 ) ;
					postText = substr( callText, RSTART + RLENGTH ) ;
					callOffset += RSTART + RLENGTH - 1 ; callText = postText ;
					if ( callName in approvedName ) continue ;
					if ( listKind[fileAt] == "lib" ) { if ( callName in defLib ) continue ; } else if ( callName in defAny ) continue ;
					if ( postText ~ /^(\+?=|\[|:|\$|\.[A-Za-z]|-[A-Za-z0-9])/ ) continue ;
					quoteText = cmdText ; gsub( /\\./, "", quoteText ) ;
					singleCount = gsub( /'/, "", quoteText ) ; doubleCount = gsub( /"/, "", quoteText ) ;
					isCall = ( singleCount % 2 == 0 && cmdText ~ /(^|[^A-Za-z0-9_])(type([ \t]+-[A-Za-z]+)?|declare[ \t]+-[fF]|command[ \t]+-v)[ \t]+$/ ) ;
					if ( ! isCall ) {
						while ( cmdText ~ envAssign ) sub( envAssign, "", cmdText ) ;
						sub( /[ \t]+$/, "", cmdText ) ;
						if ( cmdText ~ /['"]$/ ) isCall = ( cmdText ~ /(^|[ \t])(rigRun|rigCall|eval|(bash|sh|dash)[ \t]+-c)[ \t]+['"]$/ ) ;
						else if ( singleCount % 2 == 0 ) {
							cutAtSubst = 0 ;
							if ( doubleCount % 2 == 1 ) {
								sub( /^.*"/, "", cmdText ) ;
								if ( cmdText ~ /\$\(/ ) { sub( /^.*\$\(/, "", cmdText ) ; cutAtSubst = 1 ; } else cmdText = "x" ;
							}
							if ( cmdText == "" ) isCall = ( cutAtSubst || ( ! hadContinued && postText !~ /^[|)]/ ) ) ;
							else if ( cmdText ~ /(;|&&|\|\||\||\(|`|!|\{)$/ ) isCall = ( cmdText !~ /\$\{$/ ) ;
							else isCall = ( cmdText ~ /(^|[^A-Za-z0-9_])(then|do|else|elif|if|while|until)$/ ) ;
						}
					}
					if ( isCall && index( rowSeen, " " callName " " ) == 0 ) { rowSeen = rowSeen callName " " ; print listPath[fileAt] ":" lineNo ": " callName " is called here and defined nowhere" ; }
				}
			}
			close( listPath[fileAt] ) ;
		}
	}
}
