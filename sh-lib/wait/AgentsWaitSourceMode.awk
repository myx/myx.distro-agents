#!/usr/bin/env awk

# The short and the full form of a source the caller added: reads the rendering of a Slack source -- a head line
# `<ts> | <user> |<annotations> <text>` for each message and the lines under it -- on its standard input and prints it in the form the
# source was added in. Lines ahead of the first head pass through as they are.
#
#   -v outputMode  short or full
#   -v sourceRef   what names the source for the operation that reads a message in full: <ref>:<ts> is `--slack-read <member> <ref>:<ts> --thread`, and is what a cut message shows
#   -v member      the member whose wait this is
#   -v cutFlag     short: a file made when a message was cut, for the caller to say how to read it in full, once
#   -v keepDir     full: the folder a message too long for the return is kept in, one file a message, <keepDir>/<ts>.md, with the message whole
#   -v longBytes   full: the size over which a message is too long for the return
#   -v indexFile   the source's index cache file, a line for each message once: `<ts> | <user> | <what was served>` and, for one kept as a file, ` -> <file>`;
#                  empty where the session has no folder to keep it in
#
# SHORT returns the message cut to its first 160 bytes (its lines joined), with its own reference, <ref>:<ts>, behind it -- the message
# whole when it is no longer than that -- and keeps only that short form, in the index. A large message is so never copied anywhere.
# The line that says how to read a message in full stands once in a return, and is the caller's: -v cutFlag names a file made when any
# message was cut.
# FULL returns every message whole, in the return. Only a single message too long for the return, over F2.4's threshold (-v longBytes, 4096),
# is kept as a file of its own and served as a preview with a reference: the whole lines that fit in 2 KB, or the first 20, whichever is
# more, never over 7 KB (the preview of a long result, F2.4), then `[kept: <file>, <bytes> bytes, <lines> lines]`. No file is made for any
# other message.
# Every closing brace is preceded by a `;`.

function wholeText(fromAt, toAt,   lineAt, outText) {
	outText = "" ;
	for ( lineAt = fromAt ; lineAt <= toAt ; lineAt++ ) { outText = outText lineList[lineAt] "\n" ; }
	return outText ;
}

# A cut at <limit> bytes that does not leave half of a UTF-8 character behind.
function cutAt(inputText, limitBytes,   outText) {
	if ( length(inputText) <= limitBytes ) { return inputText ; }
	outText = substr(inputText, 1, limitBytes) ;
	while ( outText ~ /[\200-\277]$/ ) { outText = substr(outText, 1, length(outText) - 1) ; }
	if ( outText ~ /[\300-\377]$/ ) { outText = substr(outText, 1, length(outText) - 1) ; }
	return outText ;
}

function keepIndex(entryText, indexKey) {
	if ( indexFile == "" || ( indexKey in indexedKey ) ) { return ; }
	indexedKey[indexKey] = 1 ;
	print entryText >> indexFile ;
}

