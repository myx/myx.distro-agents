#!/usr/bin/env awk

# The verdict of a typed question from its rendered answers: prints "<verdict>\t<author>\t<ts>" or "RETURNED\t\t" (<ts> empty for a click).
# Only a reply's first unquoted line answers: the word alone, or the word, a mark and his words. The owner's rule: "complete first line, or separated by punctuation at least".
# A click counts only ahead of the first reply and never from an asking account. ENVIRON MDAT_VERDICT_: KIND SELECT OPTIONS AUTHORS ASKING WORDS FOLDER PROJECT CONTACT CHOSEN.

function lowerText( lineText,    upperSet, lowerSet, outText, charIndex, oneChar, charAt ) {
	upperSet = "ABCDEFGHIJKLMNOPQRSTUVWXYZ" ;
	lowerSet = "abcdefghijklmnopqrstuvwxyz" ;
	outText = "" ;
	for ( charIndex = 1 ; charIndex <= length( lineText ) ; charIndex++ ) {
		oneChar = substr( lineText, charIndex, 1 ) ;
		charAt = index( upperSet, oneChar ) ;
		outText = outText ( charAt > 0 ? substr( lowerSet, charAt, 1 ) : oneChar ) ;
	}
	return outText ;
}

## An option's answering word: its line's first word, "- " and closing marks off, lowered.
function optionWordOf( optionLine,    oneToken ) {
	oneToken = optionLine ;
	sub( /^- /, "", oneToken ) ;
	sub( /[ \t].*$/, "", oneToken ) ;
	while ( oneToken ~ /[.,!;:]$/ ) { sub( /[.,!;:]$/, "", oneToken ) ; }
	return lowerText( oneToken ) ;
}

## The length of the send header a message starts with, 0 for none (written by AgentsTools.MemberCommsSlack.decl.include).
function sendHeaderLength( lineText,    arrowAt, fromPart, toPart, endAt ) {
	arrowAt = index( lineText, " → " ) ;
	if ( arrowAt == 0 ) { return 0 ; }
	fromPart = substr( lineText, 1, arrowAt - 1 ) ;
	## The author line may end in the origin routine of the sending run, ` (work-duty)` (AgentsDismissalMatch.awk, the same form).
	if ( fromPart !~ /^([^ ]+ )?\*_[^*]+_\* @[^ ]+( \([^)]*\))?$/ && fromPart !~ /^((:[A-Za-z0-9_+-]+:|[^ -~]+) )?\*_[^*]+_\*( \([^)]*\))?$/ ) { return 0 ; }
	toPart = substr( lineText, arrowAt + length( " → " ) ) ;
	endAt = index( toPart, ". " ) ;
	if ( endAt > 0 ) { return arrowAt + length( " → " ) + endAt ; }
	return ( substr( toPart, length( toPart ), 1 ) == "." ) ? length( lineText ) : 0 ;
}

