## The rows of the digest against the rule of a label, the last field. Takes the TAB rows; prints `rows|few:<how many break it>`.
$1 == "subject" || $1 == "line" {
	rowCount++ ; labelText = $NF ; wordCount = split( labelText, wordList, "_" )
	isNamed = ( $1 == "line" && ( ( $2 == "workspace" && $3 == "places" ) || ( $2 == "systems" && $4 != "-" ) ) ) ? 1 : 0
	if ( labelText == "-" || wordCount < 2 || labelText !~ /^[A-Z]/ || ( $1 == "line" && labelText == $4 ) ) { badCount++ ; next ; }
	for ( fieldAt = 1 ; fieldAt <= wordCount - isNamed ; fieldAt++ ) if ( wordList[fieldAt] !~ /^[A-Z0-9]/ && wordList[fieldAt] != "and" ) { badCount++ ; break ; }
}
END { print ( rowCount > 20 ? "rows" : "few" ) ":" badCount + 0 ; }
