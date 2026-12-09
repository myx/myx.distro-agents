#!/usr/bin/env awk

# Turns one comms API response (stdin, one line, LC_ALL=C) into the
# session-context document's own per-item block shape, defined by
# sh-lib/templates/session-context.document.format.md.
#
# `-v kind=slack|trello`; Slack additionally takes `-v source=<watched-target-name>`
# and `-v channel=<channel-id>`.
#
# Empty is not the same as failed: a Slack `"ok":false` inside a 200 body, or a
# Trello plain-text error line with curl still exiting 0, goes to stderr and exits 1.
#
# LC_ALL=C is required, not advisory: `split(lineText, charList, "")` counts characters rather
# than bytes under a UTF-8 locale, and dropping it parses emoji subtly wrong.

BEGIN {
	itemCount = 0
	apiOk = "true"
	apiOkSeen = 0
	sawJsonRoot = 0
	legChannel = channel
	legIdentity = ""
	if (kind != "slack" && kind != "trello") {
		printf("⛔ ERROR: AgentsSessionContextCommsItems.awk: -v kind= must be slack or trello, got: %s\n", kind) > "/dev/stderr"
		## `exit` in BEGIN still runs END, which would otherwise add a second error.
		kindBad = 1
		exit 1
	}
}

function skipws(   oneChar) {
	while (cursorAt <= charTotal) {
		oneChar = charList[cursorAt]
		if (oneChar == " " || oneChar == "\t" || oneChar == "\n" || oneChar == "\r") cursorAt++
		else break
	}
}

function hex2dec(hexText,   loopAt, oneChar, valueNo, hexSum) {
	hexSum = 0
	for (loopAt = 1; loopAt <= length(hexText); loopAt++) {
		oneChar = tolower(substr(hexText, loopAt, 1))
		valueNo = index("0123456789abcdef", oneChar) - 1
		hexSum = hexSum * 16 + valueNo
	}
	return hexSum
}

function utf8enc(cp,   c1, c2, c3, c4) {
	if (cp < 128) {
		return sprintf("%c", cp)
	} else if (cp < 2048) {
		c1 = 192 + int(cp / 64)
		c2 = 128 + (cp % 64)
		return sprintf("%c%c", c1, c2)
	} else if (cp < 65536) {
		c1 = 224 + int(cp / 4096)
		c2 = 128 + int(cp / 64) % 64
		c3 = 128 + (cp % 64)
		return sprintf("%c%c%c", c1, c2, c3)
	} else {
		c1 = 240 + int(cp / 262144)
		c2 = 128 + int(cp / 4096) % 64
		c3 = 128 + int(cp / 64) % 64
		c4 = 128 + (cp % 64)
		return sprintf("%c%c%c%c", c1, c2, c3, c4)
	}
}

function parseString(   oneChar, out, hex, code, hex2, code2, cp) {
	cursorAt++ # skip opening quote
	out = ""
	while (cursorAt <= charTotal) {
		oneChar = charList[cursorAt]
		if (oneChar == "\"") { cursorAt++; break; }
		if (oneChar == "\\") {
			cursorAt++
			oneChar = charList[cursorAt]
			if (oneChar == "\"") out = out "\""
			else if (oneChar == "\\") out = out "\\"
			else if (oneChar == "/") out = out "/"
			else if (oneChar == "b") out = out "\b"
			else if (oneChar == "f") out = out "\f"
			else if (oneChar == "n") out = out "\n"
			else if (oneChar == "r") out = out "\r"
			else if (oneChar == "t") out = out "\t"
			else if (oneChar == "u") {
				hex = charList[cursorAt+1] charList[cursorAt+2] charList[cursorAt+3] charList[cursorAt+4]
				code = hex2dec(hex)
				cursorAt += 4
				if (code >= 55296 && code <= 56319 && (charList[cursorAt+1] charList[cursorAt+2]) == "\\u") {
					hex2 = charList[cursorAt+3] charList[cursorAt+4] charList[cursorAt+5] charList[cursorAt+6]
					code2 = hex2dec(hex2)
					if (code2 >= 56320 && code2 <= 57343) {
						cp = 65536 + (code - 55296) * 1024 + (code2 - 56320)
						out = out utf8enc(cp)
						cursorAt += 6
					} else {
						out = out utf8enc(code)
					}
				} else {
					out = out utf8enc(code)
				}
			}
			else out = out oneChar
			cursorAt++
		} else {
			out = out oneChar
			cursorAt++
		}
	}
	return out
}

## One `key: value` per line: an embedded newline in a value would forge a key line.
function oneLine(valueNo) {
	gsub(/[\n\r\t]/, " ", valueNo)
	return valueNo
}