function flushMessage(   headText, annotText, textFirst, joinedText, lineAt, shownCount, cutText, totalBytes, keptPath, previewBytes, fitCount, capCount, preText, headPrefix) {
	if ( ! pendingFlag ) { return ; }
	pendingFlag = 0 ;
	# the head: <ts> | <user> |<annotations> <first line of the text>
	headText = lineList[fromAt] ;
	annotText = headText ;
	sub(/^[0-9.]+ \| [^|]* \|/, "", annotText) ;
	headPrefix = substr(headText, 1, length(headText) - length(annotText)) ;
	textFirst = annotText ;
	preText = "" ;
	while ( match(textFirst, /^ \[[^]]*\]/) ) { preText = preText substr(textFirst, 1, RLENGTH) ; textFirst = substr(textFirst, RLENGTH + 1) ; }
	sub(/^ /, "", textFirst) ;
	headPrefix = headPrefix preText ;
	totalBytes = 0 ;
	for ( lineAt = fromAt ; lineAt <= lastAt ; lineAt++ ) { totalBytes += length(lineList[lineAt]) + 1 ; }
	if ( outputMode == "short" ) {
		joinedText = textFirst ;
		for ( lineAt = fromAt + 1 ; lineAt <= lastAt ; lineAt++ ) {
			if ( lineList[lineAt] !~ /^[ \t\r]*$/ ) { joinedText = joinedText " / " lineList[lineAt] ; }
		}
		cutText = cutAt(joinedText, 160) ;
		if ( cutText != joinedText ) {
			print headPrefix " " cutText " ... (" totalBytes " bytes; " sourceRef ":" msgTs ")" ;
			if ( cutFlag != "" ) { print "cut" > cutFlag ; close(cutFlag) ; }
		} else {
			print headPrefix " " cutText ;
		}
		keepIndex(msgTs " | " msgUser " | " cutText, msgTs) ;
		return ;
	}
	# full: a message that fits the return comes whole, and nothing is made for it
	if ( totalBytes <= longBytes + 0 ) {
		for ( lineAt = fromAt ; lineAt <= lastAt ; lineAt++ ) { print lineList[lineAt] ; }
		keepIndex(msgTs " | " msgUser " | " cutAt(textFirst, 120), msgTs) ;
		return ;
	}
	# one over the threshold: its own file, a preview and a reference in the return
	keptPath = keepDir "/" msgTs ".md" ;
	system("mkdir -p '" keepDir "'") ;
	printf "%s", wholeText(fromAt, lastAt) > keptPath ;
	close(keptPath) ;
	fitCount = 0 ; capCount = 0 ; previewBytes = 0 ;
	for ( lineAt = fromAt ; lineAt <= lastAt ; lineAt++ ) {
		previewBytes += length(lineList[lineAt]) + 1 ;
		if ( previewBytes <= 1024 ) { fitCount = lineAt - fromAt + 1 ; }
		if ( previewBytes <= 3584 ) { capCount = lineAt - fromAt + 1 ; }
	}
	shownCount = ( fitCount > 10 ) ? fitCount : 10 ;
	if ( shownCount > lastAt - fromAt + 1 ) { shownCount = lastAt - fromAt + 1 ; }
	if ( shownCount > capCount ) { shownCount = capCount ; }
	if ( shownCount < 1 ) { shownCount = 1 ; }
	for ( lineAt = fromAt ; lineAt < fromAt + shownCount ; lineAt++ ) {
		if ( lineAt == fromAt && length(lineList[lineAt]) > 3584 ) { print substr(lineList[lineAt], 1, 1024) ; } else { print lineList[lineAt] ; }
	}
	print "  [kept: " keptPath ", " totalBytes " bytes, " ( lastAt - fromAt + 1 ) " lines" ( shownCount < lastAt - fromAt + 1 || length(lineList[fromAt]) > 3584 ? "; the rest is in the file" : "" ) "]" ;
	keepIndex(msgTs " | " msgUser " | " cutAt(textFirst, 120) " -> " keptPath, msgTs) ;
}

BEGIN {
	if ( indexFile != "" ) {
		while ( ( getline knownLine < indexFile ) > 0 ) {
			if ( knownLine ~ /^[0-9]+\.[0-9]+ \| / ) { indexKey = knownLine ; sub(/ .*$/, "", indexKey) ; indexedKey[indexKey] = 1 ; }
		}
		close(indexFile) ;
	}
	lineCount = 0 ;
}

/^[0-9]+\.[0-9]+ \| / {
	flushMessage() ;
	pendingFlag = 1 ;
	fromAt = ++lineCount ;
	lineList[fromAt] = $0 ;
	lastAt = fromAt ;
	msgTs = $1 ;
	msgUser = $0 ;
	sub(/^[0-9.]+ \| /, "", msgUser) ;
	sub(/ \|.*$/, "", msgUser) ;
	next ;
}

pendingFlag {
	lastAt = ++lineCount ;
	lineList[lastAt] = $0 ;
	next ;
}

{
	print ;
}

END {
	flushMessage() ;
}
