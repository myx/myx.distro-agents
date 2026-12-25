#!/usr/bin/awk -f
##
## AgentsKnowledgeScan.awk -- the sections of markdown files that answer a query (TeamKnowledge, F7.3: DistroAgentsKnowledge.fn.sh, whose
## include AgentsTools.Knowledge.decl.include runs it). stdin: the files to read, one path a line.
##
## THE QUERY is in the environment, KNOWLEDGE_QUERY, one token a line, in the order the options came:
##   `kw <text>`   a line holds the text, upper or lower case alike       `re <text>`   a line matches the extended regular expression
##   `gl <text>`   a whole line matches the shell glob (`*`, `?`, `[...]`)
##   `open and` / `open or` ... `close`   a group, all of its terms hold / any of them holds; the query as a whole is a group of `and`
## THE UNIT is the section: the lines of a heading down to the next heading of any depth, the heading line included; the lines ahead of a file's first
## heading are a section of their own, with no caption (a file with no heading is one). A term holds of a section when a line of that section answers
## it. A file's leading front matter, `---` down to the next, is not read; a `#` inside a code fence is no heading.
##
## OUTPUT, by -v queryFormat=:
##   list   a line for each section that answers: `<path><TAB><source><TAB><store><TAB><caption>` (an empty caption: the lines ahead of the first heading)
##   json   {"entries":[{"source":..,"store":..,"section":..,"snippet":..}]}, the snippet the section's own text (cut at 4000 bytes, "truncated":true then)
##   index  {"sections":[{"path":..,"source":..,"store":..,"heading-path":..,"heading":..,"text":..}]}, every section with the query not applied: the heading path
##          is the chain of captions joined by `>`, deepest last. This is the index engine's input.
##   check  nothing read and nothing printed: each `re` and `gl` term is compiled once, and awk ends at 2 on one it cannot
##          compile, so a caller refuses that term before the scan would fail it as an empty answer
##   rc 3   a source file could not be read, so the answer covers only the files that were. Each is named on stderr, and the
##          count closes them. A caller must not read that answer as a complete one.
## -v wsRoot=<workspace>/ and -v dataRoot=<team data root>/ turn a path into its source, relative to the one it lies under; the store is `board`,
## `vault`, `inbox` where the path lies under the team data root's board/, vault/ or inboxes/, and `docs` for any other.
##
## Every closing `}` below is preceded by a `;` (magic-developer's reference/shell.md axiom).
## A SOURCE FILE THAT CANNOT BE READ IS NAMED ON STDERR, and counted in one closing line: without it the file
## answers as one with nothing in it, and a query that answered nothing reads as a complete empty answer.
##

## A glob as an anchored regular expression, as LocalMergeMdFiles.awk reads one.
function globRegex(globText,    outText, posIndex, charText, classEnd) {
	outText = "^" ;
	for (posIndex = 1 ; posIndex <= length(globText) ; posIndex++) {
		charText = substr(globText, posIndex, 1) ;
		if (charText == "*") { outText = outText ".*" ; }
		else if (charText == "?") { outText = outText "." ; }
		else if (charText == "[") {
			classEnd = index(substr(globText, posIndex + 1), "]") ;
			if (classEnd > 0) { outText = outText "[" substr(globText, posIndex + 1, classEnd - 1) "]" ; posIndex += classEnd ; }
			else { outText = outText "\\[" ; } ;
		}
		else if (index("\\^$.|+(){}", charText) > 0) { outText = outText "\\" charText ; }
		else { outText = outText charText ; } ;
	} ;
	return outText "$" ;
} ;

## A text as the inside of a JSON string.
function jsonText(textValue,    outText, posIndex, charText) {
	gsub(/\\/, "\\\\", textValue) ; gsub(/"/, "\\\"", textValue) ; gsub(/\t/, "\\t", textValue) ; gsub(/\r/, "\\r", textValue) ; gsub(/\n/, "\\n", textValue) ;
	if (textValue !~ /[\001-\010\013\014\016-\037]/) { return textValue ; } ;
	outText = "" ;
	for (posIndex = 1 ; posIndex <= length(textValue) ; posIndex++) {
		charText = substr(textValue, posIndex, 1) ;
		if (charText < " ") { outText = outText sprintf("\\u%04x", index(controlChars, charText)) ; } else { outText = outText charText ; } ;
	} ;
	return outText ;
} ;

## Whether a line answers a term.
function lineAnswers(termNo, lineValue) {
	if (termKind[termNo] == "kw") { return index(tolower(lineValue), termNeedle[termNo]) > 0 ; } ;
	if (termKind[termNo] == "re") { return lineValue ~ termArg[termNo] ; } ;
	return lineValue ~ globRx[termNo] ;
} ;

