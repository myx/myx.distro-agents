#!/usr/bin/env awk

# Agent-written text on stdin to an HTML fragment on stdout, for --email-send; -v emailFormat=markdown|text matches its --format flag.
# The bare-URL, bare-address, code-span and emphasis rules mirror AgentsSlackBlocksBuild.awk; escaping covers ampersand, angle brackets, double quote.
# The full rule per format: MAGIC.md, section sh-lib/email/AgentsEmailHtmlBuild.awk.

BEGIN {
	if (emailFormat == "") emailFormat = "markdown"
	alnumChars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789"
	inFence = 0
	fenceLineCount = 0
	paraLineCount = 0
	outHtml = ""
	blockCount = 0
}

function htmlEscapeLine(lineText,   charAt, charText, lineLength, escapedText) {
	escapedText = ""
	lineLength = length(lineText)
	for (charAt = 1; charAt <= lineLength; charAt++) {
		charText = substr(lineText, charAt, 1)
		if (charText == "&") escapedText = escapedText "&amp;"
		else if (charText == "<") escapedText = escapedText "&lt;"
		else if (charText == ">") escapedText = escapedText "&gt;"
		else if (charText == "\"") escapedText = escapedText "&quot;"
		else escapedText = escapedText charText
	}
	return escapedText
}

function isSpaceCh(charText) {
	return (charText == " " || charText == "\t")
}

## Same departure as isPunctCh of AgentsSlackBlocksBuild.awk: punctuation minus backtick, apostrophe and double quote, so no extra flanking boundary.
function isPunctCh(charText) {
	if (charText == "" || charText == "`" || charText == "'" || charText == "\"") return 0
	return (index("!\"#$%&'()*+,-./:;<=>?@[\\]^_`{|}~", charText) > 0)
}

function dupCh(charText, repeatCount,   repeatedText, repeatAt) {
	repeatedText = ""
	for (repeatAt = 0; repeatAt < repeatCount; repeatAt++) repeatedText = repeatedText charText
	return repeatedText
}

function addTok(tokType, tokValue, tokCharText, tokLength) {
	tokenCount++
	tkType[tokenCount] = tokType ; tkText[tokenCount] = tokValue ; tkChar[tokenCount] = tokCharText
	tkLen[tokenCount] = tokLength ; tkOrigLen[tokenCount] = tokLength
	tkOpen[tokenCount] = 0 ; tkClose[tokenCount] = 0 ; tkBold[tokenCount] = 0 ; tkItalic[tokenCount] = 0
}

## HTML nests, so bold plus italic is a real nested strong and em, not a flattened combined style.
function wrapStyle(styleText, boldOn, italicOn) {
	if (styleText == "") return ""
	if (boldOn && italicOn) return "<strong><em>" htmlEscapeLine(styleText) "</em></strong>"
	if (boldOn) return "<strong>" htmlEscapeLine(styleText) "</strong>"
	if (italicOn) return "<em>" htmlEscapeLine(styleText) "</em>"
	return htmlEscapeLine(styleText)
}