BEGIN {
	askKind = ENVIRON["MDAT_VERDICT_KIND"] ;
	wordsWanted = ( ENVIRON["MDAT_VERDICT_WORDS"] != "" ) ;
	recommendedWord = "" ;
	numberTotal = 0 ;
	optionTotal = split( ENVIRON["MDAT_VERDICT_OPTIONS"], optionLines, "\n" ) ;
	for ( optionIndex = 1 ; optionIndex <= optionTotal ; optionIndex++ ) {
		optionWord = optionWordOf( optionLines[optionIndex] ) ;
		if ( optionWord != "" ) {
			optionSet[optionWord] = 1 ;
			if ( recommendedWord == "" && index( lowerText( optionLines[optionIndex] ), "(recommended)" ) ) { recommendedWord = optionWord ; }
		}
		## The options by number, as the post numbers them: an empty line is none.
		if ( optionLines[optionIndex] == "" ) { continue ; }
		numberWord[++numberTotal] = optionWord ;
		## The option's whole line, as the post shows it: a reply that is that line names it.
		optionLine = lowerText( optionLines[optionIndex] ) ;
		sub( /^- /, "", optionLine ) ;
		sub( /^[ \t]+/, "", optionLine ) ;
		sub( /[ \t]+$/, "", optionLine ) ;
		numberLine[numberTotal] = optionLine ;
	}
	split( "ok okay yes agree agreed confirm confirmed correct", affirmWords, " " ) ;
	for ( affirmIndex in affirmWords ) { affirmSet[affirmWords[affirmIndex]] = 1 ; }
	affirmTotal = split( "+1 thumbsup ok_hand white_check_mark", affirmReactions, " " ) ;
	for ( affirmIndex in affirmReactions ) { affirmReactionSet[affirmReactions[affirmIndex]] = 1 ; }
	## `<emoji>:<verdict>` a row, first judged first. A readback, and a question of the yes-no form, reads the affirmations as yes.
	clickRows["permission"] = "x:deny one:allow-once repeat:allow-session file_folder:allow-folder building_construction:allow-project bust_in_silhouette:allow-contact" ;
	clickRows["permission-set"] = "x:deny unlock:allow-set" ;
	clickRows["proposal"] = "x:rejected white_check_mark:approved" ;
	clickRows["change"] = "x:reject +1:approve thumbsup:approve white_check_mark:approve" ;
	clickRows["undo"] = "x:reject +1:accept thumbsup:accept leftwards_arrow_with_hook:rework" ;
	clickRows["review"] = "+1:accept thumbsup:accept leftwards_arrow_with_hook:return x:reject" ;
	clickRows["readback"] = "" ;
	for ( affirmIndex = 1 ; affirmIndex <= affirmTotal ; affirmIndex++ ) { clickRows["readback"] = clickRows["readback"] affirmReactions[affirmIndex] ":yes " ; }
	clickRows["readback"] = clickRows["readback"] "x:no" ;
	verdictTs = "" ;
	if ( askKind == "readback" ) { optionSet["yes"] = 1 ; optionSet["no"] = 1 ; optionSet["edit"] = 1 ; }
	else if ( askKind == "permission" ) { optionSet["deny"] = 1 ; optionSet["allow-once"] = 1 ; optionSet["allow-session"] = 1 ; optionSet["allow-task"] = 1 ; }
	folderOffered = ( askKind == "permission" && ENVIRON["MDAT_VERDICT_FOLDER"] != "" ) ;
	projectOffered = ( askKind == "permission" && ENVIRON["MDAT_VERDICT_PROJECT"] != "" ) ;
	contactOffered = ( askKind == "permission" && ENVIRON["MDAT_VERDICT_CONTACT"] != "" ) ;
	if ( contactOffered ) { optionSet["allow-contact"] = 1 ; }
	if ( projectOffered ) { optionSet["allow-project"] = 1 ; }
	if ( folderOffered ) { optionSet["allow-folder"] = 1 ; }
	else if ( askKind == "permission-set" ) { optionSet["deny"] = 1 ; optionSet["allow-set"] = 1 ; optionSet["edit"] = 1 ; }
	else if ( askKind == "proposal" ) { optionSet["approved"] = 1 ; optionSet["rejected"] = 1 ; }
	else if ( askKind == "change" ) { optionSet["approve"] = 1 ; optionSet["reject"] = 1 ; }
	else if ( askKind == "undo" ) { optionSet["accept"] = 1 ; optionSet["reject"] = 1 ; optionSet["rework"] = 1 ; }
	authorTotal = split( ENVIRON["MDAT_VERDICT_AUTHORS"], authorList, " " ) ;
	for ( authorIndex = 1 ; authorIndex <= authorTotal ; authorIndex++ ) { authorSet[authorList[authorIndex]] = 1 ; }
	askingTotal = split( ENVIRON["MDAT_VERDICT_ASKING"], askingList, " " ) ;
	for ( askingIndex = 1 ; askingIndex <= askingTotal ; askingIndex++ ) { askingSet[askingList[askingIndex]] = 1 ; }
	## A plain question takes a verdict only by its answer form.
	answerForm = ( askKind == "question" ) ? ENVIRON["MDAT_VERDICT_SELECT"] : "" ;
	split( "one two three four five six seven eight nine keycap_ten", numberNames, " " ) ;
	## The rows of this kind: a question of the yes-no form takes the readback's.
	clickKind = ( askKind == "readback" || answerForm == "yes-no" ) ? "readback" : askKind ;
	clickTotal = ( clickKind in clickRows ) ? split( clickRows[clickKind], clickList, " " ) : 0 ;
	for ( clickIndex = 1 ; clickIndex <= clickTotal ; clickIndex++ ) {
		clickName[clickIndex] = clickList[clickIndex] ; sub( /:.*$/, "", clickName[clickIndex] ) ;
		clickVerdict[clickIndex] = clickList[clickIndex] ; sub( /^[^:]*:/, "", clickVerdict[clickIndex] ) ;
		verdictOfClick[clickName[clickIndex]] = clickVerdict[clickIndex] ;
	}
	## THE CHOSEN OPTION'S EMOJI (MDAT_VERDICT_CHOSEN): read off the same rows, and the numbers of the options it names.
	chosenText = ENVIRON["MDAT_VERDICT_CHOSEN"] ;
	if ( chosenText != "" ) {
		chosenMode = 1 ;
		sub( / -- .*$/, "", chosenText ) ;
		chosenTotal = split( lowerText( chosenText ), chosenWords, " " ) ;
		for ( chosenIndex = 1 ; chosenIndex <= chosenTotal ; chosenIndex++ ) {
			for ( clickIndex = 1 ; clickIndex <= clickTotal ; clickIndex++ ) { if ( clickVerdict[clickIndex] == chosenWords[chosenIndex] ) { print clickName[clickIndex] ; } ; }
			if ( clickTotal == 0 ) { for ( numberIndex = 1 ; numberIndex <= numberTotal && numberIndex <= 10 ; numberIndex++ ) { if ( numberWord[numberIndex] == chosenWords[chosenIndex] ) { print numberNames[numberIndex] ; } ; } ; }
		}
		exit 0 ;
	}
	## The marks of more than one byte that close a word or stand after it.
	longMarks[1] = "…" ; longMarks[2] = "–" ; longMarks[3] = "—" ;
	verdictText = "" ;
	verdictAuthor = "" ;
}

