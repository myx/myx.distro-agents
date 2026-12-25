## Takes a shell command; exit 0 where it only reads: no redirection, substitution, loop or in-place option, and every
## part starts with a reading word, its pipe stages with a word that takes a feed. Exit 1 otherwise.
BEGIN {
	split( "ls cat head tail grep rg find wc echo printf stat file pwd", readList, " " ) ; for ( listNo in readList ) { readWords[readList[listNo]] = 1 ; }
	split( "head tail wc sort uniq cut tr column nl grep", feedList, " " ) ; for ( listNo in feedList ) { feedWords[feedList[listNo]] = 1 ; }
}
{ allText = allText $0 "\n" ; }
END {
	if ( allText ~ /[<>]|\$\(|`|(^|[ ;&|])(for|while|until|if|case|function)[ ;]|-delete|-exec|-execdir|sed -i|xargs/ ) { exit 1 ; }
	partCount = split( allText, partList, /;|&&|\|\||\n/ ) ; readSeen = 0 ;
	for ( partNo = 1 ; partNo <= partCount ; partNo++ ) {
		partText = partList[partNo] ; gsub( /^[ \t]+|[ \t]+$/, "", partText ) ; if ( partText == "" ) { continue ; }
		stageCount = split( partText, stageList, /\|/ ) ;
		for ( stageNo = 1 ; stageNo <= stageCount ; stageNo++ ) {
			stageText = stageList[stageNo] ; gsub( /^[ \t]+/, "", stageText ) ; split( stageText, stageWords, /[ \t]+/ ) ;
			if ( stageNo == 1 && stageWords[1] == "cd" && stageCount == 1 ) { continue ; }
			if ( stageNo == 1 ) {
				if ( stageWords[1] == "sed" ) { if ( stageWords[2] != "-n" ) { exit 1 ; } ; }
				else if ( ! ( stageWords[1] in readWords ) ) { exit 1 ; }
			}
			else if ( ! ( stageWords[1] in feedWords ) ) { exit 1 ; }
			readSeen = 1 ;
		}
	}
	exit readSeen ? 0 : 1 ;
}