## Ported from processEmphasis of AgentsSlackBlocksBuild.awk: the CommonMark emphasis step over the tokenizer delimiter list, output-format agnostic.
function processEmphasis(   closerAt, openerAt, openerFound, useLen, tokAt) {
	closerAt = 1
	while (closerAt <= tokenCount) {
		if (tkType[closerAt] != "delim" || !tkClose[closerAt] || tkLen[closerAt] == 0) { closerAt++ ; continue ; }
		openerAt = closerAt - 1
		openerFound = 0
		while (openerAt >= 1) {
			if (tkType[openerAt] == "delim" && tkLen[openerAt] > 0 && tkOpen[openerAt] && tkChar[openerAt] == tkChar[closerAt]) {
				if ((tkClose[openerAt] || tkOpen[closerAt]) \
				    && ((tkOrigLen[openerAt] + tkOrigLen[closerAt]) % 3 == 0) \
				    && !(tkOrigLen[openerAt] % 3 == 0 && tkOrigLen[closerAt] % 3 == 0)) {
					openerAt--
					continue
				}
				openerFound = 1
				break
			}
			openerAt--
		}
		if (!openerFound) {
			if (!tkOpen[closerAt]) {
				tkType[closerAt] = "text" ; tkText[closerAt] = dupCh(tkChar[closerAt], tkLen[closerAt]) ; tkLen[closerAt] = 0
			}
			closerAt++
			continue
		}
		useLen = (tkLen[openerAt] >= 2 && tkLen[closerAt] >= 2) ? 2 : 1
		for (tokAt = openerAt + 1; tokAt < closerAt; tokAt++) {
			if (useLen == 2) tkBold[tokAt] = 1 ; else tkItalic[tokAt] = 1
		}
		tkLen[openerAt] -= useLen ; tkLen[closerAt] -= useLen
		for (tokAt = openerAt + 1; tokAt < closerAt; tokAt++) {
			if (tkType[tokAt] == "delim") { tkType[tokAt] = "text" ; tkText[tokAt] = dupCh(tkChar[tokAt], tkLen[tokAt]) ; tkLen[tokAt] = 0 ; }
		}
		if (tkLen[openerAt] == 0) tkType[openerAt] = "used"
		if (tkLen[closerAt] == 0) { tkType[closerAt] = "used" ; closerAt++ ; }
	}
	for (tokAt = 1; tokAt <= tokenCount; tokAt++) {
		if (tkType[tokAt] == "delim") {
			if (tkLen[tokAt] > 0) { tkType[tokAt] = "text" ; tkText[tokAt] = dupCh(tkChar[tokAt], tkLen[tokAt]) ; }
			else tkType[tokAt] = "used"
		}
	}
}

function emitTokens(   tokAt, resText, curText, curBold, curItalic) {
	resText = "" ; curText = "" ; curBold = 0 ; curItalic = 0
	for (tokAt = 1; tokAt <= tokenCount; tokAt++) {
		if (tkType[tokAt] == "used") continue
		if (tkType[tokAt] == "text") {
			if (curText != "" && (tkBold[tokAt] != curBold || tkItalic[tokAt] != curItalic)) {
				resText = resText wrapStyle(curText, curBold, curItalic) ; curText = ""
			}
			curBold = tkBold[tokAt] ; curItalic = tkItalic[tokAt] ; curText = curText tkText[tokAt]
			continue
		}
		if (curText != "") { resText = resText wrapStyle(curText, curBold, curItalic) ; curText = "" ; }
		if (tkType[tokAt] == "code") resText = resText "<code>" htmlEscapeLine(tkText[tokAt]) "</code>"
		else if (tkType[tokAt] == "html") resText = resText tkText[tokAt]
	}
	if (curText != "") resText = resText wrapStyle(curText, curBold, curItalic)
	return resText
}

## Bare URL and address rule ported from parseInlineStyles of the Slack build: returns the HTML and sets lfLen, empty on no match; at a word boundary.
function tryLinkify(lineText, lineLength, startAt,   scanAt, charAt, spanText, closeChar, openChar, nestDepth,
                                   atSign, domainPart, lastDot, domainEnd, domainEndOk) {
	scanAt = startAt
	while (scanAt <= lineLength && !isSpaceCh(substr(lineText, scanAt, 1))) scanAt++
	spanText = substr(lineText, startAt, scanAt - startAt)
	while (length(spanText) > 0 && index(".,:!?'\"", substr(spanText, length(spanText), 1)) > 0) spanText = substr(spanText, 1, length(spanText) - 1)
	closeChar = (length(spanText) > 0) ? substr(spanText, length(spanText), 1) : ""
	if (closeChar == ")" || closeChar == "]") {
		openChar = (closeChar == ")") ? "(" : "["
		nestDepth = 0
		for (charAt = 1; charAt < length(spanText); charAt++) {
			if (substr(spanText, charAt, 1) == openChar) nestDepth++
			else if (substr(spanText, charAt, 1) == closeChar) nestDepth--
		}
		if (nestDepth <= 0) spanText = substr(spanText, 1, length(spanText) - 1)
	}
	if (substr(spanText, 1, 7) == "http://" || substr(spanText, 1, 8) == "https://") {
		lfLen = length(spanText)
		return "<a href=\"" htmlEscapeLine(spanText) "\">" htmlEscapeLine(spanText) "</a>"
	}
	atSign = index(spanText, "@")
	if (atSign > 1 && atSign < length(spanText) && substr(spanText, 1, 7) != "mailto:") {
		domainPart = substr(spanText, atSign + 1)
		lastDot = 0
		for (charAt = length(domainPart); charAt >= 1; charAt--) {
			if (substr(domainPart, charAt, 1) == ".") { lastDot = charAt ; break ; }
		}
		domainEnd = (lastDot > 0) ? substr(domainPart, lastDot + 1) : ""
		domainEndOk = (domainEnd != "")
		for (charAt = 1; domainEndOk && charAt <= length(domainEnd); charAt++) {
			if (index("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz", substr(domainEnd, charAt, 1)) == 0) domainEndOk = 0
		}
		if (lastDot > 0 && domainEndOk) {
			lfLen = length(spanText)
			return "<b style=\"color:#0000EE\">" htmlEscapeLine(spanText) "</b>"
		}
	}
	lfLen = 0
	return ""
}

