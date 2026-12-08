#!/usr/bin/env awk
# One tracking post, from templates/event-track.post.format.md (its `# Contract` is the rules) and the transcript lines:
# Slack blocks, their short text and a plain-text rendering, or rows with ETP_ROWS. Exit 3: no block for the kind.
# Run with LC_ALL=C after AgentsSessionTranscriptFormat.awk, AgentsSlackDate.awk and AgentsToolingTemplateFill.awk;
# inputs and outputs: MAGIC.md, "sh-lib/event-track/AgentsEventTrackPostFill.awk".

## Slack's control characters, as the entities Slack decodes.
function escapeText( rawText ) {
	gsub( /&/, "\\&amp;", rawText ) ;
	gsub( /</, "\\&lt;", rawText ) ;
	gsub( />/, "\\&gt;", rawText ) ;
	return rawText ;
}

## A value as mrkdwn, escaped only where it lands; inside a code span a backtick becomes U+02CB.
function cleanValue( rawText ) {
	gsub( /[\t\r\n\001]/, " ", rawText ) ;
	rawText = escapeText( rawText ) ;
	if ( ttInCode ) { gsub( /`/, "\313\213", rawText ) ; }
	return rawText ;
}

## UTF-16 length of a UTF-8 text, as Slack counts: a character outside the BMP is two.
function charLength( rawText,    astralCount ) {
	gsub( /[\200-\277]/, "", rawText ) ;
	astralCount = gsub( /[\360-\367]/, "", rawText ) ;
	return length( rawText ) + 2 * astralCount ;
}

## Cut to capBytes at a character boundary, never inside a Slack date token.
function cutBytes( rawText, capBytes ) {
	if ( capBytes <= 0 || length( rawText ) <= capBytes ) { return rawText ; }
	rawText = substr( rawText, 1, sldCutAt( rawText, capBytes ) ) ;
	sub( /[\300-\377][\200-\277]*$/, "", rawText ) ;
	return rawText "\342\200\246" ;
}

## An operation's text: one line, redacted, then cut.
function cutText( rawText, capBytes ) {
	gsub( /[\001-\037\177]/, " ", rawText ) ;
	rawText = stlRedact( rawText ) ;
	sub( /^ +/, "", rawText ) ;
	sub( / +$/, "", rawText ) ;
	return cutBytes( rawText, capBytes ) ;
}

function lastSlash( pathText,    slashAt, foundAt ) {
	foundAt = 0 ;
	while ( ( slashAt = index( substr( pathText, foundAt + 1 ), "/" ) ) > 0 ) { foundAt += slashAt ; }
	return foundAt ;
}

## A path as its last component, with its parent when that is 10 bytes or shorter.
function shortPath( pathText,    slashAt, baseText, parentText ) {
	sub( /\/+$/, "", pathText ) ;
	slashAt = lastSlash( pathText ) ;
	if ( slashAt == 0 ) { return cutText( pathText, 60 ) ; }
	baseText = substr( pathText, slashAt + 1 ) ;
	parentText = substr( pathText, 1, slashAt - 1 ) ;
	parentText = substr( parentText, lastSlash( parentText ) + 1 ) ;
	if ( length( baseText ) <= 10 && parentText != "" ) { baseText = parentText "/" baseText ; }
	return cutText( baseText, 60 ) ;
}

function sizeText( byteCount,    numText ) {
	if ( byteCount !~ /^[0-9]+$/ ) { return "" ; }
	byteCount = byteCount + 0 ;
	if ( byteCount < 1024 ) { return byteCount " B" ; }
	if ( byteCount < 10240 ) { numText = sprintf( "%.1f", byteCount / 1024 ) ; sub( /\.0$/, "", numText ) ; return numText " KB" ; }
	if ( byteCount < 1048576 ) { return int( byteCount / 1024 + 0.5 ) " KB" ; }
	if ( byteCount < 10485760 ) { numText = sprintf( "%.1f", byteCount / 1048576 ) ; sub( /\.0$/, "", numText ) ; return numText " MB" ; }
	return int( byteCount / 1048576 + 0.5 ) " MB" ;
}

function countText( countValue,    numText ) {
	if ( countValue !~ /^[0-9]+$/ ) { return "" ; }
	countValue = countValue + 0 ;
	if ( countValue < 1000 ) { return countValue "" ; }
	if ( countValue < 10000 ) { numText = sprintf( "%.1f", countValue / 1000 ) ; sub( /\.0$/, "", numText ) ; return numText "K" ; }
	if ( countValue < 1000000 ) { return int( countValue / 1000 + 0.5 ) "K" ; }
	if ( countValue < 10000000 ) { numText = sprintf( "%.1f", countValue / 1000000 ) ; sub( /\.0$/, "", numText ) ; return numText "M" ; }
	return int( countValue / 1000000 + 0.5 ) "M" ;
}

function pluralText( countValue, oneWord, manyWord ) {
	if ( countValue !~ /^[0-9]+$/ ) { return "" ; }
	return countValue " " ( countValue + 0 == 1 ? oneWord : manyWord ) ;
}

## `in=… cache-read=… cache-write=… out=…` as `in … · cache … · out …`, the rest kept.
function tokensText( tokensLine,    wordCount, wordList, wordNo, inCount, cacheCount, outCount, restText, seenCount ) {
	wordCount = split( tokensLine, wordList, " " ) ;
	inCount = 0 ; cacheCount = 0 ; outCount = 0 ; restText = "" ; seenCount = 0 ;
	for ( wordNo = 1 ; wordNo <= wordCount ; wordNo++ ) {
		if ( wordList[wordNo] ~ /^in=[0-9]+$/ ) { inCount = substr( wordList[wordNo], 4 ) + 0 ; seenCount++ ; }
		else if ( wordList[wordNo] ~ /^cache-(read|write)=[0-9]+$/ ) { cacheCount += substr( wordList[wordNo], index( wordList[wordNo], "=" ) + 1 ) + 0 ; seenCount++ ; }
		else if ( wordList[wordNo] ~ /^out=[0-9]+$/ ) { outCount = substr( wordList[wordNo], 5 ) + 0 ; seenCount++ ; }
		else { restText = restText " " wordList[wordNo] ; }
	}
	if ( seenCount == 0 ) { return tokensLine ; }
	return "in " countText( inCount ) " \302\267 cache " countText( cacheCount ) " \302\267 out " countText( outCount ) restText ;
}

## ---- the transcript line, parsed ----

## The quoted value opening at lineScan["pos"], unescaped; the position is left past its closing quote.
function quotedValue( lineText, lineScan,    outText, textLength, oneChar, charAt ) {
	outText = "" ; textLength = length( lineText ) ; charAt = lineScan["pos"] + 1 ;
	while ( charAt <= textLength ) {
		oneChar = substr( lineText, charAt, 1 ) ;
		if ( oneChar == "\\" && charAt < textLength ) { outText = outText substr( lineText, charAt + 1, 1 ) ; charAt += 2 ; continue ; }
		if ( oneChar == "\"" ) { charAt++ ; break ; }
		outText = outText oneChar ; charAt++ ;
	}
	lineScan["pos"] = charAt ;
	return outText ;
}

## The next bare word from lineScan["pos"], which is left past it.
function nextWord( lineText, lineScan,    charAt, spaceAt ) {
	charAt = lineScan["pos"] ;
	while ( substr( lineText, charAt, 1 ) == " " ) { charAt++ ; }
	spaceAt = index( substr( lineText, charAt ), " " ) ;
	if ( spaceAt == 0 ) { lineScan["pos"] = length( lineText ) + 1 ; return substr( lineText, charAt ) ; }
	lineScan["pos"] = charAt + spaceAt ;
	return substr( lineText, charAt, spaceAt - 1 ) ;
}

## The key=value fields from lineScan["pos"] into evField, up to the first bare word.
function parseFields( lineText, lineScan,    charAt, textLength, keyStart, keyName, valueText ) {
	textLength = length( lineText ) ; charAt = lineScan["pos"] ;
	while ( 1 ) {
		while ( substr( lineText, charAt, 1 ) == " " ) { charAt++ ; }
		if ( charAt > textLength ) { break ; }
		keyStart = charAt ;
		while ( charAt <= textLength && substr( lineText, charAt, 1 ) ~ /[A-Za-z0-9_-]/ ) { charAt++ ; }
		if ( charAt == keyStart || substr( lineText, charAt, 1 ) != "=" ) { charAt = keyStart ; break ; }
		keyName = substr( lineText, keyStart, charAt - keyStart ) ;
		lineScan["pos"] = charAt + 1 ;
		if ( substr( lineText, charAt + 1, 1 ) == "\"" ) { valueText = quotedValue( lineText, lineScan ) ; }
		else { valueText = nextWord( lineText, lineScan ) ; }
		charAt = lineScan["pos"] ;
		if ( ! ( keyName in evField ) ) { evField[keyName] = valueText ; evKeys[++evKeyCount] = keyName ; }
	}
	lineScan["pos"] = charAt ;
}

function firstBody(    bodyNo ) {
	for ( bodyNo = 1 ; bodyNo <= curBodyCount ; bodyNo++ ) { if ( curBody[bodyNo] !~ /^[ \t]*$/ ) { return curBody[bodyNo] ; } ; }
	return "" ;
}

function bodyValue( linePrefix,    bodyNo ) {
	for ( bodyNo = 1 ; bodyNo <= curBodyCount ; bodyNo++ ) { if ( index( curBody[bodyNo], linePrefix ) == 1 ) { return substr( curBody[bodyNo], length( linePrefix ) + 1 ) ; } ; }
	return "" ;
}

## ---- what a Wait waited on, and what it got ----

## A message as its reader wants it: fallbacks, entities decoded, link labels, no author line; msgSender["name"] is its [sender: …].
function slackText( msgText, msgSender,    linkText, labelAt ) {
	msgSender["name"] = "" ;
	msgText = sldFallbacks( msgText ) ;
	gsub( /&lt;/, "<", msgText ) ; gsub( /&gt;/, ">", msgText ) ; gsub( /&amp;/, "\\&", msgText ) ;
	sub( /^[ \t]+/, "", msgText ) ;
	if ( match( msgText, /^\[sender: [^]]*\]/ ) ) { msgSender["name"] = substr( msgText, 10, RLENGTH - 10 ) ; msgText = substr( msgText, RLENGTH + 1 ) ; sub( /^[ \t]+/, "", msgText ) ; }
	sub( /^:[A-Za-z0-9_+-]+:[ \t]*/, "", msgText ) ;
	if ( sub( /^\*_[^*]*_\*[ \t]*/, "", msgText ) ) { sub( /^\342\206\222 [^ ]+[.][ \t]*/, "", msgText ) ; }
	sub( /^@[^ ]+ \342\206\222 [^ ]+[.][ \t]*/, "", msgText ) ;
	while ( match( msgText, /<(https?|mailto):[^>]*>/ ) ) {
		linkText = substr( msgText, RSTART + 1, RLENGTH - 2 ) ;
		labelAt = index( linkText, "|" ) ;
		if ( labelAt > 0 ) { linkText = substr( linkText, labelAt + 1 ) ; }
		msgText = substr( msgText, 1, RSTART - 1 ) linkText substr( msgText, RSTART + RLENGTH ) ;
	}
	return msgText ;
}

## ---- operations ----

function newOp( opKind, toolName, aboutSubject, aboutWho ) {
	opCount++ ;
	opName[opCount] = opKind ;
	opTool[opCount] = toolName ;
	opSubject[opCount] = aboutSubject ;
	opMember[opCount] = aboutWho ;
	opCall[opCount] = 0 ;
	opFirstAt[opCount] = evAt ;
	opLastAt[opCount] = evAt ;
	return opCount ;
}

function setField( opNo, fieldKey, fieldValue ) {
	if ( fieldValue != "" ) { opF[opNo, fieldKey] = fieldValue ; }
}

## The member an operation is regarding: its by= where that names a member of the team.
function actorOf(    byName ) {
	byName = evField["by"] ;
	if ( byName != "" && index( ENVIRON["ETP_MEMBERS"], " " byName " " ) > 0 ) { return byName ; }
	return postMember ;
}

## Whether a line can join this operation: the same `to`, or either has none.
function sameTo( opNo ) {
	if ( evField["to"] == "" || ! ( ( opNo, "to" ) in opF ) ) { return 1 ; }
	return opF[opNo, "to"] == cutText( evField["to"], 60 ) ;
}

function takeEvent(    eventKind, lineScan, oneWord, toolName, opNo, keyNo, argNo, argName, startLine, exitText, askName, targetText, resultLine, resultWords, resultText, verdictText, dismissText, dismissTs, byText, whyText, msgJson, summaryText, sourcesText, bodyNo, lineText, barAt, tsText, authorText, msgText, msgSender, firstOpen, msgCount, firstFrom, firstText, authorOfTs, eventName ) {
	if ( curKind == "" ) { return ; }
	eventKind = curKind ;
	curKind = "" ;
	delete evField ;
	evKeyCount = 0 ; evToolName = "" ; evOutcome = "" ; evFirst = "" ; evBytes = "" ; evLines = "" ; evDur = "" ; evComment = "" ;
	## The line's own moment, whole (`YYYY-MM-DDTHH:MM:SSZ`): a span's date token needs the day too.
	evAt = substr( curLine, 1, 20 ) ;
	if ( eventKind == "TOOL" ) {
		lineScan["pos"] = 27 ;
		evToolName = nextWord( curLine, lineScan ) ;
		parseFields( curLine, lineScan ) ;
		if ( substr( curLine, lineScan["pos"], 2 ) == "->" ) {
			lineScan["pos"] += 2 ;
			evOutcome = nextWord( curLine, lineScan ) ;
			while ( substr( curLine, lineScan["pos"], 1 ) == " " ) { lineScan["pos"]++ ; }
			if ( substr( curLine, lineScan["pos"], 1 ) == "\"" ) { evFirst = quotedValue( curLine, lineScan ) ; }
			while ( lineScan["pos"] <= length( curLine ) ) {
				oneWord = nextWord( curLine, lineScan ) ;
				if ( oneWord ~ /^[0-9]+B(\/[0-9]+L)?$/ ) {
					evBytes = substr( oneWord, 1, index( oneWord, "B" ) - 1 ) ;
					if ( index( oneWord, "/" ) > 0 ) { evLines = substr( oneWord, index( oneWord, "/" ) + 1 ) ; sub( /L$/, "", evLines ) ; }
				} else if ( oneWord ~ /^(<1s|[0-9]+ms|[0-9]+(\.[0-9]+)?s|[0-9]+m[0-9]+s)$/ ) {
					evDur = oneWord ;
				} else if ( oneWord == "|" ) {
					while ( substr( curLine, lineScan["pos"], 1 ) == " " ) { lineScan["pos"]++ ; }
					if ( substr( curLine, lineScan["pos"], 1 ) == "\"" ) { evComment = quotedValue( curLine, lineScan ) ; }
					break ;
				}
			}
		}
		toolName = stlBaseTool( evToolName ) ;
		## The tools that ask join as one call; its line renders by the template of the tool its kind names.
		askName = stlAskTool( toolName, evField["kind"] ) ;
		if ( askName != "" ) { toolName = "AskQuestion" ; }
		opNo = 0 ;
		if ( opCount > 0 && opTool[opCount] == toolName && ! opCall[opCount] && sameTo( opCount ) ) { opNo = opCount ; }
		if ( opNo == 0 ) { opNo = newOp( toolName, toolName, "member", actorOf() ) ; }
		if ( askName != "" && opName[opNo] == "AskQuestion" ) { opName[opNo] = askName ; toolName = askName ; }
		opCall[opNo] = 1 ;
		opLastAt[opNo] = evAt ;
		opF[opNo, "tool"] = cutText( toolName, 60 ) ;
		opF[opNo, "outcome"] = cutText( evOutcome, 20 ) ;
		if ( evOutcome == "error" ) { opName[opNo] = "tool error" ; }
		else if ( evOutcome == "refused" ) { opName[opNo] = "tool refused" ; }
		## An Edit that carried a list says how many edits it applied, where it came out ok.
		if ( toolName == "Edit" && evOutcome == "ok" ) { setField( opNo, "outcome", pluralText( evField["edits"], "edit", "edits" ) ) ; }
		setField( opNo, "file", shortPath( evField["path"] != "" ? evField["path"] : evField["file"] ) ) ;
		setField( opNo, "where", shortPath( evField["path"] ) ) ;
		setField( opNo, "pattern", cutText( evField["pattern"], 60 ) ) ;
		## A command without the boilerplate that opens it, then cut.
		if ( evField["cmd"] != "" ) { setField( opNo, "cmd", cutText( stlCompactCmd( evField["cmd"] ), 80 ) ) ; }
		setField( opNo, "to", cutText( evField["to"], 60 ) ) ;
		## A send's first line from its own line, where no MSG-OUT gave it: one that failed has none.
		if ( toolName == "SendMessage" && ! ( ( opNo, "message" ) in opF ) ) { setField( opNo, "message", cutText( evField["message"], 100 ) ) ; }
		## The set a Wait asked for; the set it read, where its result names one, wins.
		if ( toolName == "Wait" && evField["sources"] != "" ) { opWaitAsked[opNo] = evField["sources"] ; }
		setField( opNo, "agent", cutText( evField["agent"] != "" ? evField["agent"] : evField["subagent_type"], 60 ) ) ;
		setField( opNo, "name", cutText( evField["name"] != "" ? evField["name"] : evField["skill"], 60 ) ) ;
		setField( opNo, "section", cutText( evField["section"], 60 ) ) ;
		setField( opNo, "url", cutText( evField["url"], 80 ) ) ;
		setField( opNo, "uri", cutText( evField["uri"], 80 ) ) ;
		setField( opNo, "query", cutText( evField["query"], 60 ) ) ;
		setField( opNo, "sources", cutText( evField["sources"], 60 ) ) ;
		setField( opNo, "headline", cutText( evField["headline"], 100 ) ) ;
		setField( opNo, "subject", cutText( evField["subject"], 100 ) ) ;
		for ( keyNo = 1 ; keyNo <= simpleTotal ; keyNo++ ) { setField( opNo, simpleKeys[keyNo], cutText( evField[simpleKeys[keyNo]], 40 ) ) ; }
		if ( evField["background"] == "true" ) { opF[opNo, "background"] = "background" ; }
		## The lines asked for: from offset, limit of them.
		if ( evField["limit"] ~ /^[0-9]+$/ ) {
			startLine = ( evField["offset"] ~ /^[0-9]+$/ && evField["offset"] + 0 > 0 ) ? evField["offset"] + 0 : 1 ;
			opF[opNo, "range"] = startLine "\342\200\223" ( startLine + evField["limit"] - 1 ) ;
		} else if ( evField["offset"] ~ /^[0-9]+$/ ) {
			opF[opNo, "range"] = ( evField["offset"] + 0 ) "\342\200\223" ;
		}
		setField( opNo, "size", sizeText( evBytes ) ) ;
		setField( opNo, "result-lines", pluralText( evLines, "line", "lines" ) ) ;
		setField( opNo, "entries", pluralText( evLines, "entry", "entries" ) ) ;
		## The formatter's duration (2ms, 1.2s, <1s, 1m05s) with its unit spaced.
		if ( evDur ~ /^[0-9]+ms$/ ) { sub( /ms$/, " ms", evDur ) ; }
		else if ( evDur ~ /^<?[0-9.]+s$/ ) { sub( /s$/, " s", evDur ) ; }
		else if ( evDur ~ /^[0-9]+m[0-9]+s$/ ) { sub( /m0?/, " m ", evDur ) ; sub( /s$/, " s", evDur ) ; }
		setField( opNo, "duration", evDur ) ;
		setField( opNo, "comment", cutText( evComment, 100 ) ) ;
		if ( evOutcome != "ok" ) { setField( opNo, "reason", cutText( evFirst != "" ? evFirst : firstBody(), 160 ) ) ; }
		## A command's exit: 0 when it came out ok, else the code its error names.
		if ( toolName == "execute" || toolName == "Bash" ) {
			if ( evOutcome == "ok" && evField["background"] != "true" && evField["job"] == "" ) { opF[opNo, "exit"] = "0" ; }
			else if ( match( evFirst, /exit code:? *[0-9]+/ ) ) { exitText = substr( evFirst, RSTART, RLENGTH ) ; sub( /^[^0-9]*/, "", exitText ) ; opF[opNo, "exit"] = exitText ; }
		}
		## The target: the path, else the first key of targetKeys given, else the first other argument.
		if ( evField["path"] != "" ) { targetText = shortPath( evField["path"] ) ; }
		else {
			for ( keyNo = 1 ; keyNo <= targetTotal ; keyNo++ ) {
				if ( evField[targetKeys[keyNo]] == "" ) { continue ; }
				targetText = cutText( targetKeys[keyNo] == "cmd" ? stlCompactCmd( evField["cmd"] ) : evField[targetKeys[keyNo]], 60 ) ;
				break ;
			}
			for ( argNo = 1 ; keyNo > targetTotal && argNo <= evKeyCount ; argNo++ ) {
				argName = evKeys[argNo] ;
				if ( argName == "args" || argName == "message" || evField[argName] == "" ) { continue ; }
				targetText = ( argName ~ /(path|cwd|workspace|file)$/ ) ? shortPath( evField[argName] ) : cutText( evField[argName], 60 ) ;
				break ;
			}
		}
		setField( opNo, "target", targetText ) ;
		return ;
	}
	lineScan["pos"] = 23 + length( eventKind ) ;
	parseFields( curLine, lineScan ) ;
	if ( eventKind in companionTool ) {
		toolName = companionTool[eventKind] ;
		if ( eventKind == "MSG-OUT" && evField["tool"] != "" ) { toolName = evField["tool"] ; }
		opNo = 0 ;
		if ( opCount > 0 && opTool[opCount] == toolName && ! ( ( opCount, eventKind ) in opHas ) && sameTo( opCount ) ) { opNo = opCount ; }
		if ( opNo == 0 ) {
			opNo = newOp( toolName, toolName, "member", actorOf() ) ;
			opF[opNo, "tool"] = cutText( toolName, 60 ) ;
			opF[opNo, "outcome"] = "ok" ;
		}
		opHas[opNo, eventKind] = 1 ;
		opLastAt[opNo] = evAt ;
		if ( eventKind in runKind ) { opSubject[opNo] = "run" ; }
		setField( opNo, "to", cutText( evField["to"], 60 ) ) ;
		if ( eventKind == "MSG-OUT" ) {
			if ( toolName == "SendMessage" ) { setField( opNo, "message", cutText( firstBody(), 100 ) ) ; }
			else {
				## The message tools' own arguments are the body: only their named fields are read.
				for ( bodyNo = 1 ; bodyNo <= curBodyCount ; bodyNo++ ) { msgJson = msgJson ( bodyNo > 1 ? "\n" : "" ) curBody[bodyNo] ; }
				setField( opNo, "subject", cutText( stlJsonStr( msgJson, "subject" ), 100 ) ) ;
				setField( opNo, "headline", cutText( stlJsonStr( msgJson, "headline" ), 100 ) ) ;
				setField( opNo, "severity", cutText( stlJsonStr( msgJson, "severity" ), 40 ) ) ;
				setField( opNo, "url", cutText( stlJsonStr( msgJson, "url" ), 80 ) ) ;
				if ( ! ( ( opNo, "to" ) in opF ) ) { setField( opNo, "to", cutText( stlJsonStr( msgJson, "to" ), 60 ) ) ; }
			}
		} else if ( eventKind == "HANDBACK" ) {
			summaryText = bodyValue( "outcome: " ) ;
			if ( summaryText ~ /^[ \t]*$/ ) { summaryText = bodyValue( "task: " ) ; }
			if ( summaryText ~ /^[ \t]*$/ ) { summaryText = firstBody() ; }
			setField( opNo, "summary", cutText( summaryText, 100 ) ) ;
		} else if ( eventKind == "WAIT-RESULT" || eventKind == "DISMISSED" ) {
			resultLine = bodyValue( "WAIT-RESULT: " ) ;
			split( resultLine, resultWords, " " ) ;
			resultText = resultWords[1] ;
			if ( resultText == "TIMEOUT" && match( resultLine, /\([0-9]+s\)/ ) ) { resultText = "TIMEOUT " substr( resultLine, RSTART + 1, RLENGTH - 3 ) " s" ; }
			verdictText = bodyValue( "VERDICT: " ) ;
			## RETURNED, and UNCLASSIFIED before it, is no answer: the question came back to its asker.
			if ( resultText == "RECEIVED" && verdictText != "" && verdictText != "RETURNED" && verdictText != "UNCLASSIFIED" ) { resultText = "answered " verdictText ; }
			setField( opNo, "result", cutText( resultText, 40 ) ) ;
			## The result's `<ts> | <author> | <text>` messages, a text going on over the lines after it.
			msgSender["name"] = "" ;
			for ( bodyNo = 1 ; bodyNo <= curBodyCount ; bodyNo++ ) {
				lineText = curBody[bodyNo] ;
				if ( lineText ~ /^[0-9]+\.[0-9]+ \| [^|]* \|/ ) {
					barAt = index( lineText, " | " ) ;
					tsText = substr( lineText, 1, barAt - 1 ) ;
					msgText = substr( lineText, barAt + 3 ) ;
					barAt = index( msgText, " |" ) ;
					authorText = substr( msgText, 1, barAt - 1 ) ;
					msgText = slackText( substr( msgText, barAt + 2 ), msgSender ) ;
					## The author: its [sender: …] member, else its account by ETP_USERS.
					if ( msgSender["name"] != "" ) { authorText = msgSender["name"] ; }
					else if ( authorText in userName ) { authorText = userName[authorText] ; }
					authorOfTs[tsText] = authorText ;
					if ( ++msgCount == 1 ) { firstFrom = authorText ; firstText = msgText ; firstOpen = ( msgText !~ /[^ \t]/ ) ; }
					continue ;
				}
				if ( substr( lineText, 1, 1 ) == "#" ) { firstOpen = 0 ; continue ; }
				if ( firstOpen && lineText ~ /[^ \t]/ ) { firstText = slackText( lineText, msgSender ) ; firstOpen = 0 ; }
			}
			if ( resultText == "DISMISSED" ) {
				## By whom: the author of the message named, else the words given, a parenthesised tail as why.
				dismissText = bodyValue( "WAIT-DISMISSED-BY: " ) ;
				byText = dismissText ; whyText = "" ;
				if ( dismissText ~ /^[A-Za-z0-9]+:[0-9]+\.[0-9]+$/ ) {
					dismissTs = substr( dismissText, index( dismissText, ":" ) + 1 ) ;
					if ( dismissTs in authorOfTs ) { byText = authorOfTs[dismissTs] ; }
				} else if ( match( dismissText, /[ \t]*\(.*\)$/ ) ) {
					byText = substr( dismissText, 1, RSTART - 1 ) ;
					whyText = substr( dismissText, RSTART, RLENGTH ) ;
					sub( /^[ \t]*\(/, "", whyText ) ; sub( /\)$/, "", whyText ) ;
				}
				setField( opNo, "by", cutText( byText, 40 ) ) ;
				setField( opNo, "first", cutText( whyText, 100 ) ) ;
			} else if ( msgCount > 0 ) {
				## From whom, and the first line of what came, with how many more came with it.
				setField( opNo, "from", cutText( firstFrom, 40 ) ) ;
				setField( opNo, "first", cutText( firstText, 100 ) ) ;
				if ( msgCount > 1 ) { opF[opNo, "more"] = msgCount - 1 ; }
			}
			## The set it waited on, as its result names it.
			sourcesText = bodyValue( "# sources: " ) ;
			if ( sourcesText != "" ) { opWaitRead[opNo] = sourcesText ; }
			if ( eventKind == "DISMISSED" && opName[opNo] != "tool error" && opName[opNo] != "tool refused" ) { opName[opNo] = "Wait" ; }
		} else if ( eventKind == "ASK" ) {
			setField( opNo, "kind", cutText( evField["kind"], 40 ) ) ;
			## An ask whose own line named no kind is the tool of the kind its ASK names.
			if ( opName[opNo] == "AskQuestion" && evField["kind"] != "" ) { opName[opNo] = stlAskTool( "AskUserQuestion", evField["kind"] ) ; }
			setField( opNo, "question", cutText( firstBody(), 100 ) ) ;
		} else if ( eventKind == "SPAWN" ) {
			setField( opNo, "agent", cutText( evField["agent"], 60 ) ) ;
			setField( opNo, "session", cutText( substr( bodyValue( "SESSION_ID=" ), 1, 8 ), 8 ) ) ;
			setField( opNo, "status", cutText( bodyValue( "STATUS=" ), 40 ) ) ;
		}
		return ;
	}
	eventName = eventKind ;
	if ( eventKind == "ENDING" ) { eventName = "DISMISSED" ; }
	if ( eventKind == "RESULT" && evField["outcome"] == "error" ) { eventName = "ERROR" ; }
	opNo = newOp( eventName, "", ( eventKind in runKind ) ? "run" : "member", actorOf() ) ;
	opF[opNo, "event"] = tolower( eventKind ) ;
	for ( keyNo = 1 ; keyNo <= eventTotal ; keyNo++ ) { setField( opNo, eventKeys[keyNo], cutText( evField[eventKeys[keyNo]], 60 ) ) ; }
	if ( eventKind == "ROUND" || eventKind == "RESULT" ) {
		opF[opNo, "in"] = countText( evField["in"] + 0 ) ;
		opF[opNo, "out"] = countText( evField["out"] + 0 ) ;
		opF[opNo, "cache"] = countText( evField["cache-read"] + evField["cache-write"] ) ;
	}
	if ( evField["summary"] ~ /^[0-9]+B$/ ) { setField( opNo, "summary", sizeText( substr( evField["summary"], 1, length( evField["summary"] ) - 1 ) ) ) ; }
	if ( evField["tokens"] != "" ) { setField( opNo, "tokens", tokensText( cutText( evField["tokens"], 200 ) ) ) ; }
	setField( opNo, "text", cutText( evField["text"] != "" ? evField["text"] : firstBody(), 120 ) ) ;
	if ( eventName == "ERROR" ) {
		setField( opNo, "reason", cutText( firstBody(), 160 ) ) ;
		if ( eventKind == "RESULT" ) { opF[opNo, "source"] = "result" ; }
	}
}

## ---- filling ----

## The shared filler's callback: a slot's value; a title's value is not escaped, a title not being mrkdwn.
function ttSlot( slotName ) {
	if ( fillOp > 0 ) { return ( ( fillOp, slotName ) in opF ) ? cleanValue( opF[fillOp, slotName] ) : "" ; }
	if ( slotName == "member" ) { return ( fillTitle ? titleValue( fillMember != "" ? fillMember : postMember ) : escapeText( fillMember != "" ? fillMember : postMember ) ) ; }
	if ( slotName == "run" ) { return ( fillTitle ? titleRun : shortRun ) ; }
	if ( slotName == "span" ) { return fillSpan ; }
	if ( slotName == "date" ) { return fillDate ; }
	if ( slotName == "subjects" ) { return fillSubjects ; }
	if ( slotName == "line-count" ) { return fillLineCount ; }
	## The run's routine shows only in the boxes of the post's own member.
	if ( slotName == "origin" && fillMember != postMember ) { return "" ; }
	## A caller's field is escaped here, where it lands, a Slack date token of ours kept (sldKeep).
	if ( slotName in givenField ) { return ( fillTitle ? fieldTitle[slotName] : sldKeep( cleanValue( givenField[slotName] ) ) ) ; }
	return "" ;
}

## A `{{subject:<subject>}}` line opens a block of that subject; returns 1 when the line was one.
function kindBlockOpened( tmplText ) {
	if ( substr( tmplText, 1, 10 ) != "{{subject:" || substr( tmplText, length( tmplText ) - 1 ) != "}}" ) { return 0 ; }
	kindSubject = substr( tmplText, 11, length( tmplText ) - 12 ) ;
	currentHeader = headerText( kindSubject, postMember, "", "" ) ;
	currentKey = kindSubject SUBSEP postMember ;
	addLine( currentHeader, currentHeader, 1 ) ;
	outSubject[outCount] = kindSubject ; outWho[outCount] = postMember ;
	return 1 ;
}

## A line filled; one whose first field was left out opens with the next, not with its separator.
function fillText( lineText,    doneText ) {
	doneText = ttFill( lineText ) ;
	if ( substr( doneText, 1, 4 ) == " \302\267 " ) { doneText = substr( doneText, 5 ) ; }
	else if ( substr( doneText, 1, 3 ) == " / " ) { doneText = substr( doneText, 4 ) ; }
	return doneText ;
}

## A block's header, for its subject, member and span.
function headerText( aboutSubject, aboutWho, fromAt, toAt,    headText ) {
	fillMember = aboutWho ;
	## The span: the first and last moment as time-of-day date tokens, one when both are the same.
	if ( fromAt != "" ) { fillSpan = sldToken( fromAt, "time-secs" ) ( fromAt == toAt || toAt == "" ? "" : "\342\200\223" sldToken( toAt, "time-secs" ) ) ; }
	headText = ( aboutSubject in subjectTmpl ) ? fillText( subjectTmpl[aboutSubject] ) : "*" escapeText( aboutWho ) "*" ;
	fillMember = "" ; fillSpan = "" ;
	return headText ;
}

## One line of the post, with its block's header, its moment and whether it is a context line.
function addLine( lineText, headerLine, isHeader, atText, isContext ) {
	outLine[++outCount] = lineText ;
	outHeader[outCount] = headerLine ;
	outIsHeader[outCount] = isHeader ;
	outAt[outCount] = atText ;
	outContext[outCount] = ( isContext ? 1 : 0 ) ;
}

## ---- the boxes: a post as Slack blocks ----

## A title value: one line, unescaped; its backticks held as \001, apart from the code spans of the template.
function titleValue( rawText ) {
	gsub( /[\t\r\n\001]/, " ", rawText ) ;
	gsub( /`/, "\001", rawText ) ;
	return rawText ;
}

## A JSON string's body; a line break is \n.
function jsonText( rawText,    outText, oneChar ) {
	outText = "" ;
	while ( match( rawText, /[\\"\001-\037]/ ) ) {
		oneChar = substr( rawText, RSTART, 1 ) ;
		outText = outText substr( rawText, 1, RSTART - 1 ) ( oneChar == "\n" ? "\\n" : ( ( oneChar in jsonCtl ) ? jsonCtl[oneChar] : "\\" oneChar ) ) ;
		rawText = substr( rawText, RSTART + 1 ) ;
	}
	return outText rawText ;
}

function listAdd( listText, itemText ) {
	if ( itemText == "" ) { return listText ; }
	return ( listText == "" ? itemText : listText "," itemText ) ;
}

function mrkdwnJson( rawText ) {
	return "{\"type\":\"mrkdwn\",\"text\":\"" jsonText( rawText ) "\"}" ;
}

## One element of a title: a text element, in code style where it was a code span.
function titleElement( rawText, isCode ) {
	if ( rawText == "" ) { return "" ; }
	gsub( /\001/, "`", rawText ) ;
	return "{\"type\":\"text\",\"text\":\"" jsonText( rawText ) "\"" ( isCode ? ",\"style\":{\"code\":true}" : "" ) "}" ;
}

## One child block of the block being built: its JSON, the lines it holds, the moment of its first.
function addChild( jsonValue, lineList, atText ) {
	childTotal++ ;
	childJson[childTotal] = jsonValue ; childLines[childTotal] = lineList ; childAt[childTotal] = atText ;
}

## One post's files: <n>.blocks, <n>.text and <n>.plain.<m>.
function writeBoxes( postNo, blocksText, lineList, nameList,    basePath, filePath, lineItems, lineTotal, notifyText, plainOf, itemNo, lineNo, lastBlock, plainCount, plainLine, plainHeader, plainIsHeader, partTotal, chunkText, chunkChars, needText, lineBreak ) {
	basePath = ENVIRON["ETP_DIR"] "/" sprintf( "%06d", postNo ) ;
	filePath = basePath ".blocks" ;
	printf "[%s]", blocksText > filePath ;
	close( filePath ) ;
	fillSubjects = cutBytes( escapeText( nameList ), 120 ) ;
	lineTotal = split( lineList, lineItems, " " ) ;
	fillLineCount = pluralText( lineTotal "", "line", "lines" ) ;
	notifyText = ( notifyTmpl != "" ) ? fillText( notifyTmpl ) : "" ;
	if ( notifyText !~ /[^ \t]/ ) { notifyText = fillLineCount ; }
	fillSubjects = "" ; fillLineCount = "" ;
	filePath = basePath ".text" ;
	printf "%s", notifyText > filePath ;
	close( filePath ) ;
	## The same post as plain text, each block under its header, in parts of at most plainCap characters.
	for ( itemNo = 1 ; itemNo <= lineTotal ; itemNo++ ) { plainOf[lineItems[itemNo] + 0] = 1 ; }
	lastBlock = -1 ;
	for ( lineNo = 1 ; lineNo <= outCount ; lineNo++ ) {
		if ( outIsHeader[lineNo] || ! ( lineNo in plainOf ) ) { continue ; }
		if ( outBlock[lineNo] != lastBlock ) {
			lastBlock = outBlock[lineNo] ;
			if ( lastBlock > 0 ) { plainCount++ ; plainLine[plainCount] = outLine[lastBlock] ; plainHeader[plainCount] = outLine[lastBlock] ; plainIsHeader[plainCount] = 1 ; }
		}
		plainCount++ ; plainLine[plainCount] = outLine[lineNo] ; plainHeader[plainCount] = outHeader[lineNo] ; plainIsHeader[plainCount] = 0 ;
	}
	for ( lineNo = 1 ; lineNo <= plainCount ; lineNo++ ) {
		needText = plainLine[lineNo] ;
		if ( plainIsHeader[lineNo] && lineNo < plainCount && ! plainIsHeader[lineNo + 1] ) { needText = needText "\n" plainLine[lineNo + 1] ; }
		lineBreak = ( plainIsHeader[lineNo] ? "\n\n" : "\n" ) ;
		if ( chunkText != "" && chunkChars + length( lineBreak ) + charLength( needText ) > plainCap ) { filePath = basePath ".plain." sprintf( "%03d", ++partTotal ) ; printf "%s", chunkText > filePath ; close( filePath ) ; chunkText = "" ; chunkChars = 0 ; }
		if ( chunkText == "" && ! plainIsHeader[lineNo] && plainHeader[lineNo] != "" ) { chunkText = plainHeader[lineNo] ; chunkChars = charLength( chunkText ) ; }
		chunkChars += ( chunkText == "" ? 0 : length( lineBreak ) ) + charLength( plainLine[lineNo] ) ;
		chunkText = ( chunkText == "" ? plainLine[lineNo] : chunkText lineBreak plainLine[lineNo] ) ;
	}
	if ( chunkText != "" ) { filePath = basePath ".plain." sprintf( "%03d", ++partTotal ) ; printf "%s", chunkText > filePath ; close( filePath ) ; }
}

BEGIN {
	postMember = ENVIRON["ETP_MEMBER"] ;
	shortRun = cleanValue( substr( ENVIRON["ETP_SESSION"], 1, 8 ) ) ;
	## The characters of a plain-text part.
	plainCap = 8192 ;
	## Slack's limits: a section's characters, a box's children.
	sectionCap = 3000 ; childCap = 10 ;
	for ( ctlNo = 1 ; ctlNo <= 31 ; ctlNo++ ) { jsonCtl[sprintf( "%c", ctlNo )] = sprintf( "\\u%04x", ctlNo ) ; }
	titleRun = titleValue( substr( ENVIRON["ETP_SESSION"], 1, 8 ) ) ;
	## The moment the post is made, epoch seconds: the time of a kind's own lines.
	nowAt = ( ENVIRON["ETP_NOW"] ~ /^[0-9]+$/ ) ? ENVIRON["ETP_NOW"] : "" ;
	fieldCount = split( ENVIRON["ETP_FIELDS"], fieldLines, "\n" ) ;
	for ( fieldNo = 1 ; fieldNo <= fieldCount ; fieldNo++ ) {
		eqAt = index( fieldLines[fieldNo], "=" ) ;
		if ( eqAt < 2 ) { continue ; }
		fieldName = substr( fieldLines[fieldNo], 1, eqAt - 1 ) ;
		fieldValue = stlRedact( substr( fieldLines[fieldNo], eqAt + 1 ) ) ;
		## A value given as - is no value: no field is ever shown as a placeholder.
		if ( fieldValue == "-" ) { delete givenField[fieldName] ; delete fieldTitle[fieldName] ; continue ; }
		if ( fieldName == "tokens" ) { fieldValue = tokensText( fieldValue ) ; }
		## A box's title is not mrkdwn, so its copy is never escaped; the other is escaped where it lands (ttSlot).
		fieldTitle[fieldName] = titleValue( fieldValue ) ;
		gsub( /[\t\r\n\001]/, " ", fieldValue ) ;
		givenField[fieldName] = fieldValue ;
	}
	## Who a Slack account is, by the team's own account cache.
	userCount = split( ENVIRON["ETP_USERS"], userPairs, " " ) ;
	for ( userNo = 1 ; userNo <= userCount ; userNo++ ) {
		eqAt = index( userPairs[userNo], "=" ) ;
		if ( eqAt > 1 ) { userName[substr( userPairs[userNo], 1, eqAt - 1 )] = substr( userPairs[userNo], eqAt + 1 ) ; }
	}
	## The session's previous Wait set, digested, as an earlier post left it.
	waitStateFile = ENVIRON["ETP_WAIT_STATE"] ;
	prevWaitSet = "" ;
	if ( waitStateFile != "" ) {
		if ( ( getline prevWaitSet < waitStateFile ) <= 0 ) { prevWaitSet = "" ; }
		close( waitStateFile ) ;
	}
	companionTool["MSG-OUT"] = "SendMessage" ;
	companionTool["HANDBACK"] = "SubagentHandback" ;
	companionTool["WAIT-RESULT"] = "Wait" ;
	companionTool["DISMISSED"] = "Wait" ;
	## The tools that ask are joined under the name of the first.
	companionTool["ASK"] = "AskQuestion" ;
	companionTool["ANSWER"] = "AskQuestion" ;
	companionTool["SPAWN"] = "Agent" ;
	## The events of one participant's own run: their box names its member and its own id.
	runTotal = split( "START END MODEL RESTART HANDBACK DISMISSED ENDING REVIEW VERDICT", runList, " " ) ;
	for ( runNo = 1 ; runNo <= runTotal ; runNo++ ) { runKind[runList[runNo]] = 1 ; }
	simpleTotal = split( "mode job handle kind severity pages view state server task_id shell_id", simpleKeys, " " ) ;
	targetTotal = split( "pattern cmd to agent subagent_type name skill url query sources job handle task_id", targetKeys, " " ) ;
	eventTotal = split( "n turns model service host tier item kind by at source exit outcome", eventKeys, " " ) ;
}

## The template: the kind's block under `# Skeleton`, every subject and operation line.
FNR == NR {
	if ( $0 ~ /^# / ) { tmplSection = $0 ; sub( /[ \t]+$/, "", tmplSection ) ; tmplHeading = "" ; inBlock = 0 ; next ; }
	if ( $0 ~ /^## / ) { tmplHeading = substr( $0, 4 ) ; sub( /[ \t]+$/, "", tmplHeading ) ; inBlock = 0 ; next ; }
	if ( tmplHeading == "" ) { next ; }
	if ( $0 ~ /^```/ ) { inBlock = ! inBlock ; if ( ! inBlock ) { tmplHeading = "" ; } next ; }
	if ( ! inBlock ) { next ; }
	if ( tmplSection == "# Skeleton" && tmplHeading == ENVIRON["ETP_KIND"] ) {
		kindLines[++tmplCount] = $0 ;
		## A line that opens with {{context}} is a secondary detail: a context line of its box.
		if ( index( $0, "{{context}}" ) == 1 ) { kindLines[tmplCount] = substr( $0, 12 ) ; tmplContext[tmplCount] = 1 ; }
	}
	else if ( tmplSection == "# Subjects" ) {
		## A subject's lines by their mark; the unmarked one is its plain-text header.
		if ( index( $0, "{{title}}" ) == 1 ) { subjectTitle[tmplHeading] = substr( $0, 10 ) ; }
		else if ( index( $0, "{{subtitle}}" ) == 1 ) { subjectSubtitle[tmplHeading] = substr( $0, 13 ) ; }
		else if ( index( $0, "{{date-format}}" ) == 1 ) { subjectDateFormat[tmplHeading] = substr( $0, 16 ) ; }
		else if ( ! ( tmplHeading in subjectTmpl ) ) { subjectTmpl[tmplHeading] = $0 ; }
	}
	else if ( tmplSection == "# Operations" && ! ( tmplHeading in opTmpl ) ) { opTmpl[tmplHeading] = $0 ; }
	else if ( tmplSection == "# Notification" && notifyTmpl == "" ) { notifyTmpl = $0 ; }
	next ;
}

## The lines: an event line with its `> ` body lines is one operation; any other line a text one.
{
	if ( substr( $0, 1, 1 ) == ">" && curKind != "" ) {
		curBody[++curBodyCount] = ( substr( $0, 1, 2 ) == "> " ) ? substr( $0, 3 ) : substr( $0, 2 ) ;
		next ;
	}
	takeEvent() ;
	if ( $0 ~ /^[0123456789][0123456789][0123456789][0123456789]-[0123456789][0123456789]-[0123456789][0123456789]T[0123456789][0123456789]:[0123456789][0123456789]:[0123456789][0123456789]Z [ABCDEFGHIJKLMNOPQRSTUVWXYZ]/ ) {
		curLine = $0 ;
		split( $0, curWords, " " ) ;
		curKind = curWords[2] ;
		curBodyCount = 0 ;
		next ;
	}
	if ( $0 ~ /^[ \t]*$/ ) { next ; }
	evAt = "" ;
	textOp = newOp( "text", "", "", postMember ) ;
	opF[textOp, "text"] = cutText( $0, 300 ) ;
}

END {
	takeEvent() ;
	if ( tmplCount == 0 ) { exit 3 ; }
	## The longest an operation's line may be, so a block's header and the line fit one post.
	lineCap = plainCap - 200 ;
	## What each Wait waited on, shown whole on the first, then only as a change; an unknown set changes nothing.
	waitSeen = 0 ;
	for ( opNo = 1 ; opNo <= opCount ; opNo++ ) {
		if ( opName[opNo] != "Wait" ) { continue ; }
		waitSetText = ( opNo in opWaitRead ) ? opWaitRead[opNo] : opWaitAsked[opNo] ;
		if ( waitSetText == "" ) { continue ; }
		## Each source as a short name, each once, `|`-joined.
		sourceCount = split( waitSetText, sourceList, " " ) ;
		waitNow = "" ; delete seenDigest ;
		for ( sourceNo = 1 ; sourceNo <= sourceCount ; sourceNo++ ) {
			sourceText = sourceList[sourceNo] ;
			partCount = split( sourceText, sourceParts, ":" ) ;
			if ( sourceParts[1] == "ask" ) { digestText = "ask:" substr( sourceParts[2], 1, 8 ) ; }
			else if ( sourceParts[1] == "inbox" ) { digestText = "inbox" ; }
			else if ( sourceParts[1] == "board" ) { digestText = "board:" sourceParts[2] ; }
			else if ( sourceParts[1] == "file" ) { digestText = "file:" shortPath( substr( sourceText, 6 ) ) ; }
			else if ( sourceParts[1] != "slack" || partCount < 2 ) { digestText = cutText( sourceText, 30 ) ; }
			else if ( sourceParts[2] !~ /^[CDG][A-Z0-9]+$/ ) { digestText = cutText( sourceParts[2], 30 ) ; }
			## A conversation by id: a thread is `thread` (any post) or `reply` (a reply to me), `DM` in a direct one.
			else if ( partCount == 2 ) { digestText = ( substr( sourceParts[2], 1, 1 ) == "D" ? "DM" : "channel" ) ; }
			else { digestText = ( substr( sourceParts[2], 1, 1 ) == "D" ? "DM " : "" ) ( sourceParts[4] == "conversation" ? "thread" : "reply" ) ; }
			if ( digestText == "" || ( digestText in seenDigest ) ) { continue ; }
			seenDigest[digestText] = 1 ;
			waitNow = waitNow ( waitNow == "" ? "" : "|" ) digestText ;
		}
		if ( waitNow == "" ) { continue ; }
		if ( prevWaitSet == "" ) { waitOn = waitNow ; gsub( /[|]/, ", ", waitOn ) ; }
		## Else the difference, `+added -removed`, nothing when the two hold the same.
		else {
			wasCount = split( prevWaitSet, wasList, "|" ) ;
			nowCount = split( waitNow, nowList, "|" ) ;
			delete inWas ; delete inNow ;
			for ( itemNo = 1 ; itemNo <= wasCount ; itemNo++ ) { inWas[wasList[itemNo]] = 1 ; }
			for ( itemNo = 1 ; itemNo <= nowCount ; itemNo++ ) { inNow[nowList[itemNo]] = 1 ; }
			waitOn = "" ;
			for ( itemNo = 1 ; itemNo <= nowCount ; itemNo++ ) { if ( ! ( nowList[itemNo] in inWas ) ) { waitOn = waitOn ( waitOn == "" ? "" : " " ) "+" nowList[itemNo] ; } }
			for ( itemNo = 1 ; itemNo <= wasCount ; itemNo++ ) { if ( ! ( wasList[itemNo] in inNow ) ) { waitOn = waitOn ( waitOn == "" ? "" : " " ) "\342\210\222" wasList[itemNo] ; } }
		}
		setField( opNo, "on", waitOn ) ;
		prevWaitSet = waitNow ; waitSeen = 1 ;
	}
	if ( waitSeen && waitStateFile != "" ) { printf "%s\n", prevWaitSet > waitStateFile ; close( waitStateFile ) ; }
	## The kind's own lines up to {{operations}}, one with a required slot empty left out.
	opsAt = 0 ;
	for ( lineNo = 1 ; lineNo <= tmplCount ; lineNo++ ) {
		if ( kindLines[lineNo] == "{{operations}}" ) { opsAt = lineNo ; break ; }
		if ( kindBlockOpened( kindLines[lineNo] ) ) { continue ; }
		filledText = fillText( kindLines[lineNo] ) ;
		if ( ttRequiredEmpty > 0 || filledText !~ /[^ \t]/ ) { continue ; }
		addLine( cutBytes( filledText, lineCap ), currentHeader, 0, nowAt, ( lineNo in tmplContext ) ) ;
	}
	## The operations, a new block each time the subject or whom it regards changes.
	lastComment = "" ;
	for ( opNo = 1 ; opNo <= opCount ; opNo++ ) {
		if ( opSubject[opNo] == "" ) { opSubject[opNo] = ( kindSubject != "" ? kindSubject : "system" ) ; }
		if ( opName[opNo] in opTmpl ) { opText = opTmpl[opName[opNo]] ; }
		else if ( opTool[opNo] != "" ) { opText = opTmpl["tool"] ; }
		else { opText = opTmpl["event"] ; }
		if ( opText == "" ) { continue ; }
		## A comment shows once, not again on the next line that has the same.
		if ( index( opText, "{{comment}}" ) > 0 && ( ( opNo, "comment" ) in opF ) ) {
			if ( opF[opNo, "comment"] == lastComment ) { delete opF[opNo, "comment"] ; }
			else { lastComment = opF[opNo, "comment"] ; }
		}
		opWho = ( opSubject[opNo] == "member" ? opMember[opNo] : postMember ) ;
		opKey = opSubject[opNo] SUBSEP opWho ;
		if ( opKey != currentKey ) {
			## The block's span: this operation to the last one before the subject changes.
			blockLast = opLastAt[opNo] ;
			for ( nextOp = opNo + 1 ; nextOp <= opCount ; nextOp++ ) {
				nextSubject = ( opSubject[nextOp] != "" ? opSubject[nextOp] : ( kindSubject != "" ? kindSubject : "system" ) ) ;
				if ( nextSubject SUBSEP ( nextSubject == "member" ? opMember[nextOp] : postMember ) != opKey ) { break ; }
				if ( opLastAt[nextOp] != "" ) { blockLast = opLastAt[nextOp] ; }
			}
			currentHeader = headerText( opSubject[opNo], opWho, opFirstAt[opNo], blockLast ) ;
			currentKey = opKey ;
			addLine( currentHeader, currentHeader, 1 ) ;
			outSubject[outCount] = opSubject[opNo] ; outWho[outCount] = opWho ;
		}
		fillOp = opNo ;
		addLine( cutBytes( fillText( opText ), lineCap ), currentHeader, 0, opFirstAt[opNo], 0 ) ;
		fillOp = 0 ;
	}
	for ( lineNo = opsAt + 1 ; opsAt > 0 && lineNo <= tmplCount ; lineNo++ ) {
		if ( kindBlockOpened( kindLines[lineNo] ) ) { continue ; }
		filledText = fillText( kindLines[lineNo] ) ;
		if ( ttRequiredEmpty > 0 || filledText !~ /[^ \t]/ ) { continue ; }
		addLine( cutBytes( filledText, lineCap ), currentHeader, 0, nowAt, ( lineNo in tmplContext ) ) ;
	}
	## A header goes only with a line under it: one whose block was left with none is dropped.
	keptCount = 0 ;
	for ( lineNo = 1 ; lineNo <= outCount ; lineNo++ ) {
		if ( outIsHeader[lineNo] && ( lineNo == outCount || outIsHeader[lineNo + 1] ) ) { continue ; }
		keptCount++ ;
		outLine[keptCount] = outLine[lineNo] ; outHeader[keptCount] = outHeader[lineNo] ; outIsHeader[keptCount] = outIsHeader[lineNo] ;
		outAt[keptCount] = outAt[lineNo] ; outContext[keptCount] = outContext[lineNo] ; outSubject[keptCount] = outSubject[lineNo] ; outWho[keptCount] = outWho[lineNo] ;
	}
	outCount = keptCount ;
	## ETP_ROWS: no post, a row a line: moment, subject, who, text as read, `-` for unknown (--manager-session-transcript-read).
	if ( ENVIRON["ETP_ROWS"] != "" ) {
		rowSubject = "" ; rowWho = "" ;
		for ( lineNo = 1 ; lineNo <= outCount ; lineNo++ ) {
			if ( outIsHeader[lineNo] ) { rowSubject = outSubject[lineNo] ; rowWho = outWho[lineNo] ; continue ; }
			rowText = sldFallbacks( outLine[lineNo] ) ;
			gsub( /&lt;/, "<", rowText ) ; gsub( /&gt;/, ">", rowText ) ; gsub( /&amp;/, "\\&", rowText ) ;
			printf "%s\t%s\t%s\t%s\n", ( outAt[lineNo] != "" ? outAt[lineNo] : "-" ), ( rowSubject != "" ? rowSubject : "-" ), ( rowWho != "" ? rowWho : "-" ), rowText ;
		}
		exit 0 ;
	}
	## The boxes: a block one box, or more where it outgrows one; each line marked with its block.
	lineNo = 1 ; unitCount = 0 ;
	while ( lineNo <= outCount ) {
		headAt = 0 ;
		if ( outIsHeader[lineNo] ) { headAt = lineNo ; lineNo++ ; }
		firstLine = lineNo ;
		while ( lineNo <= outCount && ! outIsHeader[lineNo] ) { outBlock[lineNo] = headAt ; lineNo++ ; }
		lastLine = lineNo - 1 ;
		childTotal = 0 ;
		packText = "" ; packLines = "" ; packAt = "" ;
		for ( blockLineNo = firstLine ; blockLineNo <= lastLine ; blockLineNo++ ) {
			if ( outContext[blockLineNo] ) { continue ; }
			lineText = outLine[blockLineNo] ;
			if ( charLength( lineText ) > sectionCap ) { lineText = cutBytes( lineText, sectionCap - 3 ) ; }
			if ( packText != "" && charLength( packText ) + 1 + charLength( lineText ) > sectionCap ) {
				addChild( "{\"type\":\"section\",\"text\":" mrkdwnJson( packText ) "}", packLines, packAt ) ;
				packText = "" ; packLines = "" ; packAt = "" ;
			}
			packText = ( packText == "" ? lineText : packText "\n" lineText ) ;
			packLines = packLines " " blockLineNo ;
			if ( packAt == "" ) { packAt = outAt[blockLineNo] ; }
		}
		if ( packText != "" ) { addChild( "{\"type\":\"section\",\"text\":" mrkdwnJson( packText ) "}", packLines, packAt ) ; }
		packText = "" ; packLines = "" ;
		for ( blockLineNo = firstLine ; blockLineNo <= lastLine ; blockLineNo++ ) {
			if ( ! outContext[blockLineNo] ) { continue ; }
			lineText = outLine[blockLineNo] ;
			if ( charLength( lineText ) > sectionCap ) { lineText = cutBytes( lineText, sectionCap - 3 ) ; }
			if ( packText != "" && charLength( packText ) + 3 + charLength( lineText ) > sectionCap ) {
				addChild( "{\"type\":\"context\",\"elements\":[" mrkdwnJson( packText ) "]}", packLines, "" ) ;
				packText = "" ; packLines = "" ;
			}
			packText = ( packText == "" ? lineText : packText " \302\267 " lineText ) ;
			packLines = packLines " " blockLineNo ;
		}
		if ( packText != "" ) { addChild( "{\"type\":\"context\",\"elements\":[" mrkdwnJson( packText ) "]}", packLines, "" ) ; }
		if ( headAt == 0 ) {
			for ( childNo = 1 ; childNo <= childTotal ; childNo++ ) {
				unitCount++ ;
				unitJson[unitCount] = childJson[childNo] ; unitWeight[unitCount] = 1 ; unitLines[unitCount] = childLines[childNo] ; unitName[unitCount] = "" ;
			}
			continue ;
		}
		## The title: its subject's template, else whom it regards; namePlain is it as plain text.
		headSubject = outSubject[headAt] ; headWho = outWho[headAt] ;
		fillMember = headWho ; fillTitle = 1 ;
		titleLine = ( headSubject in subjectTitle ) ? fillText( subjectTitle[headSubject] ) : "" ;
		fillMember = "" ; fillTitle = 0 ;
		if ( titleLine !~ /[^ \t]/ ) { titleLine = titleValue( headWho != "" ? headWho : ( headSubject != "" ? headSubject : "system" ) ) ; }
		titleJson = "" ; namePlain = "" ;
		if ( match( titleLine, /^:[a-z0-9_+-]+:/ ) ) {
			titleJson = "{\"type\":\"emoji\",\"name\":\"" substr( titleLine, 2, RLENGTH - 2 ) "\"}" ;
			titleLine = substr( titleLine, RLENGTH + 1 ) ;
		}
		while ( titleLine != "" ) {
			tickAt = index( titleLine, "`" ) ;
			endAt = ( tickAt > 0 ) ? index( substr( titleLine, tickAt + 1 ), "`" ) : 0 ;
			if ( endAt < 2 ) { titleJson = listAdd( titleJson, titleElement( titleLine, 0 ) ) ; namePlain = namePlain titleLine ; break ; }
			titleJson = listAdd( titleJson, titleElement( substr( titleLine, 1, tickAt - 1 ), 0 ) ) ;
			titleJson = listAdd( titleJson, titleElement( substr( titleLine, tickAt + 1, endAt - 1 ), 1 ) ) ;
			namePlain = namePlain substr( titleLine, 1, tickAt - 1 ) substr( titleLine, tickAt + 1, endAt - 1 ) ;
			titleLine = substr( titleLine, tickAt + endAt + 1 ) ;
		}
		sub( /^[ \t]+/, "", namePlain ) ;
		gsub( /\001/, "`", namePlain ) ;
		blockAt = "" ;
		for ( childNo = 1 ; childNo <= childTotal && blockAt == "" ; childNo++ ) { blockAt = childAt[childNo] ; }
		for ( fromChild = 1 ; fromChild <= childTotal ; fromChild += childCap ) {
			boxChildren = "" ; boxLines = "" ; boxAt = "" ;
			for ( childNo = fromChild ; childNo < fromChild + childCap && childNo <= childTotal ; childNo++ ) {
				boxChildren = listAdd( boxChildren, childJson[childNo] ) ;
				boxLines = boxLines childLines[childNo] ;
				if ( boxAt == "" ) { boxAt = childAt[childNo] ; }
			}
			if ( boxAt == "" ) { boxAt = blockAt ; }
			unitCount++ ;
			## The subtitle, left out with a required slot empty; over 150 characters, the date alone.
			subtitleText = "" ;
			if ( headSubject in subjectSubtitle ) {
				fillMember = headWho ; fillDate = sldTokenAs( boxAt, subjectDateFormat[headSubject], "date-time" ) ;
				subtitleText = fillText( subjectSubtitle[headSubject] ) ;
				if ( ttRequiredEmpty > 0 || subtitleText !~ /[^ \t]/ ) { subtitleText = "" ; }
				else if ( charLength( subtitleText ) > 150 ) { subtitleText = ( fillDate != "" ? fillDate : cutBytes( subtitleText, 147 ) ) ; }
				fillMember = "" ; fillDate = "" ;
			}
			unitJson[unitCount] = "{\"type\":\"container\",\"width\":\"full\",\"rich_text_title\":{\"type\":\"rich_text\",\"elements\":[{\"type\":\"rich_text_section\",\"elements\":[" titleJson "]}]}" \
				( subtitleText != "" ? ",\"subtitle\":" mrkdwnJson( subtitleText ) : "" ) ",\"child_blocks\":[" boxChildren "]}" ;
			unitWeight[unitCount] = 1 + childNo - fromChild ;
			unitLines[unitCount] = boxLines ;
			unitName[unitCount] = namePlain ;
		}
	}
	## Into posts of at most 50 blocks, a box's children counted, cut between boxes.
	postTotal = 0 ; postBlocks = "" ; postWeight = 0 ; postLines = "" ; postNames = "" ;
	for ( unitNo = 1 ; unitNo <= unitCount ; unitNo++ ) {
		if ( postBlocks != "" && postWeight + unitWeight[unitNo] > 50 ) {
			writeBoxes( ++postTotal, postBlocks, postLines, postNames ) ;
			postBlocks = "" ; postWeight = 0 ; postLines = "" ; postNames = "" ; delete postNamed ;
		}
		postBlocks = listAdd( postBlocks, unitJson[unitNo] ) ;
		postWeight += unitWeight[unitNo] ;
		postLines = postLines unitLines[unitNo] ;
		if ( unitName[unitNo] != "" && ! ( unitName[unitNo] in postNamed ) ) {
			postNamed[unitName[unitNo]] = 1 ;
			postNames = postNames ( postNames == "" ? "" : ", " ) unitName[unitNo] ;
		}
	}
	if ( postBlocks != "" ) { writeBoxes( ++postTotal, postBlocks, postLines, postNames ) ; }
	exit 0 ;
}
