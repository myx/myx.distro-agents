#!/usr/bin/env awk
# Prints a caller-chosen, ordered subset of a board item's frontmatter keys; with -v selTitle=1, led by the body's first heading as `title:`.
# A key the item lacks is left out: an empty value tells the reader nothing and costs every scan a line.
# With -v selCap=N a value longer than N characters is cut there and says how long it was: a scan that lists many items does not carry a status history N times over.
# THE TITLE IS OPT-IN: AgentsToolsRoutineRequirements (AgentsTools.RoutineRequirements.decl.include) reads one key of a routine file through this program and takes
# the value off the one line it prints, so a line it did not ask for breaks every routine start. Only a caller that lists items asks for the title.
BEGIN {
	selWithTitle = ( selTitle + 0 == 1 ) ; selTitle = ""
	selCount = split(selHeaders, selOrder, "\034")
	for (selAt = 1; selAt <= selCount; selAt++) {
		selVals[selOrder[selAt]] = ""
		selFallback[selOrder[selAt]] = ""
	}
}
!seenFront && $0 == "---" {
	seenFront = 1
	inFront = 1
	next
}
inFront && $0 == "---" {
	inFront = 0
	closedFront = 1
	next
}
closedFront {
	if (selTitle == "" && substr($0, 1, 2) == "# ") selTitle = substr($0, 3)
	next
}
{
	selPos = index($0, ": ")
	if (selPos > 0) {
		selKey = substr($0, 1, selPos - 1)
		if (selKey in selVals) {
			if (inFront) {
				if (selVals[selKey] == "") selVals[selKey] = substr($0, selPos + 2)
			} else {
				if (selFallback[selKey] == "") selFallback[selKey] = substr($0, selPos + 2)
			}
		}
	}
}
END {
	if (selTitle != "" && selWithTitle) printf "title: %s\n", selTitle
	for (selAt = 1; selAt <= selCount; selAt++) {
		selKey = selOrder[selAt]
		selVal = selVals[selKey]
		if (!seenFront && selVal == "") selVal = selFallback[selKey]
		if (selCap + 0 > 0 && length(selVal) > selCap + 0) selVal = substr(selVal, 1, selCap + 0) " [cut: " length(selVal) " characters, the item holds the rest]"
		if (selVal != "") printf "%s: %s\n", selKey, selVal
	}
}