## emailFormat=text: escape plus the bare-URL and bare-address rule only; no markdown construct is looked for.
function parseInlineText(lineText,   lineLength, charAt, linkHtml, resText) {
	lineLength = length(lineText)
	resText = ""
	charAt = 1
	while (charAt <= lineLength) {
		if (charAt == 1 || index(alnumChars, substr(lineText, charAt - 1, 1)) == 0) {
			linkHtml = tryLinkify(lineText, lineLength, charAt)
			if (lfLen > 0) { resText = resText linkHtml ; charAt += lfLen ; continue ; }
		}
		resText = resText htmlEscapeLine(substr(lineText, charAt, 1))
		charAt++
	}
	return resText
}

## emailFormat=markdown keeps the precedence of the Slack build minus its mention branch: escape, code span, link, bare URL or address, emphasis.
function parseInlineMarkdown(lineText,   lineLength, charAt, runEnd, scanAt, charText, closeIdx, spanText, runLen, linkHtml,
                                     prevCh, nextCh, beforeSp, beforePu, afterSp, afterPu, leftFlank, rightFlank,
                                     labelEnd, urlEnd, parenDepth, linkLabel, linkTarget) {
	lineLength = length(lineText)
	tokenCount = 0
	split("", tkType) ; split("", tkText) ; split("", tkChar)
	split("", tkLen) ; split("", tkOrigLen) ; split("", tkOpen)
	split("", tkClose) ; split("", tkBold) ; split("", tkItalic)
	charAt = 1
	while (charAt <= lineLength) {
		charText = substr(lineText, charAt, 1)
		if (charText == "\\" && charAt < lineLength && index("!\"#$%&'()*+,-./:;<=>?@[\\]^_`{|}~", substr(lineText, charAt + 1, 1)) > 0) {
			addTok("text", substr(lineText, charAt + 1, 1), "", 0) ; charAt += 2
			continue
		}
		if (charText == "`") {
			closeIdx = 0
			scanAt = charAt + 1
			while (scanAt <= lineLength) { if (substr(lineText, scanAt, 1) == "`") { closeIdx = scanAt ; break ; } ; scanAt++ ; }
			spanText = (closeIdx > 0) ? substr(lineText, charAt + 1, closeIdx - charAt - 1) : ""
			if (spanText != "") { addTok("code", spanText, "", 0) ; charAt = closeIdx + 1 ; continue ; }
			addTok("text", charText, "", 0) ; charAt++
			continue
		}
		if (charText == "[") {
			labelEnd = 0
			scanAt = charAt + 1
			while (scanAt <= lineLength) { if (substr(lineText, scanAt, 1) == "]") { labelEnd = scanAt ; break ; } ; scanAt++ ; }
			urlEnd = 0
			if (labelEnd > 0 && substr(lineText, labelEnd + 1, 1) == "(") {
				parenDepth = 1
				scanAt = labelEnd + 2
				while (scanAt <= lineLength) {
					if (substr(lineText, scanAt, 1) == "(") parenDepth++
					else if (substr(lineText, scanAt, 1) == ")") { parenDepth-- ; if (parenDepth == 0) { urlEnd = scanAt ; break ; } ; }
					scanAt++
				}
			}
			linkLabel = (urlEnd > 0) ? substr(lineText, charAt + 1, labelEnd - charAt - 1) : ""
			linkTarget = (urlEnd > 0) ? substr(lineText, labelEnd + 2, urlEnd - labelEnd - 2) : ""
			if (linkLabel != "" && linkTarget != "" && linkTarget !~ /[ \t]/) {
				addTok("html", "<a href=\"" htmlEscapeLine(linkTarget) "\">" htmlEscapeLine(linkLabel) "</a>", "", 0)
				charAt = urlEnd + 1
				continue
			}
			addTok("text", charText, "", 0) ; charAt++
			continue
		}
		if (charAt == 1 || index(alnumChars, substr(lineText, charAt - 1, 1)) == 0) {
			linkHtml = tryLinkify(lineText, lineLength, charAt)
			if (lfLen > 0) { addTok("html", linkHtml, "", 0) ; charAt += lfLen ; continue ; }
		}
		if (charText == "*" || charText == "_") {
			runEnd = charAt
			while (runEnd <= lineLength && substr(lineText, runEnd, 1) == charText) runEnd++
			runLen = runEnd - charAt
			prevCh = (charAt == 1) ? "" : substr(lineText, charAt - 1, 1)
			nextCh = (runEnd > lineLength) ? "" : substr(lineText, runEnd, 1)
			beforeSp = (prevCh == "" || isSpaceCh(prevCh))
			afterSp  = (nextCh == "" || isSpaceCh(nextCh))
			beforePu = isPunctCh(prevCh)
			afterPu  = isPunctCh(nextCh)
			leftFlank = (!afterSp && (!afterPu || (beforeSp || beforePu)))
			rightFlank = (!beforeSp && (!beforePu || (afterSp || afterPu)))
			addTok("delim", "", charText, runLen)
			if (charText == "*") {
				tkOpen[tokenCount] = leftFlank ; tkClose[tokenCount] = rightFlank
			} else {
				tkOpen[tokenCount]  = (leftFlank && (!rightFlank || beforePu))
				tkClose[tokenCount] = (rightFlank && (!leftFlank || afterPu))
			}
			charAt = runEnd
			continue
		}
		addTok("text", charText, "", 0)
		charAt++
	}
	processEmphasis()
	return emitTokens()
}