## The option a number names, `#` and a mark after it allowed; 0 for anything else.
function numberOf( oneToken ) {
	sub( /^#/, "", oneToken ) ;
	sub( /[.,!;:)]+$/, "", oneToken ) ;
	if ( oneToken !~ /^[0-9]+$/ || length( oneToken ) > 4 ) { return 0 ; }
	return ( oneToken + 0 >= 1 && oneToken + 0 <= numberTotal && numberWord[oneToken + 0] != "" ) ? oneToken + 0 : 0 ;
}

## The first accepted account that holds one reaction on the question, or "".
function holderOf( emojiName,    heldIndex ) {
	for ( heldIndex = 1 ; heldIndex <= heldTotal ; heldIndex++ ) {
		if ( ( heldOrder[heldIndex], emojiName ) in heldClicks ) { return heldOrder[heldIndex] ; }
	}
	return "" ;
}

## The options one account holds by number click, in option order; sets pickedCount.
function pickedBy( heldUser,    numberIndex, pickedWords ) {
	pickedWords = "" ; pickedCount = 0 ;
	for ( numberIndex = 1 ; numberIndex <= numberTotal && numberIndex <= 10 ; numberIndex++ ) {
		if ( ( ( heldUser, numberNames[numberIndex] ) in heldClicks ) && numberWord[numberIndex] != "" ) {
			pickedWords = pickedWords ( pickedCount++ ? " " : "" ) numberWord[numberIndex] ;
		}
	}
	return pickedWords ;
}

## The options a reply to a many question names; "" when any word is neither a number nor an option's first word.
function manyOf( lineText,    hisWords, wordTotal, wordIndex, oneWord, numberIndex, takenSet, pickedWords, pickedAny ) {
	wordTotal = split( lowerText( lineText ), hisWords, /[ \t,]+/ ) ;
	for ( wordIndex = 1 ; wordIndex <= wordTotal ; wordIndex++ ) {
		oneWord = hisWords[wordIndex] ;
		if ( oneWord == "" ) { continue ; }
		sub( /[.!;:]+$/, "", oneWord ) ;
		numberIndex = 0 ;
		if ( oneWord in optionSet ) {
			for ( numberIndex = 1 ; numberIndex <= numberTotal ; numberIndex++ ) { if ( numberWord[numberIndex] == oneWord ) { break ; } ; }
		}
		if ( numberIndex < 1 || numberIndex > numberTotal ) { numberIndex = numberOf( oneWord ) ; }
		if ( numberIndex == 0 ) { return "" ; }
		takenSet[numberIndex] = 1 ;
	}
	pickedWords = "" ; pickedAny = 0 ;
	for ( numberIndex = 1 ; numberIndex <= numberTotal ; numberIndex++ ) {
		if ( numberIndex in takenSet ) { pickedWords = pickedWords ( pickedAny++ ? " " : "" ) numberWord[numberIndex] ; }
	}
	return pickedWords ;
}

