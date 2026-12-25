## One shell file in. A row `<file>: -v <name> is read by none of the awk program files on its command` for each variable a command passes with -v to
## awk program files (-f NAME.awk) none of which mentions it. A program file renamed in a variable breaks its callers silently, since awk reads an unset
## variable as empty. MAPFILE names a TAB file `<file name> TAB <path>` of the package's awk files. A command is a part of a line between pipes, with
## backslash continuations joined. A command that names a program file by a variable is skipped, since its text is not known.
BEGIN {
	FS = "\t" ;
	while ( ( getline mapLine < ENVIRON["MAPFILE"] ) > 0 ) { split( mapLine, mapParts, "\t" ) ; programPath[ mapParts[1] ] = mapParts[2] ; }
	split( "RS FS OFS ORS OFMT CONVFMT SUBSEP", builtinList, " " ) ;
	for ( builtinAt in builtinList ) builtinName[ builtinList[builtinAt] ] = 1 ;
}
function programText( programName ) {
	if ( ! ( programName in textCache ) ) {
		textCache[programName] = "" ;
		while ( ( getline bodyLine < programPath[programName] ) > 0 ) textCache[programName] = textCache[programName] "\n" bodyLine ;
		close( programPath[programName] ) ;
	}
	return textCache[programName] ;
}
function checkCommand( commandText,   restText, programName, allText, namedCount, variableName ) {
	if ( commandText !~ /(^|[ \t])awk[ \t]/ ) return ;
	restText = commandText ; allText = "" ; namedCount = 0 ;
	while ( match( restText, /-f [^ ]*/ ) ) {
		programName = substr( restText, RSTART + 3, RLENGTH - 3 ) ; restText = substr( restText, RSTART + RLENGTH ) ;
		gsub( /["']/, "", programName ) ;
		if ( programName !~ /\.awk$/ ) return ;
		sub( /^.*\//, "", programName ) ;
		if ( programName ~ /[$*]/ || ! ( programName in programPath ) ) return ;
		allText = allText programText( programName ) ; namedCount++ ;
	}
	if ( namedCount == 0 ) return ;
	restText = commandText ;
	while ( match( restText, /-v [A-Za-z_][A-Za-z0-9_]*=/ ) ) {
		variableName = substr( restText, RSTART + 3, RLENGTH - 4 ) ; restText = substr( restText, RSTART + RLENGTH ) ;
		if ( variableName in builtinName ) continue ;
		if ( allText !~ ( "[^A-Za-z0-9_]" variableName "[^A-Za-z0-9_]" ) ) print FILENAME ": -v " variableName " is read by none of the awk program files on its command" ;
	}
}
{
	joinedLine = joinedLine $0 ;
	if ( $0 ~ /\\$/ ) { sub( /\\$/, "", joinedLine ) ; next ; }
	lineText = joinedLine ; joinedLine = "" ;
	commandCount = split( lineText, commandList, "|" ) ;
	for ( commandAt = 1 ; commandAt <= commandCount ; commandAt++ ) checkCommand( commandList[commandAt] ) ;
}
