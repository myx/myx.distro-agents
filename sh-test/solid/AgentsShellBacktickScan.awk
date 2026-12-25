#!/usr/bin/env awk -f
## AgentsShellBacktickScan.awk -- the shell fault `bash -n` accepts and a run then refuses.
## A backtick pair inside a double-quoted string is a command substitution. Where the text between the two is no
## command, the shell prints `syntax error near unexpected token` the moment that line runs, and the phrase the
## string carried is dropped from the message. `bash -n` returns 0 on that same line, so no parse gate sees it.
##
## Takes shell files as operands. Prints `<file> TAB <line> TAB <phrase>`, one row for each backtick pair inside a
## double-quoted string. Whether the phrase is a command is settled by the shell, in the check that calls this scan:
## a phrase the shell parses is an ordinary substitution, and only a phrase it refuses is a fault.
##
## Only a `.sh` or `.include` file is read: python and awk files carry backticks as data, and their quoting is not
## the shell's. Quoting is carried from line to line, because a string may span them. A comment ends at its own
## line, so an apostrophe in prose flips nothing. `$( )` opens its own quoting context, its close restores the outer.
## A file of its own and not inline: the quoting rules are know-how that needs its own syntax check.

function resetScan() {
	inDouble = 0 ; inSingle = 0 ; escNext = 0 ; nestDepth = 0 ; tickOpen = 0 ;
}

function scanLine( lineText,    charAt, lineLength, oneChar ) {
	lineLength = length( lineText ) ;
	for ( charAt = 1 ; charAt <= lineLength ; charAt++ ) {
		oneChar = substr( lineText, charAt, 1 ) ;
		if ( escNext == 1 ) { escNext = 0 ; continue ; }
		if ( inSingle == 0 && oneChar == "\\" ) { escNext = 1 ; continue ; }
		## A comment opens at a hash that starts a word, and it ends at its own line.
		if ( inSingle == 0 && inDouble == 0 && nestDepth == 0 && oneChar == "#" && ( charAt == 1 || substr( lineText, charAt - 1, 1 ) ~ /[ \t;()|&]/ ) ) { return ; }
		## A command substitution opens a fresh quoting context.
		if ( oneChar == "$" && substr( lineText, charAt + 1, 1 ) == "(" && inSingle == 0 ) {
			savedDouble[nestDepth] = inDouble ; savedSingle[nestDepth] = inSingle ; nestDepth++ ;
			inDouble = 0 ; inSingle = 0 ; charAt++ ; continue ;
		}
		if ( oneChar == ")" && nestDepth > 0 && inSingle == 0 && inDouble == 0 ) {
			nestDepth-- ; inDouble = savedDouble[nestDepth] ; inSingle = savedSingle[nestDepth] ; continue ;
		}
		if ( oneChar == "\047" && inDouble == 0 ) { inSingle = ( inSingle == 0 ) ? 1 : 0 ; continue ; }
		if ( oneChar == "\"" && inSingle == 0 ) { inDouble = ( inDouble == 0 ) ? 1 : 0 ; continue ; }
		if ( oneChar == "`" && inSingle == 0 && inDouble == 1 ) {
			if ( tickOpen == 0 ) { tickOpen = FNR ; tickAt = charAt ; }
			else {
				if ( charAt - tickAt - 1 > 0 ) { printf "%s\t%d\t%s\n", FILENAME, tickOpen, substr( lineText, tickAt + 1, charAt - tickAt - 1 ) ; }
				tickOpen = 0 ;
			}
		}
	}
}

FNR == 1 { resetScan() ; }

## A python or awk file's backticks are its own language's data, not the shell's quoting.
FILENAME !~ /\.(sh|include)$/ { next ; }

{
	## A line nothing can be open on costs one search: no backtick, no state to repair.
	if ( inDouble == 0 && inSingle == 0 && escNext == 0 && nestDepth == 0 && tickOpen == 0 && index( $0, "`" ) == 0 ) { next ; }
	scanLine( $0 ) ;
	escNext = 0 ;
}
