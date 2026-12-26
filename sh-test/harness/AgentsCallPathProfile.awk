#!/usr/bin/env awk
## Takes the rows of AgentsCallPathTrace.bash-env.sh, -v skipText (whole paths left out: the rig's stubs), and -v bytesLimit and -v linesLimit, the two percents not to be passed.
## Prints one line: processes, bytes parsed, bytes of code never run and their percent, lines executed, unrelated lines and their percent, each percent kept or over its limit;
## then the five files with the most bytes never run, the five with the most unrelated lines, and every unrelated file:line with its count and reason.
## A file is parsed once for each source of it and once for a process that runs it as its script. Code never run: a function no process of the call entered,
## or a whole file no line of which ran. A line counts each time it runs, and is unrelated when every command of that run is one of:
##   load    a source of a file of which nothing used runs after it in that process
##   guard   a type or declare -F guard of a file of which nothing used runs after it
##   assign  an assignment or declaration of variables whose value the call never reads
##   test    a test, type check or case that ran nothing: no command on its line, no body under it, and not its function's own status
##   arm     a case arm standing above the arm taken (counted as a line run, since its pattern was tried)
function fullPath(pathName, dirName) {
	if ( pathName !~ /^\// ) { pathName = dirName "/" pathName ; }
	while ( sub(/\/\.\//, "/", pathName) ) { ; }
	gsub(/\/\/+/, "/", pathName) ;
	return pathName ;
}
function skipped(pathName) { return (pathName in skipPath) || pathName ~ /AgentsCallPathTrace\.bash-env\.sh$/ ; }
function baseName(pathName) { if ( pathName == "" ) { return "(bash-c)" ; } ; sub(/^.*\//, "", pathName) ; return pathName ; }
function indentOf(lineText) { match(lineText, /^[ \t]*/) ; return substr(lineText, 1, RLENGTH) ; }
function printTop(countOf, rowLabel, rowLimit,    rowKey, bestKey, rowDone, shownCount) {
	while ( rowLimit == 0 || shownCount < rowLimit ) {
		bestKey = "" ;
		for ( rowKey in countOf ) { if ( ! (rowKey in rowDone) && countOf[rowKey] > 0 && ( bestKey == "" || countOf[rowKey] > countOf[bestKey] || ( countOf[rowKey] == countOf[bestKey] && rowKey < bestKey ) ) ) { bestKey = rowKey ; } ; }
		if ( bestKey == "" ) { break ; }
		rowDone[bestKey] = 1 ; shownCount++ ;
		printf "       %s %7d %s\n", rowLabel, countOf[bestKey], bestKey ;
	}
}
## the lines of one file, its function ranges, the file of each function name, and the names a closing line reads (a redirection of a block)
function readFile(filePath,    recText, readRc, lineNum, headText, endNum, scanNum, headIndent, nameText) {
	while ( (readRc = (getline recText < filePath)) > 0 ) { fileLine[filePath, ++fileLines[filePath]] = recText ; fileBytes[filePath] += length(recText) + 1 ; }
	close(filePath) ;
	if ( readRc < 0 ) { unreadCount++ ; return ; }
	for ( lineNum = 1 ; lineNum <= fileLines[filePath] ; lineNum++ ) {
		headText = fileLine[filePath, lineNum] ;
		if ( headText ~ /^[ \t]*(done|fi|esac|\}|\))[ \t]*[0-9]*[<>|]/ ) { readNames(headText, closingRead) ; }
		if ( headText !~ /^[ \t]*(function[ \t]+)?[A-Za-z_][A-Za-z0-9_.:-]*[ \t]*\(\)/ ) { continue ; }
		sub(/[ \t]##.*$/, "", headText) ;
		endNum = 0 ;
		if ( headText ~ /\{.*\}[ \t]*;?[ \t]*$/ ) { endNum = lineNum ; }
		else {
			headIndent = indentOf(headText) ;
			for ( scanNum = lineNum + 1 ; scanNum <= fileLines[filePath] ; scanNum++ ) { if ( index(fileLine[filePath, scanNum], headIndent "}") == 1 ) { endNum = scanNum ; break ; } ; }
		}
		if ( ! endNum ) { continue ; }
		funcCount[filePath]++ ;
		funcFrom[filePath, funcCount[filePath]] = lineNum ; funcTo[filePath, funcCount[filePath]] = endNum ;
		nameText = headText ; sub(/^[ \t]*(function[ \t]+)?/, "", nameText) ; sub(/[ \t]*\(\).*$/, "", nameText) ;
		funcFile[nameText] = filePath ; funcEnd[filePath, nameText] = endNum ;
	}
}
function readNames(codeText, nameSet,    restText, nameText) {
	restText = codeText ;
	while ( match(restText, /\$(\{[#!]?)?[A-Za-z_][A-Za-z0-9_]*(\[[A-Za-z_][A-Za-z0-9_]*)?/) ) {
		nameText = substr(restText, RSTART, RLENGTH) ; restText = substr(restText, RSTART + RLENGTH) ;
		sub(/^\$(\{[#!]?)?/, "", nameText) ;
		if ( match(nameText, /\[/) ) { nameSet[substr(nameText, RSTART + 1)] = 1 ; nameText = substr(nameText, 1, RSTART - 1) ; }
		nameSet[nameText] = 1 ;
	}
	if ( index(codeText, "((") ) {
		restText = codeText ;
		while ( match(restText, /[A-Za-z_][A-Za-z0-9_]*/) ) { nameSet[substr(restText, RSTART, RLENGTH)] = 1 ; restText = substr(restText, RSTART + RLENGTH) ; }
	}
}
## the names a command only assigns or declares, space separated; empty for a command that does anything else, and for an export
function assignedNames(codeText,    flatText, tokenList, tokenCount, tokenNum, isDecl, nameText, foundNames) {
	if ( match(codeText, /^printf -v [A-Za-z_][A-Za-z0-9_]*/) ) { return substr(codeText, 11, RLENGTH - 10) ; }
	flatText = codeText ;
	gsub(/\\./, "q", flatText) ; gsub(/'[^']*'/, "q", flatText) ; gsub(/\$\{[^{}]*\}/, "q", flatText) ;
	while ( gsub(/\$\(\([^()]*\)\)|\$\([^()]*\)/, "q", flatText) ) { ; }
	gsub(/"[^"]*"/, "q", flatText) ; gsub(/=\([^()]*\)/, "=q", flatText) ;
	if ( flatText ~ /[<>|&;()]/ ) { return "" ; }
	tokenCount = split(flatText, tokenList, " ") ;
	for ( tokenNum = 1 ; tokenNum <= tokenCount ; tokenNum++ ) {
		if ( tokenNum == 1 && tokenList[1] ~ /^(local|declare|typeset|readonly)$/ ) { isDecl = 1 ; continue ; }
		if ( isDecl && tokenList[tokenNum] ~ /^-/ ) { if ( tokenList[tokenNum] ~ /[xfFp]/ ) { return "" ; } ; continue ; }
		if ( ! match(tokenList[tokenNum], /^[A-Za-z_][A-Za-z0-9_]*/) ) { return "" ; }
		nameText = substr(tokenList[tokenNum], 1, RLENGTH) ;
		if ( substr(tokenList[tokenNum], RLENGTH + 1) !~ /^(\[[^]]*\])?\+?=/ ) { if ( ! isDecl || length(nameText) != length(tokenList[tokenNum]) ) { return "" ; } ; nameText = nameText "?" ; }
		foundNames = foundNames " " nameText ;
	}
	return substr(foundNames, 2) ;
}
## whether a test that ran no command on its own line still chose something: a body under it ran, or it is the status its function returns
function testUsed(eventNum,    filePath, lineNum, headText, headIndent, scanNum, scanText, endNum, nextNum, funcName) {
	filePath = evPath[eventNum] ; lineNum = evLine[eventNum] ; funcName = evFunc[eventNum] ;
	if ( filePath == "" ) { return 0 ; }
	headText = fileLine[filePath, lineNum] ; sub(/[ \t]#.*$/, "", headText) ; sub(/[ \t]+$/, "", headText) ;
	if ( (filePath, funcName) in funcEnd ) {
		endNum = funcEnd[filePath, funcName] ;
		for ( scanNum = lineNum + 1 ; scanNum < endNum && fileLine[filePath, scanNum] ~ /^[ \t]*(#.*)?$/ ; scanNum++ ) { ; }
		if ( scanNum >= endNum && headText !~ /(then|\{|do| in)$/ ) { return 1 ; }
	}
	nextNum = evNext[eventNum] ;
	if ( headText !~ /(then|\{|do| in)$/ || ! nextNum || evPath[nextNum] != filePath || evLine[nextNum] <= lineNum ) { return 0 ; }
	headIndent = indentOf(headText) ; endNum = 0 ;
	for ( scanNum = lineNum + 1 ; scanNum <= fileLines[filePath] && ! endNum ; scanNum++ ) {
		scanText = fileLine[filePath, scanNum] ;
		if ( indentOf(scanText) == headIndent && substr(scanText, length(headIndent) + 1) ~ /^(fi|done|esac|elif|\})/ ) { endNum = scanNum ; }
	}
	return evLine[nextNum] < endNum ;
}
## the arms of a multi-line case standing above the arm that ran
function armsAbove(eventNum,    filePath, lineNum, scanNum, scanText, depthNum, armOpen, armCount, armLine, nextNum, armNum, takenArm, endNum) {
	filePath = evPath[eventNum] ; lineNum = evLine[eventNum] ; nextNum = evNext[eventNum] ;
	if ( filePath == "" || ! nextNum || evPath[nextNum] != filePath || fileLine[filePath, lineNum] !~ /[ \t]in[ \t]*(#.*)?$/ ) { return ; }
	armOpen = 1 ;
	for ( scanNum = lineNum + 1 ; scanNum <= fileLines[filePath] ; scanNum++ ) {
		scanText = fileLine[filePath, scanNum] ; sub(/[ \t]##.*$/, "", scanText) ;
		if ( scanText ~ /^[ \t]*(#.*)?$/ ) { continue ; }
		if ( ! depthNum && scanText ~ /^[ \t]*esac/ ) { endNum = scanNum ; break ; }
		if ( ! depthNum && armOpen ) { armLine[++armCount] = scanNum ; armOpen = 0 ; }
		if ( scanText ~ /(^|[ \t;])case [^;]* in([ \t]|$)/ ) { depthNum++ ; }
		if ( depthNum && scanText ~ /(^|[ \t;])esac([ \t;)]|$)/ ) { depthNum-- ; }
		if ( ! depthNum && scanText ~ /;;[ \t]*$/ ) { armOpen = 1 ; }
	}
	if ( evLine[nextNum] <= lineNum || evLine[nextNum] >= endNum ) { return ; }
	for ( armNum = 1 ; armNum <= armCount ; armNum++ ) { if ( armLine[armNum] <= evLine[nextNum] ) { takenArm = armNum ; } ; }
	for ( armNum = 1 ; armNum < takenArm ; armNum++ ) { lineTotal++ ; countOther(filePath, armLine[armNum], "arm") ; }
}
function countOther(filePath, lineNum, reasonText) {
	lineOther++ ; otherFile[baseName(filePath)]++ ; otherLine[baseName(filePath) ":" lineNum " " reasonText]++ ;
}
BEGIN {
	FS = "\t" ;
	split(skipText, wordList, " ") ; for ( wordKey in wordList ) { skipPath[fullPath(wordList[wordKey], "")] = 1 ; }
	split("IFS LANG LC_ALL LC_COLLATE LC_CTYPE PATH HOME BASH_ENV OPTIND PS4 TMPDIR REPLY", wordList, " ") ; for ( wordKey in wordList ) { shellRead[wordList[wordKey]] = 1 ; }
}
$1 == "P" { procImage[$2] = ++procCount ; procDir[$2] = $3 ; next ; }
$1 == "S" {
	if ( $4 == "" ) { next ; }
	filePath = fullPath($4, $3) ;
	pathAlias[procImage[$2], $4] = filePath ;
	if ( skipped(filePath) ) { next ; }
	loadedIn[procImage[$2], filePath] = 1 ; parseCount[filePath]++ ; pendingLoad[procImage[$2]] = filePath ;
	next ;
}
$1 == "L" {
	imageNum = procImage[$2] ; filePath = "" ;
	if ( $3 != "" ) { filePath = ( (imageNum, $3) in pathAlias ) ? pathAlias[imageNum, $3] : fullPath($3, procDir[$2]) ; }
	if ( filePath != "" && skipped(filePath) ) { next ; }
	if ( filePath != "" ) {
		if ( ! ((imageNum, filePath) in loadedIn) ) { loadedIn[imageNum, filePath] = 1 ; parseCount[filePath]++ ; }
		lineHit[filePath, $4] = 1 ; fileHit[filePath] = 1 ;
	}
	evImage[++evCount] = imageNum ; evPath[evCount] = filePath ; evLine[evCount] = $4 ; evFunc[evCount] = $5 ; evCode[evCount] = $6 ;
	if ( $6 ~ /^(\.|source) / ) { evLoad[evCount] = pendingLoad[imageNum] ; delete pendingLoad[imageNum] ; }
	if ( lastEvent[imageNum] ) { evNext[lastEvent[imageNum]] = evCount ; }
	lastEvent[imageNum] = evCount ;
}
END {
	for ( filePath in parseCount ) { readFile(filePath) ; }
	for ( filePath in parseCount ) {
		unusedBytes = 0 ;
		if ( ! (filePath in fileHit) ) { unusedBytes = fileBytes[filePath] ; }
		else {
			split("", lineUnused) ;
			for ( funcNum = 1 ; funcNum <= funcCount[filePath] ; funcNum++ ) {
				for ( scanNum = funcFrom[filePath, funcNum] ; scanNum <= funcTo[filePath, funcNum] && ! ((filePath, scanNum) in lineHit) ; scanNum++ ) { ; }
				if ( scanNum > funcTo[filePath, funcNum] ) { for ( scanNum = funcFrom[filePath, funcNum] ; scanNum <= funcTo[filePath, funcNum] ; scanNum++ ) { lineUnused[scanNum] = 1 ; } ; }
			}
			for ( lineNum in lineUnused ) { unusedBytes += length(fileLine[filePath, lineNum]) + 1 ; }
		}
		parsedTotal += fileBytes[filePath] * parseCount[filePath] ;
		unusedTotal += unusedBytes * parseCount[filePath] ;
		unusedOf[baseName(filePath)] += unusedBytes * parseCount[filePath] ;
	}
	## which assignments are read: forwards, a value counts when a command reads the name before the next value replaces it
	for ( eventNum = 1 ; eventNum <= evCount ; eventNum++ ) {
		split("", nowRead) ; readNames(evCode[eventNum], nowRead) ;
		## an export hands its names to other processes, so it reads them
		if ( evCode[eventNum] ~ /^(export|declare -x) / ) { restText = evCode[eventNum] ; while ( match(restText, /[A-Za-z_][A-Za-z0-9_]*/) ) { nowRead[substr(restText, RSTART, RLENGTH)] = 1 ; restText = substr(restText, RSTART + RLENGTH) ; } ; }
		for ( nameText in nowRead ) {
			if ( nameText in pendingValue ) { valueRead[pendingValue[nameText]] = 1 ; }
			if ( nameText in pendingDecl ) { declCount = split(pendingDecl[nameText], declList, " ") ; for ( declNum = 1 ; declNum <= declCount ; declNum++ ) { valueRead[declList[declNum]] = 1 ; } ; delete pendingDecl[nameText] ; }
		}
		nameCount = split(assignedNames(evCode[eventNum]), nameList, " ") ;
		if ( nameCount ) { evAssign[eventNum] = 1 ; }
		for ( nameNum = 1 ; nameNum <= nameCount ; nameNum++ ) {
			nameText = nameList[nameNum] ;
			if ( sub(/\?$/, "", nameText) ) { pendingDecl[nameText] = pendingDecl[nameText] " " eventNum ; }
			else { pendingValue[nameText] = eventNum ; }
			if ( (nameText in shellRead) || (nameText in closingRead) ) { valueRead[eventNum] = 1 ; }
		}
	}
	## runs of one line: the consecutive commands of one process on one line of one function
	for ( eventNum = 1 ; eventNum <= evCount ; eventNum++ ) {
		imageNum = evImage[eventNum] ; lineKey = evPath[eventNum] SUBSEP evLine[eventNum] SUBSEP evFunc[eventNum] ;
		if ( lineKey != lastKey[imageNum] ) { lastKey[imageNum] = lineKey ; lastRun[imageNum] = ++runCount ; }
		runOf = lastRun[imageNum] ;
		runEvents[runOf] = runEvents[runOf] " " eventNum ;
	}
	## backwards, so that everything a source or a guard brought in is already judged used or not when it is reached
	for ( runNum = runCount ; runNum >= 1 ; runNum-- ) {
		partCount = split(runEvents[runNum], partList, " ") ;
		isUsed = 0 ; reasonText = "" ;
		for ( partNum = partCount ; partNum >= 1 ; partNum-- ) {
			eventNum = partList[partNum] + 0 ; codeText = evCode[eventNum] ; imageNum = evImage[eventNum] ;
			if ( codeText ~ /^(\.|source) / ) {
				if ( evLoad[eventNum] == "" || ((imageNum, evLoad[eventNum]) in usedFile) ) { isUsed = 1 ; } else { reasonText = "load" ; }
			} else if ( codeText ~ /^(! )?(type|declare -F) / ) {
				nameText = codeText ; sub(/^(! )?(type|declare -F) (-[a-zA-Z]+ )*/, "", nameText) ; sub(/[^A-Za-z0-9_.:-].*$/, "", nameText) ;
				if ( ! (nameText in funcFile) || ((imageNum, funcFile[nameText]) in usedFile) ) { isUsed = 1 ; } else { reasonText = "guard" ; }
			} else if ( codeText ~ /^(! )?(\[|\(\(|test |command -v |case )/ ) {
				if ( testUsed(eventNum) ) { isUsed = 1 ; } else if ( reasonText == "" ) { reasonText = "test" ; }
			} else if ( eventNum in evAssign ) {
				if ( eventNum in valueRead ) { isUsed = 1 ; } else if ( reasonText == "" ) { reasonText = "assign" ; }
			} else { isUsed = 1 ; }
		}
		eventNum = partList[1] + 0 ; lineTotal++ ;
		if ( isUsed ) { usedFile[evImage[eventNum], evPath[eventNum]] = 1 ; } else { countOther(evPath[eventNum], evLine[eventNum], reasonText) ; }
		for ( partNum = 1 ; partNum <= partCount ; partNum++ ) { if ( evCode[partList[partNum] + 0] ~ /^case / ) { armsAbove(partList[partNum] + 0) ; } ; }
	}
	bytesShare = parsedTotal ? 100 * unusedTotal / parsedTotal : 0 ; linesShare = lineTotal ? 100 * lineOther / lineTotal : 0 ;
	printf "processes=%d parsed-bytes=%d unused-bytes=%d unused-bytes-pct=%.1f bytes-limit=%s lines=%d unrelated-lines=%d unrelated-lines-pct=%.1f lines-limit=%s unread-files=%d\n", procCount, parsedTotal, unusedTotal, bytesShare, ( bytesShare > bytesLimit ? "over" : "kept" ), lineTotal, lineOther, linesShare, ( linesShare > linesLimit ? "over" : "kept" ), unreadCount ;
	printTop(unusedOf, "bytes never run", 5) ;
	printTop(otherFile, "lines unrelated", 5) ;
	printTop(otherLine, "offender", 0) ;
}
