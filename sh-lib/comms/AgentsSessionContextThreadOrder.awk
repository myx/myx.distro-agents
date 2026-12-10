#!/usr/bin/env awk
## Thread reads in launch order: unknown recency first, then known recency newest first. Needs AgentsSessionContextTsKey.awk loaded before it, with -f.
BEGIN {
lineTotal = split(ENVIRON["THREAD_LATEST"], latestLines, "\n")
for (lineAt = 1; lineAt <= lineTotal; lineAt++) {
	if (latestLines[lineAt] == "") continue
	split(latestLines[lineAt], latestFields, " ")
	## An unparseable latest reply is no recency at all: read, never capped.
	if (tsKey(latestFields[2]) == "") continue
	if (!(latestFields[1] in latestOf) || tsKey(latestFields[2]) > tsKey(latestOf[latestFields[1]])) latestOf[latestFields[1]] = latestFields[2]
}
lineTotal = split(ENVIRON["THREAD_FLOORS"], floorLines, "\n")
for (lineAt = 1; lineAt <= lineTotal; lineAt++) {
	if (floorLines[lineAt] == "") continue
	split(floorLines[lineAt], floorFields, "\t")
	if (floorFields[1] == "") continue
	floorOf[floorFields[1]] = floorFields[2] ; originOf[floorFields[1]] = floorFields[3]
}
passCut = ENVIRON["PASS_CUTOFF"]
}
NF { readAt++ ; if ($1 in latestOf) { knownCount++ ; knownThreads[knownCount] = $1 ; knownIndex[knownCount] = readAt ; } else { printf "%s\t%s\t-\t%s\t%s\n", readAt, $1, (($1 in floorOf) ? floorOf[$1] : passCut), (($1 in originOf) ? originOf[$1] : "pass cut-off") ; } ; }
END {
for (outerAt = 2; outerAt <= knownCount; outerAt++) {
	movingThread = knownThreads[outerAt] ; movingIndex = knownIndex[outerAt] ; innerAt = outerAt - 1
	while (innerAt >= 1 && tsKey(latestOf[knownThreads[innerAt]]) < tsKey(latestOf[movingThread])) { knownThreads[innerAt + 1] = knownThreads[innerAt] ; knownIndex[innerAt + 1] = knownIndex[innerAt] ; innerAt-- ; }
	knownThreads[innerAt + 1] = movingThread ; knownIndex[innerAt + 1] = movingIndex
}
for (outerAt = 1; outerAt <= knownCount; outerAt++) printf "%s\t%s\t%s\t%s\t%s\n", knownIndex[outerAt], knownThreads[outerAt], latestOf[knownThreads[outerAt]], ((knownThreads[outerAt] in floorOf) ? floorOf[knownThreads[outerAt]] : passCut), ((knownThreads[outerAt] in originOf) ? originOf[knownThreads[outerAt]] : "pass cut-off")
}
