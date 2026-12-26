## AgentsSessionChatFind.awk -- the messages of session chat files that hold every word looked for, in any case of the letters a to z. Takes the files, each `<session id>/session.chat`, and CHAT_WORDS in the environment, the words with blanks between.
## Gives `<time> TAB <session> TAB <speaker> TAB <text>` a message, a line end in the text as the character 036.
## Use as `LC_ALL=C awk -f AgentsSessionChatFind.awk <file>...`.
BEGIN { wordCount = split( tolower( ENVIRON["CHAT_WORDS"] ), wordList, " " ) ; }
function giveMessage(   lowerText, wordIndex ) {
	if ( messageTime == "" || wordCount == 0 ) { return ; }
	lowerText = tolower( messageText )
	for ( wordIndex = 1 ; wordIndex <= wordCount ; wordIndex++ ) { if ( index( lowerText, wordList[wordIndex] ) == 0 ) { return ; } }
	print messageTime "\t" sessionId "\t" messageSpeaker "\t" messageText
}
FNR == 1 { giveMessage() ; messageTime = "" ; pathDepth = split( FILENAME, pathParts, "/" ) ; sessionId = pathParts[pathDepth - 1] ; }
## the writer keeps a line of a body that reads as a header one space in
/^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]Z .* -> .*:$/ {
	giveMessage()
	messageTime = $1 ; messageText = "" ; heldBlanks = ""
	messageSpeaker = substr( $0, length( $1 ) + 2 ) ; sub( / -> .*$/, "", messageSpeaker ) ; sub( / ?\[[^]]*\]/, "", messageSpeaker )
	next
}
/^[ \t\r]*$/ { heldBlanks = heldBlanks "\036" ; next ; }
{ messageText = messageText ( messageText == "" ? "" : "\036" heldBlanks ) $0 ; heldBlanks = "" ; }
END { giveMessage() ; }
