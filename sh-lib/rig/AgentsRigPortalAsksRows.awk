## AgentsRigPortalAsksRows.awk -- the asks of one person, each with its answer. Takes the inbox items that the account names, as files; ASKS_ACCOUNT in the environment is the account, and ASKS_SEEN the file with the id of each ask whose answer the person has read, a line each, which may be missing.
## Gives a row for each ask, a TAB between the fields, each the inside of a JSON string: `row <id> <kind> <title> <text> <asked> <state> <answer> <answered> <by> <seen>`, the last `yes` or `no`.
## Use as `LC_ALL=C awk -f AgentsRigJsonEmit.awk -f AgentsRigPortalAsksRows.awk <file>...`.

## the first line with words, cut at a word where it is longer than 120 characters, which are counted past the later bytes of each
function askHeading( wordsText,   headLine, headText, byteAt, byteTotal, charTotal ) {
	if ( ! match( wordsText, /[^ \t\r\n][^\n]*/ ) ) { return "" ; }
	headLine = substr( wordsText, RSTART, RLENGTH )
	byteTotal = length( headLine )
	for ( byteAt = 1 ; byteAt <= byteTotal ; byteAt++ ) {
		if ( substr( headLine, byteAt, 1 ) !~ /[\200-\277]/ && ++charTotal > 120 ) { break ; }
	}
	if ( byteAt > byteTotal ) { return headLine ; }
	headText = substr( headLine, 1, byteAt - 1 )
	if ( substr( headLine, byteAt, 1 ) !~ /[ \t]/ ) { sub( /[ \t]+[^ \t]*$/, "", headText ) ; }
	sub( /[ \t]+$/, "", headText )
	return headText
}
function keepItem() {
	if ( itemHead["from"] == personName ) {
		if ( ! ( askTitle in kindNames ) ) { return ; }
		askIds[++askTotal] = itemName
		askKinds[itemName] = kindNames[askTitle]
		askTexts[itemName] = itemText
		askDates[itemName] = itemHead["date"]
		askStates[itemName] = ( itemHead["processed-at"] == "" ? "open" : "taken" )
	} else if ( itemHead["owner"] == personName ) {
		answerTexts[itemHead["references"]] = itemText
		answerDates[itemHead["references"]] = itemHead["date"]
		answerNames[itemHead["references"]] = itemHead["from"]
	}
}
function emitField( fieldText ) { printf "\t" ; emitText( fieldText ) ; }
BEGIN {
	personName = "user-portal-" ENVIRON["ASKS_ACCOUNT"]
	kindNames["Question asked in the Hub"] = "question"
	kindNames["Work asked for in the Hub"] = "give"
	kindNames["Another order of work asked for in the Hub"] = "order"
	kindNames["Work asked back in the Hub"] = "withdraw"
	while ( ( getline seenLine < ENVIRON["ASKS_SEEN"] ) > 0 ) { seenAsks[seenLine] ; }
}
FNR == 1 {
	if ( itemName != "" ) { keepItem() ; }
	itemName = FILENAME ; sub( /.*\//, "", itemName ) ; sub( /\.md$/, "", itemName )
	split( "", itemHead )
	itemText = askTitle = ""
	lineTotal = isOpen = skipBlank = 0
	inHead = ( $0 == "---" )
	if ( inHead ) { next ; }
}
inHead {
	if ( $0 == "---" ) { inHead = 0 ; }
	else if ( ( headAt = index( $0, ": " ) ) ) { itemHead[substr( $0, 1, headAt - 1 )] = substr( $0, headAt + 2 ) ; }
	next
}
## the words of an ask follow the first line that says so, and those of an answer follow its title
! isOpen {
	if ( itemHead["from"] == personName ) {
		if ( $0 == "Their words:" ) { isOpen = skipBlank = 1 ; }
		else if ( /^# / && askTitle == "" ) { askTitle = substr( $0, 3 ) ; }
	} else if ( /^# / ) { isOpen = skipBlank = 1 ; }
	next
}
skipBlank { skipBlank = 0 ; if ( $0 == "" ) { next ; } }
{ itemText = itemText ( lineTotal++ ? "\n" : "" ) $0 ; }
END {
	if ( itemName != "" ) { keepItem() ; }
	for ( askAt = 1 ; askAt <= askTotal ; askAt++ ) {
		askId = askIds[askAt]
		printf "row"
		emitField( askId )
		emitField( askKinds[askId] )
		emitField( askHeading( askTexts[askId] ) )
		emitField( askTexts[askId] )
		emitField( askDates[askId] )
		emitField( askId in answerTexts ? "answered" : askStates[askId] )
		emitField( answerTexts[askId] )
		emitField( answerDates[askId] )
		emitField( answerNames[askId] )
		emitField( askId in seenAsks ? "yes" : "no" )
		printf "\n"
	}
}