## Judged once all reactions are read; the tooling's own placed emoji is never an answer.
function judgeReactions(    lineIndex, emojiName, heldUser, heldIndex, pickedWords, clickIndex, pickedSeen ) {
	if ( reactionsJudged ) { return ; }
	reactionsJudged = 1 ;
	if ( verdictText != "" || reactionTotal == 0 ) { return ; }
	if ( askKind == "permission" || askKind == "permission-set" || askKind == "proposal" || askKind == "change" || askKind == "undo" ) {
		## The first held row of the table wins: the refusing click stands first, so two clicks never widen a grant.
		for ( clickIndex = 1 ; clickIndex <= clickTotal ; clickIndex++ ) {
			if ( answerOf( clickVerdict[clickIndex], 0 ) != clickVerdict[clickIndex] ) { continue ; }
			if ( ( heldUser = holderOf( clickName[clickIndex] ) ) != "" ) { verdictText = clickVerdict[clickIndex] ; verdictAuthor = heldUser ; return ; }
		}
		return ;
	}
	if ( askKind == "review" ) {
		## One verdict is the answer. Two held by one account name none.
		for ( heldIndex = 1 ; heldIndex <= heldTotal ; heldIndex++ ) {
			heldUser = heldOrder[heldIndex] ; pickedWords = "" ; pickedCount = 0 ; pickedSeen = " " ;
			for ( clickIndex = 1 ; clickIndex <= clickTotal ; clickIndex++ ) {
				if ( ! ( ( heldUser, clickName[clickIndex] ) in heldClicks ) || index( pickedSeen, " " clickVerdict[clickIndex] " " ) ) { continue ; }
				pickedWords = clickVerdict[clickIndex] ; pickedCount++ ; pickedSeen = pickedSeen pickedWords " " ;
			}
			if ( pickedCount == 1 ) { verdictText = pickedWords ; verdictAuthor = heldUser ; return ; }
		}
		return ;
	}
	if ( answerForm == "many" ) {
		## Sent only by its send mark, and only with a number held beside it.
		for ( heldIndex = 1 ; heldIndex <= heldTotal ; heldIndex++ ) {
			heldUser = heldOrder[heldIndex] ;
			if ( ! ( ( heldUser, "ok" ) in heldClicks ) && ! ( ( heldUser, "white_check_mark" ) in heldClicks ) ) { continue ; }
			pickedWords = pickedBy( heldUser ) ;
			if ( pickedCount > 0 ) { verdictText = pickedWords ; verdictAuthor = heldUser ; return ; }
		}
		return ;
	}
	if ( askKind == "decision" || answerForm == "one" ) {
		## One number is the choice. Two held by one account name none.
		for ( heldIndex = 1 ; heldIndex <= heldTotal ; heldIndex++ ) {
			heldUser = heldOrder[heldIndex] ;
			pickedWords = pickedBy( heldUser ) ;
			if ( pickedCount == 1 ) { verdictText = pickedWords ; verdictAuthor = heldUser ; return ; }
		}
	}
	for ( lineIndex = 1 ; lineIndex <= reactionTotal ; lineIndex++ ) {
		emojiName = reactionNames[lineIndex] ;
		if ( clickKind == "readback" && ( emojiName in verdictOfClick ) ) { verdictText = verdictOfClick[emojiName] ; }
		else if ( askKind == "decision" && ( emojiName in affirmReactionSet ) && recommendedWord != "" ) { verdictText = recommendedWord ; }
		if ( verdictText != "" ) { verdictAuthor = reactionFirst[lineIndex] ; return ; }
	}
}

