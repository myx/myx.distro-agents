#!/usr/bin/env awk

# Offline coherence check for a tool-calling harness: every tool must appear in
# all four of its structural sites, and nothing may appear in fewer. Prints one
# `<entry>: OK|FAIL` line plus an indented detail line per discrepancy, and
# exits 1 if any assertion failed. Issues no request and touches no host.
#
# THE FOUR SITES SPAN TWO FILES: the tools JSON literal is in the wire adapter,
# AgentsOpenAiChatWire.sh; the announce arm, the dispatch arm and the tool
# function are in AgentsUniversalHarness.sh and the includes it sources. PASS BOTH -- passing one names the
# other in its failure. Functions are read off the core and are matched back to the
# arm that calls them, so a family of tools served by one shared handler is held to
# the same rule as a tool with a handler of its own, and an orphan handler is a FAIL.
#
# It proves coherence and nothing about behaviour. MAGIC.md's own "The harness
# instruments, and what each one proves" states what each of the four does not cover.

## Declaration site: matched on the literal envelope, since `name` also occurs
## inside parameter descriptions.
/\{"type":"function","function":\{"name":"/ {
	declLine = $0
	while (match(declLine, /\{"type":"function","function":\{"name":"[A-Za-z_]+"/)) {
		declFrag = substr(declLine, RSTART, RLENGTH)
		sub(/.*"name":"/, "", declFrag)
		sub(/"$/, "", declFrag)
		siteSeen["declared", declFrag] = 1 ; toolNames[declFrag] = 1
		declLine = substr(declLine, RSTART + RLENGTH)
	}
}

## A shell case pattern as an awk regex: `*` and `?` as the shell reads them, a bracket class kept as it is.
function globRegex(globText,    globOut, globChar, globAt) {
	globOut = "^"
	for (globAt = 1 ; globAt <= length(globText) ; globAt++) {
		globChar = substr(globText, globAt, 1)
		if (globChar == "*") { globOut = globOut ".*" ; }
		else if (globChar == "?") { globOut = globOut "." ; }
		else if (globChar == "[" || globChar == "]" || globChar ~ /[A-Za-z0-9_-]/) { globOut = globOut globChar ; }
		else { globOut = globOut "\\" globChar ; }
	}
	return globOut "$"
}

## The function a line belongs to, and the function site: a handler defined here.
/^[A-Za-z][A-Za-z0-9_]*\(\)/ {
	currentFn = $0 ; sub(/\(\).*$/, "", currentFn)
	if (currentFn ~ /^AgentsHarnessTool[A-Za-z]+$/) { fnDefined[currentFn] = 1 ; }
	armPieces = "" ; armDispatched = 0
}

## A handler is in use where any code line calls it, by any route: an arm, or another handler. Its own
## definition line, a load guard and a comment do not count.
!/^[ \t]*#/ {
	callLine = $0 ; gsub(/type AgentsHarnessTool[A-Za-z]+/, "", callLine)
	if ($0 ~ /^AgentsHarnessTool[A-Za-z]+\(\)/) { sub(/^AgentsHarnessTool[A-Za-z]+\(\)/, "", callLine) ; }
	while (match(callLine, /AgentsHarnessTool[A-Za-z]+/)) {
		calledFns[substr(callLine, RSTART, RLENGTH)] = 1
		callLine = substr(callLine, RSTART + RLENGTH)
	}
}

## An arm label at case depth in the announce function or the dispatch function: one or more shell patterns.
(currentFn == "AgentsHarnessAnnounceTool" || currentFn == "AgentsHarnessRunToolNow") && /^\t\t[][A-Za-z0-9_*?|-]+\)/ {
	armPieces = $0 ; sub(/^\t\t/, "", armPieces) ; sub(/\).*$/, "", armPieces)
	armDispatched = 0
	if (currentFn == "AgentsHarnessAnnounceTool" && armPieces != "*") {
		armCount = split(armPieces, armList, "|")
		for (armAt = 1 ; armAt <= armCount ; armAt++) { announcePat[++announceTotal] = armList[armAt] ; }
	}
}

## Dispatch site: an arm that assigns harnessResult, on its label line or below it. The handler it calls, where it
## calls one, must be defined; an arm that runs an operation script of its own names none.
currentFn == "AgentsHarnessRunToolNow" && armPieces != "" && armPieces != "*" && !armDispatched && /harnessResult="\$\( / {
	armDispatched = 1
	calledName = ""
	if ($0 ~ /harnessResult="\$\( AgentsHarnessTool/) { calledName = $0 ; sub(/.*harnessResult="\$\( /, "", calledName) ; sub(/[ \t].*$/, "", calledName) ; }
	armCount = split(armPieces, armList, "|")
	for (armAt = 1 ; armAt <= armCount ; armAt++) { dispatchPat[++dispatchTotal] = armList[armAt] ; dispatchCall[dispatchTotal] = calledName ; }
}

END {
	failedAny = 0
	missingDetail = ""
	## An arm naming one tool, with no pattern in it, is a tool too: one with no declaration is a FAIL.
	for (armAt = 1 ; armAt <= dispatchTotal ; armAt++) { if (dispatchPat[armAt] ~ /^[A-Za-z_]+$/) toolNames[dispatchPat[armAt]] = 1 ; }
	for (armAt = 1 ; armAt <= announceTotal ; armAt++) { if (announcePat[armAt] ~ /^[A-Za-z_]+$/) toolNames[announcePat[armAt]] = 1 ; }
	for (toolName in toolNames) {
		if (!((("declared" SUBSEP toolName) in siteSeen)))  { failedAny = 1 ; missingDetail = missingDetail sprintf("\n    %s: declared site missing", toolName) ; }
		announceFound = 0
		for (armAt = 1 ; armAt <= announceTotal && !announceFound ; armAt++) { if (toolName ~ globRegex(announcePat[armAt])) announceFound = 1 ; }
		if (!announceFound) { failedAny = 1 ; missingDetail = missingDetail sprintf("\n    %s: announce arm missing", toolName) ; }
		## The first arm that matches is the one a case runs.
		dispatchFound = 0
		for (armAt = 1 ; armAt <= dispatchTotal && !dispatchFound ; armAt++) { if (toolName ~ globRegex(dispatchPat[armAt])) dispatchFound = armAt ; }
		if (!dispatchFound) { failedAny = 1 ; missingDetail = missingDetail sprintf("\n    %s: dispatch arm missing", toolName) ; }
		else if (dispatchCall[dispatchFound] != "" && !(dispatchCall[dispatchFound] in fnDefined)) { failedAny = 1 ; missingDetail = missingDetail sprintf("\n    %s: its dispatch arm calls %s, which no function defines", toolName, dispatchCall[dispatchFound]) ; }
	}

	## Read from the function side: a handler nothing calls is invisible to the loop above.
	for (fnName in fnDefined) {
		if (!(fnName in calledFns)) {
			failedAny = 1
			missingDetail = missingDetail sprintf("\n    %s: defined, but nothing calls it", fnName)
		}
	}

	toolTotal = 0
	for (toolName in toolNames) toolTotal++
	if (toolTotal == 0) {
		## An empty population cannot fail, so it is a FAIL rather than a pass.
		print "HARNESS_TOOL_SITES: FAIL"
		print "  warn: no tool declarations found -- the extraction did not match this file"
		print "  fix:  check that the harness still declares tools as {\"type\":\"function\",...}"
		exit 1
	}

	if (failedAny) {
		print "HARNESS_TOOL_SITES: FAIL"
		printf "  warn: %d tool(s) examined, and one or more is absent from a site it must occupy:%s\n", toolTotal, missingDetail
		print "  fix:  add the missing site, or remove the tool from the sites it still occupies"
		exit 1
	}

	printf "HARNESS_TOOL_SITES: OK (%d tools, four sites each)\n", toolTotal
	exit 0
}
