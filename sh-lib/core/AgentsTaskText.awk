#!/usr/bin/env awk
# What a board item says its task is, in words, for a post a person reads: its title, and a
# longer text of a few sentences. One reader for every post that says what a session or a
# request is about (AgentsTools.TaskText.decl.include): the event-track start post and the
# permission set post. Loaded after the transcript formatter, for its redaction:
#   LC_ALL=C awk -f AgentsSessionTranscriptFormat.awk -f AgentsTaskText.awk <item file>
# Environment: TASKTEXT_WANT, what is printed, one line or nothing --
#   title   the item's title: its first `# ` heading, without the mark;
#   text    its first paragraph: the first lines after the title that are no heading, up to an
#           empty line or a heading;
#   brief   the first paragraph of a dispatch's own brief, under `## Brief`, after the block the
#           tooling writes ahead of the spawner's words (sh-lib/templates/spawn-brief.document.format.md:
#           from `SPAWN-PREPARE-BRIEF:` to `When done, hand back and Wait until dismissed.`);
#   header  one field of its frontmatter, named by TASKTEXT_FIELD;
#   line    TASKTEXT_VALUE itself, no item read: a description or a comment somebody gave;
#   kept    TASKTEXT_VALUE as a record keeps it: one line, redacted, at most 480 bytes.
# Every value is one line, redacted as the transcript redacts (stlRedact). A title, a header and
# a line are cut as a message is: at 120 bytes, at a character boundary, with an ellipsis. A
# text or a brief is cut at a sentence end: at most 4 sentences and at most 480 bytes, both
# fixed here; a first sentence longer than that is cut at 480 bytes with an ellipsis.

## One line: control characters and runs of spaces as one space, none at either end.
function oneLine( textValue ) {
	gsub( /[\001-\037\177]+/, " ", textValue ) ;
	gsub( /  +/, " ", textValue ) ;
	sub( /^ /, "", textValue ) ;
	sub( / $/, "", textValue ) ;
	return textValue ;
}

## A text cut to capBytes at a character boundary, with an ellipsis.
function cutBytesAt( textValue, capBytes ) {
	if ( length( textValue ) <= capBytes ) { return textValue ; }
	textValue = substr( textValue, 1, capBytes ) ;
	sub( /[\300-\377][\200-\277]*$/, "", textValue ) ;
	sub( / +$/, "", textValue ) ;
	return textValue "\342\200\246" ;
}

## A value somebody gave, as a post shows it.
function shownLine( textValue ) {
	return cutBytesAt( stlRedact( oneLine( textValue ) ), lineBytes ) ;
}

## The first sentences of a text: whole ones, while they fit both limits.
function firstSentences( textValue,    outText, sentenceCount, restText, pieceText ) {
	outText = "" ; sentenceCount = 0 ; restText = textValue ;
	while ( restText != "" && sentenceCount < maxSentences ) {
		if ( match( restText, /[.!?]( |$)/ ) ) {
			pieceText = substr( restText, 1, RSTART ) ;
			restText = substr( restText, RSTART + RLENGTH ) ;
		}
		else { pieceText = restText ; restText = "" ; }
		if ( length( outText ) + length( pieceText ) + ( outText == "" ? 0 : 1 ) > maxBytes ) { break ; }
		outText = outText ( outText == "" ? "" : " " ) pieceText ;
		sentenceCount++ ;
	}
	if ( outText == "" ) { outText = cutBytesAt( textValue, maxBytes ) ; }
	return outText ;
}

BEGIN {
	wantMode = ENVIRON["TASKTEXT_WANT"] ;
	wantField = ENVIRON["TASKTEXT_FIELD"] ;
	## Fixed, never configured: the limits the templates' contracts state.
	maxSentences = 4 ; maxBytes = 480 ; lineBytes = 120 ;
	paragraphText = "" ; foundText = "" ;
	if ( wantMode == "line" || wantMode == "kept" ) {
		foundText = ( wantMode == "line" ) ? shownLine( ENVIRON["TASKTEXT_VALUE"] ) : cutBytesAt( stlRedact( oneLine( ENVIRON["TASKTEXT_VALUE"] ) ), maxBytes ) ;
		if ( foundText != "" ) { print foundText ; }
		givenDone = 1 ;
		exit 0 ;
	}
}

## The frontmatter: between the first line and the next `---`.
NR == 1 && $0 == "---" { inHead = 1 ; next ; }
inHead && $0 == "---" { inHead = 0 ; next ; }
inHead {
	if ( wantMode == "header" && foundText == "" && wantField != "" && index( $0, wantField ": " ) == 1 ) { foundText = substr( $0, length( wantField ) + 3 ) ; }
	next ;
}

wantMode == "header" { exit 0 ; }

wantMode == "title" {
	if ( $0 ~ /^# / ) { foundText = substr( $0, 3 ) ; exit 0 ; }
	next ;
}

wantMode == "text" {
	if ( ! titleSeen ) { if ( $0 ~ /^# / ) { titleSeen = 1 ; } next ; }
	if ( $0 ~ /^#/ || $0 ~ /^[ \t]*$/ ) { if ( paragraphText != "" ) { exit 0 ; } next ; }
	paragraphText = paragraphText ( paragraphText == "" ? "" : " " ) $0 ;
	next ;
}

wantMode == "brief" {
	if ( ! inBrief ) { if ( $0 == "## Brief" ) { inBrief = 1 ; } next ; }
	if ( index( $0, "SPAWN-PREPARE-BRIEF: " ) == 1 ) { inBlock = 1 ; next ; }
	if ( inBlock ) { if ( $0 == "When done, hand back and Wait until dismissed." ) { inBlock = 0 ; } next ; }
	if ( $0 ~ /^#/ || $0 ~ /^[ \t]*$/ ) { if ( paragraphText != "" ) { exit 0 ; } next ; }
	paragraphText = paragraphText ( paragraphText == "" ? "" : " " ) $0 ;
	next ;
}

END {
	if ( givenDone ) { exit 0 ; }
	if ( wantMode == "text" || wantMode == "brief" ) {
		paragraphText = stlRedact( oneLine( paragraphText ) ) ;
		if ( paragraphText != "" ) { print firstSentences( paragraphText ) ; }
		exit 0 ;
	}
	foundText = shownLine( foundText ) ;
	if ( foundText != "" ) { print foundText ; }
}