## Whether the section read answers the query: the groups walked in order, a stack of them.
function sectionAnswers(    termNo, lineValue, depthLevel, tokenNo, termValue) {
	for (termNo = 1 ; termNo <= tokenCount ; termNo++) {
		termHit[termNo] = 0 ;
		if (termKind[termNo] == "open" || termKind[termNo] == "close") { continue ; } ;
		for (lineValue = 1 ; lineValue <= sectionLines ; lineValue++) { if (lineAnswers(termNo, sectionText[lineValue])) { termHit[termNo] = 1 ; break ; } ; } ;
	} ;
	depthLevel = 1 ; groupOp[1] = "and" ; groupValue[1] = 1 ;
	for (tokenNo = 1 ; tokenNo <= tokenCount ; tokenNo++) {
		if (termKind[tokenNo] == "open") { depthLevel++ ; groupOp[depthLevel] = termArg[tokenNo] ; groupValue[depthLevel] = ( termArg[tokenNo] == "and" ) ? 1 : 0 ; continue ; } ;
		if (termKind[tokenNo] == "close") { termValue = groupValue[depthLevel] ; depthLevel-- ; } else { termValue = termHit[tokenNo] ; } ;
		if (groupOp[depthLevel] == "and") { groupValue[depthLevel] = groupValue[depthLevel] && termValue ; } else { groupValue[depthLevel] = groupValue[depthLevel] || termValue ; } ;
	} ;
	return groupValue[1] ;
} ;

## The section read, if it answers it, or every section in the index format.
function flushSection(    lineValue, textValue, cutFlag) {
	if (sectionLines == 0) { return ; } ;
	textValue = "" ;
	for (lineValue = 1 ; lineValue <= sectionLines ; lineValue++) { textValue = textValue sectionText[lineValue] "\n" ; } ;
	if (textValue ~ /^[ \t\n]*$/) { sectionLines = 0 ; return ; } ;
	if (queryFormat == "index") {
		sub(/\n+$/, "", textValue) ;
		printf "%s{\"path\":\"%s\",\"source\":\"%s\",\"store\":\"%s\",\"heading-path\":\"%s\",\"heading\":\"%s\",\"text\":\"%s\"}", ( indexCount++ ? ",\n" : "" ), jsonText(filePath), jsonText(fileRef), jsonText(fileStore), jsonText(sectionPath), jsonText(sectionCaption), jsonText(textValue) ;
		sectionLines = 0 ;
		return ;
	} ;
	if (sectionAnswers()) {
		if (queryFormat == "json") {
			sub(/\n+$/, "", textValue) ; cutFlag = 0 ;
			if (length(textValue) > 4000) { textValue = substr(textValue, 1, 4000) ; cutFlag = 1 ; } ;
			printf "%s{\"source\":\"%s\",\"store\":\"%s\",\"section\":\"%s\",\"snippet\":\"%s\"%s}", ( entryCount++ ? ",\n" : "" ), jsonText(fileRef), jsonText(fileStore), jsonText(sectionCaption), jsonText(textValue), ( cutFlag ? ",\"truncated\":true" : "" ) ;
		} else {
			printf "%s\t%s\t%s\t%s\n", filePath, fileRef, fileStore, sectionCaption ;
		} ;
	} ;
	sectionLines = 0 ;
} ;