verdictText != "" { next ; }

! replySeen && index( $0, "reaction on the question: [reactions: " ) == 1 {
	reactionName = substr( $0, length( "reaction on the question: [reactions: " ) + 1 ) ;
	sub( / .*$/, "", reactionName ) ;
	reactionUsers = $0 ;
	sub( /^.*\(/, "", reactionUsers ) ;
	sub( /\)\]$/, "", reactionUsers ) ;
	reactionAuthor = "" ;
	sub( /::skin-tone-[0-9]+$/, "", reactionName ) ;
	reactionUserTotal = split( reactionUsers, reactionList, "," ) ;
	for ( reactionIndex = 1 ; reactionIndex <= reactionUserTotal ; reactionIndex++ ) {
		reactionUser = reactionList[reactionIndex] ;
		if ( ! ( reactionUser in authorSet ) || ( reactionUser in askingSet ) ) { continue ; }
		if ( reactionAuthor == "" ) { reactionAuthor = reactionUser ; }
		heldClicks[reactionUser, reactionName] = 1 ;
		if ( ! ( reactionUser in heldSeen ) ) { heldSeen[reactionUser] = 1 ; heldOrder[++heldTotal] = reactionUser ; }
	}
	if ( reactionAuthor == "" ) { next ; }
	## Kept until every reaction is read: several of them may be one answer.
	reactionNames[++reactionTotal] = reactionName ;
	reactionFirst[reactionTotal] = reactionAuthor ;
	next ;
}

## A reply is judged once all of its lines are read.
/^[0123456789]+\.[0123456789]+ \| [^|]* \| / {
	judgeReactions() ;
	judgeMessage() ;
	replySeen = 1 ;
	messageTs = $1 ;
	messageAuthor = $0 ;
	sub( /^[^|]*\| /, "", messageAuthor ) ;
	sub( / \|.*$/, "", messageAuthor ) ;
	messageText = $0 ;
	sub( /^[^|]*\| [^|]*\| /, "", messageText ) ;
	## Leading mentions and annotation blocks are not the answer.
	while ( messageText ~ /^( |<@[^>]*>|\[[^]]*\])/ ) { sub( /^( |<@[^>]*>|\[[^]]*\])/, "", messageText ) ; }
	## Nor is a member's send header: where it is the whole line, the reply starts on the next.
	messageText = substr( messageText, sendHeaderLength( messageText ) + 1 ) ;
	messageCount = 1 ;
	messageLine[1] = messageText ;
	next ;
}

## Any other line belongs to the reply above it.
messageCount > 0 { messageLine[++messageCount] = $0 ; next ; }

## The first line that is no quote heading the reply (blank, ">", "&gt;", a ``` block): its index, its text in firstText.
function firstUnquoted( replyLines, lineTotal,    lineAt, lineText, inFence, restText, closeAt ) {
	inFence = 0 ; firstText = "" ;
	for ( lineAt = 1 ; lineAt <= lineTotal ; lineAt++ ) {
		lineText = replyLines[lineAt] ;
		if ( inFence ) {
			closeAt = index( lineText, "```" ) ;
			if ( closeAt == 0 ) { continue ; }
			inFence = 0 ;
			lineText = substr( lineText, closeAt + 3 ) ;
		} else {
			sub( /^[ \t]+/, "", lineText ) ;
			if ( substr( lineText, 1, 3 ) == "```" ) {
				restText = substr( lineText, 4 ) ;
				closeAt = index( restText, "```" ) ;
				if ( closeAt == 0 ) { inFence = 1 ; continue ; }
				lineText = substr( restText, closeAt + 3 ) ;
			}
		}
		sub( /^[ \t]+/, "", lineText ) ;
		if ( lineText == "" || lineText ~ /^(>|&gt;)/ ) { continue ; }
		firstText = lineText ;
		return lineAt ;
	}
	return 0 ;
}

