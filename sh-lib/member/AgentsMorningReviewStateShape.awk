#!/usr/bin/env awk
# The state-shape sample of --intern-op-morning-review-input-scan: board items
# whose own headers contradict the state folder they sit in. Each argument is a
# board item path, <...>/board/<state>/<item>.md. Only the frontmatter is read,
# never a body: each file is read with getline up to its closing `---`.
#
#   -v sampleCap=<n>   samples printed per rule (default 3)
#   -v valueWidth=<n>  a header value is cut to this many characters (default 100)
#   ENVIRON mrShapeEndedFile=<p>  optional: one session-id per line, sessions the
#                      spawned-sessions registry knows and holds none live
#   ENVIRON mrShapeRunsFile=<p>  optional: one spawn id per line, the runs with a
#                      spawn record here, whose item is reviewed by where its run
#                      reports to (a path, so through ENVIRON, never -v)
#
# Rules, one line each `<rule>: <n>`, then `(capped, <sampleCap> shown)` when n > sampleCap:
#   blocked-no-blocker         blocked, no `condition` and no `blocked-by`
#   parked-no-recheck-date     parked, no `recheck-date`
#   running-session-ended      running, `session-id` names an ended session
#   review-no-review-by        review, no `review-by`, and no run of its own here
#                              that it would fall to (its spawn-id names no record)
#   processed-no-processed-at  processed, no `processed-at`
# A file with no frontmatter carries none of these headers and counts as such.
BEGIN {
	if (sampleCap == "") sampleCap = 3
	if (valueWidth == "") valueWidth = 100
	ruleTotal = split("blocked-no-blocker parked-no-recheck-date running-session-ended review-no-review-by processed-no-processed-at", ruleList, " ")
	keyTotal = split("type status condition blocked-by recheck-date review-by session-id processed-at", keyList, " ")
	endedFile = ENVIRON["mrShapeEndedFile"]
	if (endedFile != "") {
		while ((getline lineText < endedFile) > 0) { if (lineText != "") endedSet[lineText] = 1 ; }
		close(endedFile)
	}
	runsFile = ENVIRON["mrShapeRunsFile"]
	if (runsFile != "") {
		while ((getline lineText < runsFile) > 0) { if (lineText != "") runSet[lineText] = 1 ; }
		close(runsFile)
	}
	for (argIndex = 1; argIndex < ARGC; argIndex++) {
		itemPath = ARGV[argIndex]
		partCount = split(itemPath, pathParts, "/")
		if (partCount < 2) continue
		itemName = pathParts[partCount] ; itemState = pathParts[partCount - 1]
		split("", headerMap) ; hasFm = 0 ; inFm = 0 ; lineNo = 0
		while ((getline lineText < itemPath) > 0) {
			lineNo++
			sub(/\r$/, "", lineText)
			if (lineNo == 1) { if (lineText == "---") { inFm = 1 ; hasFm = 1 ; continue ; } else break ; }
			if (lineText == "---") break
			headerKey = lineText ; sub(/:.*/, "", headerKey)
			if (headerKey == lineText || headerKey ~ /[ \t]/) continue
			headerValue = lineText ; sub(/^[^:]*:[ \t]*/, "", headerValue)
			if (!(headerKey in headerMap)) headerMap[headerKey] = headerValue
		}
		close(itemPath)
		ruleName = ""
		if (itemState == "blocked" && !("condition" in headerMap) && !("blocked-by" in headerMap)) ruleName = "blocked-no-blocker"
		else if (itemState == "parked" && !("recheck-date" in headerMap)) ruleName = "parked-no-recheck-date"
		else if (itemState == "running" && ("session-id" in headerMap) && (headerMap["session-id"] in endedSet)) ruleName = "running-session-ended"
		else if (itemState == "review" && !("review-by" in headerMap) && !(("spawn-id" in headerMap) && (headerMap["spawn-id"] in runSet))) ruleName = "review-no-review-by"
		else if (itemState == "processed" && !("processed-at" in headerMap)) ruleName = "processed-no-processed-at"
		if (ruleName == "") continue
		ruleCount[ruleName]++
		if (ruleCount[ruleName] > sampleCap) continue
		sampleText = "  " itemState "/" itemName "\n"
		if (!hasFm) sampleText = sampleText "    (no frontmatter)\n"
		for (keyIndex = 1; keyIndex <= keyTotal; keyIndex++) {
			if (!(keyList[keyIndex] in headerMap)) continue
			headerValue = headerMap[keyList[keyIndex]]
			if (length(headerValue) > valueWidth) { headerValue = substr(headerValue, 1, valueWidth) ; sub(/[\300-\377][\200-\277]*$/, "", headerValue) ; headerValue = headerValue "..." ; }
			sampleText = sampleText "    " keyList[keyIndex] ": " headerValue "\n"
		}
		sampleMap[ruleName] = sampleMap[ruleName] sampleText
	}
	for (ruleIndex = 1; ruleIndex <= ruleTotal; ruleIndex++) {
		ruleName = ruleList[ruleIndex]
		ruleHits = ruleCount[ruleName] + 0
		printf "%s: %d%s\n", ruleName, ruleHits, (ruleHits > sampleCap) ? " (capped, " sampleCap " shown)" : ""
		if (ruleHits > 0) printf "%s", sampleMap[ruleName]
	}
	exit 0
}
