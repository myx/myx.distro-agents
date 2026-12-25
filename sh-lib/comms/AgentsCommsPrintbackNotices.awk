## Takes with awk -F TAB first the effective index of a session's chat (standard input, named `-`), then the chat file, with -v whereText (`printback:<session>`), -v memberName (the member reading) and
## -v newIndex (the file the marks are written to); gives each notice of that channel the member has not seen, its body lines joined to one line, and writes `<block> TAB <ts> TAB <where> TAB <member>` to newIndex for it.
function hasSeen(listText,   partAt, partList, partCount) {
	partCount = split(listText, partList, ",") ;
	for (partAt = 1 ; partAt <= partCount ; partAt++) { if (partList[partAt] == memberName) { return 1 ; } ; }
	return 0 ;
}
FILENAME == ARGV[1] {
	rowCount++ ;
	rowNumber[rowCount] = $1 ; rowStamp[rowCount] = $2 ; rowWhere[rowCount] = $3 ; rowOrigin[rowCount] = $4 ; rowLine[rowCount] = $5 ; rowSeen[rowCount] = $6 ;
	next ;
}
{ bodyList[FNR] = $0 ; if (FNR > lastLine) { lastLine = FNR ; } ; }
END {
	for (rowAt = 1 ; rowAt <= rowCount ; rowAt++) {
		if (rowWhere[rowAt] != whereText || rowOrigin[rowAt] != "notice" || hasSeen(rowSeen[rowAt])) {
			continue ;
		}
		endRow = (rowAt < rowCount) ? rowLine[rowAt + 1] - 1 : lastLine ;
		noteText = "" ;
		for (bodyRow = rowLine[rowAt] + 1 ; bodyRow <= endRow ; bodyRow++) {
			lineText = bodyList[bodyRow] ;
			sub(/^[ \t\r]+/, "", lineText) ; sub(/[ \t\r]+$/, "", lineText) ;
			if (lineText == "") { continue ; }
			noteText = (noteText == "") ? lineText : noteText " " lineText ;
		}
		if (noteText == "") { continue ; }
		print noteText ;
		print rowNumber[rowAt] "\t" rowStamp[rowAt] "\t" rowWhere[rowAt] "\t" memberName > newIndex ;
	}
}