## The length of the closing mark a word ends with, or 0.
function closingMark( oneToken,    markIndex, markLength ) {
	if ( oneToken ~ /[.,!;:]$/ ) { return 1 ; }
	for ( markIndex = 1 ; markIndex <= 3 ; markIndex++ ) {
		markLength = length( longMarks[markIndex] ) ;
		if ( length( oneToken ) >= markLength && substr( oneToken, length( oneToken ) - markLength + 1 ) == longMarks[markIndex] ) { return markLength ; }
	}
	return 0 ;
}

## An answering line by its first word: "alone", "marked" (a mark, then his words) or "" (more words, no mark).
function lineShape( lineText,    oneToken, restText, markLength, hasMark, dashWord ) {
	sub( /^[ \t]+/, "", lineText ) ;
	sub( /[ \t]+$/, "", lineText ) ;
	oneToken = lineText ;
	sub( /[ \t].*$/, "", oneToken ) ;
	restText = substr( lineText, length( oneToken ) + 1 ) ;
	sub( /^[ \t]+/, "", restText ) ;
	hasMark = 0 ;
	while ( ( markLength = closingMark( oneToken ) ) > 0 ) { oneToken = substr( oneToken, 1, length( oneToken ) - markLength ) ; hasMark = 1 ; }
	shapeWord = lowerText( oneToken ) ;
	shapeRest = restText ;
	if ( ! hasMark && restText != "" ) {
		## a dash standing as a word of its own is a mark too
		dashWord = restText ;
		sub( /[ \t].*$/, "", dashWord ) ;
		if ( ! ( dashWord ~ /^-+$/ || dashWord == longMarks[2] || dashWord == longMarks[3] ) ) { return "" ; }
		shapeRest = substr( restText, length( dashWord ) + 1 ) ;
		sub( /^[ \t]+/, "", shapeRest ) ;
	}
	return ( shapeRest == "" ) ? "alone" : "marked" ;
}

## What one word answers for the kind asked, or ""; with plain set a plain affirmation counts where the kind has one.
function answerOf( oneToken, takesPlain ) {
	if ( askKind == "readback" || answerForm == "yes-no" ) {
		if ( oneToken == "yes" || oneToken == "no" || ( oneToken == "edit" && askKind == "readback" ) ) { return oneToken ; }
		return ( takesPlain && ( oneToken in affirmSet ) ) ? "yes" : "" ;
	}
	if ( askKind == "permission" ) { return ( oneToken == "deny" || oneToken == "allow-once" || oneToken == "allow-session" || oneToken == "allow-task" || ( oneToken == "allow-folder" && folderOffered ) || ( oneToken == "allow-project" && projectOffered ) || ( oneToken == "allow-contact" && contactOffered ) ) ? oneToken : "" ; }
	if ( askKind == "permission-set" ) { return ( oneToken == "deny" || oneToken == "allow-set" || oneToken == "edit" ) ? oneToken : "" ; }
	if ( askKind == "proposal" ) { return ( oneToken == "approved" || oneToken == "approve" ) ? "approved" : ( ( oneToken == "rejected" || oneToken == "reject" ) ? "rejected" : "" ) ; }
	if ( askKind == "change" ) { return ( oneToken == "approve" || oneToken == "approved" ) ? "approve" : ( ( oneToken == "reject" || oneToken == "rejected" ) ? "reject" : "" ) ; }
	if ( askKind == "review" ) { return ( oneToken == "accept" || oneToken == "return" || oneToken == "reject" ) ? oneToken : "" ; }
	if ( askKind == "undo" ) { return ( oneToken == "accept" || oneToken == "reject" || oneToken == "rework" ) ? oneToken : "" ; }
	if ( askKind == "decision" || answerForm == "one" ) {
		if ( oneToken in optionSet ) { return oneToken ; }
		return ( takesPlain && askKind == "decision" && recommendedWord != "" && ( oneToken in affirmSet ) ) ? recommendedWord : "" ;
	}
	return "" ;
}

## The option whose whole line a reply's first line is, one closing mark aside, or 0.
function optionLineOf( lineText,    numberIndex ) {
	lineText = lowerText( lineText ) ;
	sub( /^[ \t]+/, "", lineText ) ;
	sub( /[ \t]+$/, "", lineText ) ;
	for ( numberIndex = 1 ; numberIndex <= numberTotal ; numberIndex++ ) {
		if ( numberLine[numberIndex] == "" ) { continue ; }
		if ( lineText == numberLine[numberIndex] ) { return numberIndex ; }
		if ( length( lineText ) == length( numberLine[numberIndex] ) + 1 && index( lineText, numberLine[numberIndex] ) == 1 && lineText ~ /[.,!;:]$/ ) { return numberIndex ; }
	}
	return 0 ;
}