## A file read section by section. A path named in KNOWLEDGE_STORE_MAP (a store dumped to a scratch file, or one hit
## of the index) keeps the reference it stands for as its source, not the scratch path it was read through, and the
## word for its own group when the map carries one.
function scanFile(scanPath,    relPath, lineValue, inFront, lineNo, inFence, fenceMark, markText, captionText, posIndex, readRc, depthLevel) {
	filePath = scanPath ; fileStore = "docs" ; relPath = scanPath ;
	if (dataRoot != "" && index(scanPath, dataRoot) == 1) {
		relPath = substr(scanPath, length(dataRoot) + 1) ;
		fileStore = ( relPath ~ /^board\// ) ? "board" : ( relPath ~ /^vault\// ) ? "vault" : ( relPath ~ /^inboxes\// ) ? "inbox" : "team" ;
	} else if (wsRoot != "" && index(scanPath, wsRoot) == 1) { relPath = substr(scanPath, length(wsRoot) + 1) ; } ;
	fileRef = relPath ;
	for (posIndex = 1 ; posIndex <= storeMapCount ; posIndex++) { if (scanPath == storeMapPath[posIndex]) { fileRef = storeMapRef[posIndex] ; if (storeMapGroup[posIndex] != "") { fileStore = storeMapGroup[posIndex] ; } ; break ; } ; } ;
	sectionLines = 0 ; sectionCaption = "" ; sectionPath = "" ; chainCount = 0 ; inFront = 0 ; lineNo = 0 ; inFence = 0 ; fenceMark = "" ;
	while ((readRc = getline lineValue < scanPath) > 0) {
		lineNo++ ;
		sub(/\r$/, "", lineValue) ;
		if (lineNo == 1 && lineValue == "---") { inFront = 1 ; continue ; } ;
		if (inFront) { if (lineValue == "---") { inFront = 0 ; } ; continue ; } ;
		if (match(lineValue, /^[ \t]*(```|~~~)/)) {
			markText = substr(lineValue, RSTART + RLENGTH - 3, 3) ;
			if (!inFence) { inFence = 1 ; fenceMark = markText ; } else if (markText == fenceMark) { inFence = 0 ; } ;
		} else if (!inFence && match(lineValue, /^#+[ \t]/) && RLENGTH <= 7) {
			flushSection() ;
			captionText = substr(lineValue, RLENGTH + 1) ;
			sub(/^[ \t]+/, "", captionText) ; sub(/[ \t]+#*[ \t]*$/, "", captionText) ; sub(/[ \t]+$/, "", captionText) ; gsub(/\t/, " ", captionText) ;
			sectionCaption = captionText ;
			depthLevel = RLENGTH - 1 ;
			while (chainCount > 0 && chainDepth[chainCount] >= depthLevel) { chainCount-- ; } ;
			chainCount++ ; chainDepth[chainCount] = depthLevel ; chainCaption[chainCount] = captionText ;
			sectionPath = chainCaption[1] ;
			for (posIndex = 2 ; posIndex <= chainCount ; posIndex++) { sectionPath = sectionPath ">" chainCaption[posIndex] ; } ;
		} ;
		sectionLines++ ; sectionText[sectionLines] = lineValue ;
	} ;
	close(scanPath) ;
	## A FILE THAT COULD NOT BE READ IS NAMED, never left as a file with nothing in it: getline returns -1 for
	## a file it could not open or read, and 0 at end of file, and the loop above stops on both.
	if (readRc < 0) { unreadCount++ ; printf "# could not be read, so its sections are not in this answer: %s\n", scanPath > "/dev/stderr" ; } ;
	flushSection() ;
} ;

BEGIN {
	unreadCount = 0 ;
	for (codeNo = 1 ; codeNo < 32 ; codeNo++) { controlChars = controlChars sprintf("%c", codeNo) ; } ;
	queryCount = split(ENVIRON["KNOWLEDGE_QUERY"], queryLine, "\n") ;
	for (posIndex = 1 ; posIndex <= queryCount ; posIndex++) {
		if (queryLine[posIndex] == "") { continue ; } ;
		tokenCount++ ;
		gapPos = index(queryLine[posIndex], " ") ;
		if (gapPos == 0) { termKind[tokenCount] = queryLine[posIndex] ; termArg[tokenCount] = "" ; } else { termKind[tokenCount] = substr(queryLine[posIndex], 1, gapPos - 1) ; termArg[tokenCount] = substr(queryLine[posIndex], gapPos + 1) ; } ;
		if (termKind[tokenCount] == "kw") { termNeedle[tokenCount] = tolower(termArg[tokenCount]) ; } ;
		if (termKind[tokenCount] == "gl") { globRx[tokenCount] = globRegex(termArg[tokenCount]) ; } ;
	} ;
	if (queryFormat == "check") {
		for (termNo = 1 ; termNo <= tokenCount ; termNo++) { checkHit = (termKind[termNo] == "re") ? ("" ~ termArg[termNo]) : (termKind[termNo] == "gl") ? ("" ~ globRx[termNo]) : 0 ; } ;
		exit 0 ;
	} ;
	storeMapCount = 0 ;
	if ("KNOWLEDGE_STORE_MAP" in ENVIRON) {
		mapCount = split(ENVIRON["KNOWLEDGE_STORE_MAP"], mapLine, "\n") ;
		for (posIndex = 1 ; posIndex <= mapCount ; posIndex++) {
			if (mapLine[posIndex] == "") { continue ; } ;
			gapPos = index(mapLine[posIndex], "\t") ;
			if (gapPos > 0) {
				storeMapCount++ ;
				storeMapPath[storeMapCount] = substr(mapLine[posIndex], 1, gapPos - 1) ;
				mapRest = substr(mapLine[posIndex], gapPos + 1) ;
				gapPos = index(mapRest, "\t") ;
				if (gapPos > 0) { storeMapRef[storeMapCount] = substr(mapRest, 1, gapPos - 1) ; storeMapGroup[storeMapCount] = substr(mapRest, gapPos + 1) ; }
				else { storeMapRef[storeMapCount] = mapRest ; storeMapGroup[storeMapCount] = "" ; } ;
			} ;
		} ;
	} ;
	if (queryFormat == "json") { print "{\"entries\":[" ; } ;
	if (queryFormat == "index") { print "{\"sections\":[" ; } ;
} ;

NF { scanFile($0) ; } ;

END {
	if (queryFormat == "json") { print "" ; print "]}" ; } ;
	if (queryFormat == "index") { print "" ; print "]}" ; } ;
	if (unreadCount > 0) {
		printf "# %d source file(s) could not be read, so this answer covers only the sources that were read\n", unreadCount > "/dev/stderr" ;
		exit 3 ;
	} ;
} ;