function appendBlock(blockHtml) {
	if (blockCount > 0) outHtml = outHtml "\n"
	outHtml = outHtml blockHtml
	blockCount++
}

function flushPara(    paraAt, paraHtml) {
	if (paraLineCount == 0) return
	paraHtml = ""
	for (paraAt = 1; paraAt <= paraLineCount; paraAt++) {
		if (paraAt > 1) paraHtml = paraHtml "<br>\n"
		paraHtml = paraHtml ( (emailFormat == "markdown") ? parseInlineMarkdown(paraLines[paraAt]) : parseInlineText(paraLines[paraAt]) )
		delete paraLines[paraAt]
	}
	paraLineCount = 0
	appendBlock("<p>" paraHtml "</p>")
}

## Verbatim, HTML-escaped only and never re-parsed: the same treatment a code span gets.
function flushFence(    fenceAt, fenceHtml) {
	if (fenceLineCount == 0) return
	fenceHtml = ""
	for (fenceAt = 1; fenceAt <= fenceLineCount; fenceAt++) {
		if (fenceAt > 1) fenceHtml = fenceHtml "\n"
		fenceHtml = fenceHtml htmlEscapeLine(fenceLines[fenceAt])
		delete fenceLines[fenceAt]
	}
	fenceLineCount = 0
	appendBlock("<pre>" fenceHtml "</pre>")
}

{
	inputLine = $0

	## Fence toggling is markdown only: in emailFormat=text a line of three backticks is ordinary text.
	if (emailFormat == "markdown" && substr(inputLine, 1, 3) == "```") {
		if (inFence) { flushFence(); inFence = 0; }
		else { flushPara(); inFence = 1; fenceLineCount = 0; }
		next
	}

	if (inFence) {
		fenceLines[++fenceLineCount] = inputLine
		next
	}

	if (inputLine == "") {
		flushPara()
		next
	}

	paraLines[++paraLineCount] = inputLine
}

END {
	if (inFence) { flushFence(); inFence = 0; }
	flushPara()
	print outHtml
}