function judgeMessage(    replyText, replyWord, replyRest, lineKind, givenAnswer, otherAnswer, hisWords, optionAt ) {
	if ( messageCount == 0 ) { return ; }
	messageTotal = messageCount ; messageCount = 0 ;
	if ( verdictText != "" || firstUnquoted( messageLine, messageTotal ) == 0 ) { return ; }
	replyText = firstText ;
	if ( ( askKind == "question" || askKind == "" ) && answerForm == "" && optionTotal == 0 ) {
		## A plain question with no answer form takes the whole line.
		verdictText = replyText ;
		gsub( /\t/, " ", verdictText ) ;
	} else if ( answerForm == "many" ) {
		## A selection of several keeps its own rule: its whole line is the answer.
		verdictText = manyOf( replyText ) ;
	} else {
		lineKind = lineShape( replyText ) ;
		if ( shapeWord == "i" && lineKind == "" ) {
			## "I agree": a plain affirmation after a leading "I" is read as it is alone.
			lineKind = lineShape( shapeRest ) ;
			if ( ! ( shapeWord in affirmSet ) ) { lineKind = "" ; shapeWord = "" ; }
		}
		givenAnswer = ( lineKind != "" ) ? answerOf( shapeWord, 1 ) : "" ;
		hisWords = shapeRest ;
		if ( givenAnswer != "" && hisWords != "" ) {
			## Two answers on one line are none.
			lineKind = lineShape( hisWords ) ;
			otherAnswer = ( lineKind != "" ) ? answerOf( shapeWord, 0 ) : "" ;
			if ( otherAnswer == "" && lineKind != "" && ( askKind == "decision" || answerForm == "one" ) && numberOf( shapeWord ) > 0 ) { otherAnswer = numberWord[numberOf( shapeWord )] ; }
			if ( otherAnswer != "" && otherAnswer != givenAnswer ) { givenAnswer = "" ; }
		}
		if ( givenAnswer != "" ) {
			## His words: always with a correction, an edit, a proposal's and a review's verdict; else only for a caller that keeps them.
			gsub( /\t/, " ", hisWords ) ;
			if ( ! wordsWanted && ! ( ( askKind == "readback" && givenAnswer == "edit" ) || ( askKind == "permission-set" && givenAnswer == "edit" ) || askKind == "proposal" || askKind == "review" || askKind == "undo" ) ) { hisWords = "" ; }
			verdictText = givenAnswer ( hisWords != "" ? " -- " hisWords : "" ) ;
		} else if ( askKind == "decision" || answerForm == "one" ) {
			replyWord = replyText ;
			sub( /[ \t].*$/, "", replyWord ) ;
			replyRest = substr( replyText, length( replyWord ) + 1 ) ;
			replyWord = lowerText( replyWord ) ;
			if ( ( optionAt = optionLineOf( replyText ) ) > 0 ) { verdictText = numberWord[optionAt] ; }
			else if ( ! ( answerOf( replyWord, 1 ) != "" ) && numberOf( replyWord ) > 0 ) {
				## A number keeps its own rule: the first word, whatever follows it.
				verdictText = numberWord[numberOf( replyWord )] ;
				sub( /^[ \t]+/, "", replyRest ) ;
				sub( /^[-:,.;!]+[ \t]*/, "", replyRest ) ;
				gsub( /\t/, " ", replyRest ) ;
				if ( wordsWanted && replyRest != "" ) { verdictText = verdictText " -- " replyRest ; }
			}
		}
	}
	if ( verdictText != "" ) { verdictAuthor = messageAuthor ; verdictTs = messageTs ; }
}

END {
	if ( chosenMode ) { exit 0 ; }
	judgeReactions() ;
	judgeMessage() ;
	printf "%s\t%s\t%s\n", ( verdictText != "" ? verdictText : "RETURNED" ), verdictAuthor, verdictTs ;
}