## A text with every Slack date token in it, `<!date^<epoch>^<token string>|<fallback>>`,
## as its fallback text: what a reader of this document can use, where the raw control
## string is noise. The tooling's own posts carry them (sh-lib/slack/AgentsSlackDate.awk, whose
## sldFallbacks this is, word for word; a copy, because this file runs with no other
## loaded, as it carries its JSON engine).
function dateFallbacks(textValue,   outText, tokenText, barAt) {
	outText = ""
	while (match(textValue, /<!date\^[0-9]+\^[^|>]*\|[^>]*>/)) {
		tokenText = substr(textValue, RSTART, RLENGTH)
		outText = outText substr(textValue, 1, RSTART - 1)
		textValue = substr(textValue, RSTART + RLENGTH)
		barAt = index(tokenText, "|")
		outText = outText substr(tokenText, barAt + 1, length(tokenText) - barAt - 1)
	}
	return outText textValue
}

## A raw `U…` beside the handle it belongs to, when the caller supplied a map.
## The id stays and the handle is added, never substituted: a reader needs the
## name, and every follow-up call in this family is addressed by the id, so
## dropping either one costs the other. An id the map does not carry is printed
## as it is -- unnamed, never blank.
##
## The map travels in the ENVIRONMENT, not through `-v`: one-true-awk rejects a
## newline inside a `-v` assigned value outright ("awk: newline in string ... at
## source line 1"), and this map is one entry per line. `-v` would separately backslash-decode what it carried.
function whoIs(id,   raw, nl, loopAt, fieldList) {
	if (!handlesLoaded) {
		handlesLoaded = 1
		raw = ENVIRON["COMMS_USER_HANDLES"]
		nl = split(raw, hl, "\n")
		for (loopAt = 1; loopAt <= nl; loopAt++) {
			if (hl[loopAt] == "") continue
			split(hl[loopAt], fieldList, "\t")
			if (fieldList[1] != "" && fieldList[2] != "") handleOf[fieldList[1]] = fieldList[2]
		}
	}
	if (id == "") return "?"
	if (id in handleOf) return id " (" handleOf[id] ")"
	return id
}

