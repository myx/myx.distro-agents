#!/usr/bin/awk -f
##
## AgentsKnowledgeStoreSpread.awk -- the sections of one MAGIC.md, split for the spread operation (F8.3,
## sh-lib/knowledge/AgentsTools.KnowledgeStore.decl.include). The same section unit as AgentsKnowledgeScan.awk: a heading
## down to the next heading of any depth, the heading line included; the lines ahead of the first heading and the front
## matter are kept as they stand. A section whose caption matches a glob of SPREAD_KEEP (one glob a line) stays; every
## other section moves to the store.
##
## Read: -v spreadFile=<path>, the one MAGIC.md.
## Written, through the variables (nothing on stdout):
##   SPREAD_KEPT     the file as it stays: front matter, the preamble, and every kept section, verbatim
##   SPREAD_MANIFEST one line a moved section: `<caption><TAB><body-file>`, the body the section's lines without its heading
##   the body files  SPREAD_DIR/<n>.body, one a moved section
## Every closing `}` below is preceded by a `;` (magic-developer's reference/shell.md axiom).
##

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

function keptSection(    posIndex) {
	for (posIndex = 1 ; posIndex <= keepCount ; posIndex++) { if (sectionCaption ~ keepRx[posIndex]) { return 1 ; } ; } ;
	return 0 ;
} ;

function flushSection(    posIndex) {
	if (sectionLines == 0) { return ; } ;
	if (sectionCaption == "") { for (posIndex = 1 ; posIndex <= sectionLines ; posIndex++) { print sectionText[posIndex] > keptPath ; } ; sectionLines = 0 ; return ; } ;
	if (keptSection()) {
		for (posIndex = 1 ; posIndex <= sectionLines ; posIndex++) { print sectionText[posIndex] > keptPath ; } ;
	} else {
		bodyFile = sprintf("%s/%d.body", spreadDir, ++movedCount) ;
		for (posIndex = 2 ; posIndex <= sectionLines ; posIndex++) { print sectionText[posIndex] > bodyFile ; } ;
		close(bodyFile) ;
		print sectionCaption "\t" bodyFile > manifestPath ;
	} ;
	sectionLines = 0 ;
} ;

BEGIN {
	keepLineCount = split(ENVIRON["SPREAD_KEEP"], keepGlob, "\n") ;
	keepCount = 0 ;
	for (posIndex = 1 ; posIndex <= keepLineCount ; posIndex++) { if (keepGlob[posIndex] != "") { keepRx[++keepCount] = globRegex(keepGlob[posIndex]) ; } ; } ;
	keptPath = ENVIRON["SPREAD_KEPT"] ;
	manifestPath = ENVIRON["SPREAD_MANIFEST"] ;
	spreadDir = ENVIRON["SPREAD_DIR"] ;
	movedCount = 0 ;
	sectionLines = 0 ; sectionCaption = "" ; inFront = 0 ; lineNo = 0 ; inFence = 0 ; fenceMark = "" ;
	while ((getline lineValue < spreadFile) > 0) {
		lineNo++ ;
		sub(/\r$/, "", lineValue) ;
		if (lineNo == 1 && lineValue == "---") { inFront = 1 ; print lineValue > keptPath ; continue ; } ;
		if (inFront) { print lineValue > keptPath ; if (lineValue == "---") { inFront = 0 ; } ; continue ; } ;
		if (match(lineValue, /^[ \t]*(```|~~~)/)) {
			markText = substr(lineValue, RSTART + RLENGTH - 3, 3) ;
			if (!inFence) { inFence = 1 ; fenceMark = markText ; } else if (markText == fenceMark) { inFence = 0 ; } ;
		} else if (!inFence && match(lineValue, /^#+[ \t]/) && RLENGTH <= 7) {
			flushSection() ;
			captionText = substr(lineValue, RLENGTH + 1) ;
			sub(/^[ \t]+/, "", captionText) ; sub(/[ \t]+#*[ \t]*$/, "", captionText) ; sub(/[ \t]+$/, "", captionText) ; gsub(/\t/, " ", captionText) ;
			sectionCaption = captionText ;
		} ;
		sectionLines++ ; sectionText[sectionLines] = lineValue ;
	} ;
	close(spreadFile) ;
	flushSection() ;
	close(keptPath) ; close(manifestPath) ;
} ;