## Who a message is from and who it is for, so no reader parses the header itself.
## The team's own send writes one header line ahead of the body:
##   [<mark> ]*_<from>_*[ @<alias>] → <addressee>[; <addressee>]...<.>
## where each addressee is `[<mark> ]*_<member>_*[ <handle>]`, `<@U…>`, `<#C…>`, or the
## whole field is `@here` -- addressed to nobody in particular. Sets hdrAuthor and
## hdrAddressees; both empty when the text carries no such header.
function readHeader(text,   arrow, fromPart, toPart, endPos, entryTotal, parts, entryAt, entry, nm, out) {
	hdrAuthor = "" ; hdrAddressees = ""
	arrow = index(text, " → ")
	if (arrow == 0) return
	fromPart = substr(text, 1, arrow - 1)
	if (!match(fromPart, /\*_[^*]+_\*/)) return
	## The header is the message's first line: nothing but a mark may stand before the sender.
	if (RSTART > 1 && substr(fromPart, 1, RSTART - 1) ~ /[^ ]+ [^ ]/) return
	hdrAuthor = substr(fromPart, RSTART + 2, RLENGTH - 4)
	toPart = substr(text, arrow + length(" → "))
	## The field ends at the first `.` that closes it: end of text, or `. ` before the body.
	endPos = index(toPart, ". ")
	if (endPos == 0) { endPos = length(toPart) ; if (substr(toPart, endPos, 1) == ".") endPos-- ; else endPos = length(toPart) ; }
	else endPos--
	toPart = substr(toPart, 1, endPos)
	## A post that names nobody is headed "this conversation", which the send writes; "@here" is the older form, read as well.
	if (toPart == "this conversation" || toPart == "@here") { hdrAddressees = "@here (unaddressed)" ; return ; }
	entryTotal = split(toPart, parts, "; ")
	out = ""
	for (entryAt = 1; entryAt <= entryTotal; entryAt++) {
		entry = parts[entryAt]
		if (match(entry, /\*_[^*]+_\*/)) nm = substr(entry, RSTART + 2, RLENGTH - 4)
		else if (match(entry, /<@[A-Z0-9]+>/)) nm = whoIs(substr(entry, RSTART + 2, RLENGTH - 3))
		else if (match(entry, /<#[A-Z0-9]+>/)) nm = substr(entry, RSTART + 2, RLENGTH - 3)
		else nm = entry
		if (nm != "") out = out (out == "" ? "" : ", ") nm
	}
	hdrAddressees = out
}

## No header: the platform's own mentions in the text are the addressees, a
## channel-wide mention is nobody in particular, and none at all is said as such.
function textMentions(text,   rest, out, id) {
	if (text ~ /<!(here|channel|everyone)>/) return "@here (unaddressed)"
	out = "" ; rest = text
	while (match(rest, /<@[A-Z0-9]+(\|[^>]*)?>/)) {
		id = substr(rest, RSTART + 2, RLENGTH - 3)
		sub(/\|.*/, "", id)
		out = out (out == "" ? "" : ", ") whoIs(id)
		rest = substr(rest, RSTART + RLENGTH)
	}
	return (out == "" ? "(none stated)" : out)
}

## Prints the current leg under its own legChannel; resetLeg() is the separate reset.
function flushLeg(   loopAt, oneText) {
	if (itemCount == 0) return
	for (loopAt = 0; loopAt < itemCount; loopAt++) {
		printf("## slack-message %s:%s\n", legChannel, tsOf[loopAt])
		printf("source: %s\n", source)
		printf("channel: %s\n", legChannel)
		if (legIdentity != "") printf("identity: %s\n", legIdentity)
		printf("ts: %s\n", tsOf[loopAt])
		printf("user: %s\n", (loopAt in userOf) ? whoIs(userOf[loopAt]) : "?")
		## A date token reads as its fallback, in the header fields and in the text alike.
		oneText = oneLine(dateFallbacks(textOf[loopAt]))
		readHeader(oneText)
		if (hdrAuthor != "") {
			printf("author: %s\n", hdrAuthor)
			printf("addressees: %s\n", (hdrAddressees == "" ? "(none stated)" : hdrAddressees))
		} else {
			printf("author: %s\n", (loopAt in userOf) ? whoIs(userOf[loopAt]) : "?")
			printf("addressees: %s\n", textMentions(oneText))
		}
		if (loopAt in threadTsOf) printf("thread-ts: %s\n", threadTsOf[loopAt])
		if ((loopAt in replyCountOf) && replyCountOf[loopAt] + 0 > 0) printf("reply-count: %s\n", replyCountOf[loopAt])
		printf("text: %s\n", oneText)
		printf("\n")
	}
}

function resetLeg() {
	delete tsOf
	delete userOf
	delete textOf
	delete threadTsOf
	delete replyCountOf
	itemCount = 0
}

function emitLeaf(path, raw, val,   rest, idx, after) {
	if (kind == "slack") {
		if (path == "ok") { apiOk = val; apiOkSeen = 1; return; }
		if (path == "error") { apiError = val; return; }
		if (index(path, "messages.") != 1) return
		rest = substr(path, length("messages.") + 1)
	} else {
		## Trello returns a bare top-level array, so every path arrives as `.<idx>.<field>`.
		rest = path
		sub(/^\./, "", rest)
	}

	idx = rest
	sub(/\..*/, "", idx)
	if (idx !~ /^[0-9]+$/) return
	if (idx + 1 > itemCount) itemCount = idx + 1
	if (index(rest, idx ".") != 1) return
	after = substr(rest, length(idx) + 2)

	if (kind == "slack") {
		if (after == "ts") { tsOf[idx] = val; return; }
		if (after == "user") { userOf[idx] = val; return; }
		if (after == "bot_id" && !(idx in userOf)) { userOf[idx] = val; return; }
		if (after == "text") { textOf[idx] = val; return; }
		if (after == "thread_ts") { threadTsOf[idx] = val; return; }
		if (after == "reply_count") { replyCountOf[idx] = val; return; }
		return
	}

	if (after == "id") { idOf[idx] = val; return; }
	if (after == "type") { typeOf[idx] = val; return; }
	if (after == "date") { dateOf[idx] = val; return; }
	if (after == "unread") { unreadOf[idx] = val; return; }
	if (after == "memberCreator.username") { fromOf[idx] = val; return; }
	if (after == "data.text") { textOf[idx] = val; return; }
	if (after == "data.card.name") { cardOf[idx] = val; return; }
	if (after == "data.board.name") { boardOf[idx] = val; return; }
}

function parseValue(path,   oneChar, startp, val, raw, rawPos) {
	skipws()
	oneChar = charList[cursorAt]
	if (oneChar == "\"") {
		val = parseString()
		emitLeaf(path, "", val)
	} else if (oneChar == "{") {
		if (path == "") sawJsonRoot = 1
		parseObject(path)
	} else if (oneChar == "[") {
		if (path == "") sawJsonRoot = 1
		parseArray(path)
	} else if (oneChar == "t") {
		cursorAt += 4
		emitLeaf(path, "true", "true")
	} else if (oneChar == "f") {
		cursorAt += 5
		emitLeaf(path, "false", "false")
	} else if (oneChar == "n") {
		cursorAt += 4
		emitLeaf(path, "null", "")
	} else {
		startp = cursorAt
		while (cursorAt <= charTotal) {
			oneChar = charList[cursorAt]
			if (oneChar == "-" || oneChar == "+" || oneChar == "." || oneChar == "e" || oneChar == "E" || (oneChar >= "0" && oneChar <= "9")) cursorAt++
			else break
		}
		raw = ""
		for (rawPos = startp; rawPos < cursorAt; rawPos++) raw = raw charList[rawPos]
		emitLeaf(path, raw, raw)
	}
}

function parseObject(path,   key, keypath, oneChar) {
	cursorAt++ # skip {
	skipws()
	if (charList[cursorAt] == "}") { cursorAt++; return; }
	while (1) {
		skipws()
		key = parseString()
		skipws()
		cursorAt++ # skip :
		keypath = (path == "") ? key : path "." key
		parseValue(keypath)
		skipws()
		oneChar = charList[cursorAt]
		if (oneChar == ",") { cursorAt++; continue; }
		else if (oneChar == "}") { cursorAt++; break; }
		else break
	}
}

function parseArray(path,   idx, oneChar) {
	cursorAt++ # skip [
	skipws()
	idx = 0
	if (charList[cursorAt] == "]") { cursorAt++; return; }
	while (1) {
		parseValue(path "." idx)
		idx++
		skipws()
		oneChar = charList[cursorAt]
		if (oneChar == ",") { cursorAt++; continue; }
		else if (oneChar == "]") { cursorAt++; break; }
		else break
	}
}

## Leg-boundary marker (Slack only), matched before the catch-all parse rule below:
## flushes the previous leg under its own channel id, resets, opens the new leg.
## More than one marker per leg is expected; flushLeg()'s itemCount guard makes the
## extra hits update legChannel and nothing else.
kind == "slack" && /^## dm=/ {
	flushLeg()
	resetLeg()
	legChannel = $0
	sub(/^## dm=/, "", legChannel)
	sub(/ .*/, "", legChannel)
	## `identity=<user|bot>` on the marker line is optional; absent leaves this "".
	legIdentity = $0
	if (legIdentity ~ /identity=/) {
		sub(/^.*identity=/, "", legIdentity)
		sub(/ .*/, "", legIdentity)
	} else {
		legIdentity = ""
	}
	next
}

## One split, then sc[p] per byte: substr() per call makes the walk quadratic.
{ lineText = $0; charTotal = split(lineText, charList, ""); cursorAt = 1; parseValue(""); }

END {
	if (kindBad) exit 1
	if (!sawJsonRoot) {
		## Trello's own failure shape: a plain-text body with curl exiting 0.
		printf("⛔ ERROR: AgentsSessionContextCommsItems.awk: %s response was not JSON -- treat as NOT SCANNED, never as empty\n", kind) > "/dev/stderr"
		exit 1
	}
	if (kind == "slack" && apiOkSeen && apiOk == "false") {
		printf("⛔ ERROR: AgentsSessionContextCommsItems.awk: Slack API call failed: ok:false%s -- treat as NOT SCANNED, never as empty\n", (apiError != "" ? " error=" apiError : "")) > "/dev/stderr"
		exit 1
	}

	if (kind == "slack") {
		flushLeg()
	} else {
		## Oldest first. Trello's notifications endpoint returns newest-first, so
		## the array is walked BACKWARDS here -- every list an input-scan returns is
		## ordered oldest to newest, and a source's own ordering is not the
		## document's. The Slack path above reaches the same order by sorting on
		## `ts`; Trello carries no comparable key on every notification, so its own
		## documented ordering is reversed rather than a key invented for it.
		for (loopAt = itemCount - 1; loopAt >= 0; loopAt--) {
			printf("## trello-notification %s\n", idOf[loopAt])
			printf("type: %s\n", (loopAt in typeOf) ? typeOf[loopAt] : "?")
			printf("date: %s\n", (loopAt in dateOf) ? dateOf[loopAt] : "?")
			printf("unread: %s\n", (loopAt in unreadOf) ? unreadOf[loopAt] : "?")
			printf("from: %s\n", (loopAt in fromOf) ? fromOf[loopAt] : "?")
			if (loopAt in boardOf) printf("board: %s\n", oneLine(boardOf[loopAt]))
			if (loopAt in cardOf) printf("card: %s\n", oneLine(cardOf[loopAt]))
			if (loopAt in textOf) printf("text: %s\n", oneLine(textOf[loopAt]))
			printf("\n")
		}
	}
}
