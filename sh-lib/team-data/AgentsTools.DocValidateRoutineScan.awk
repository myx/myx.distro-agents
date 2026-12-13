#!/usr/bin/env awk
# One read of a routine file for AgentsToolsDocValidateRuleSetsRoutine: records parted by \034, as a value can be empty.
# K key raw trimmed line | I routine section | W line | R line at | S line at (0: no exact line) | H count first heading
# An absent key's line is 1. A raw value is read as AgentsBoardItemFrontmatterPrintSelected.awk reads it.

BEGIN {
	keyTotal = split("type\034requires-session-kind\034executors\034maintainers\034invitees\034tracking-item\034start-context\034review-by\034cache-prefix\034access-control\034allows\034denies\034operations\034routine-lock-document\034runs-at\034runs-after\034includes\034wait-sources\034hands-over-to\034deliverables", keyOrder, "\034")
	for (itemAt = 1 ; itemAt <= keyTotal ; itemAt++) keyWant[keyOrder[itemAt]] = 1
	headTotal = split("Opening steps\034Steps\034Closure steps\034Routine's local procedures", headOrder, "\034")
	for (itemAt = 1 ; itemAt <= headTotal ; itemAt++) headWant[headOrder[itemAt]] = 1
}

NR == 1 && $0 == "---" { inFront = 1 ; next ; }
inFront && $0 == "---" { inFront = 0 ; next ; }

inFront {
	colonAt = index($0, ": ")
	if (colonAt > 0) {
		keyName = substr($0, 1, colonAt - 1)
		if (keyName in keyWant) {
			if (keyLine[keyName] == 0) keyLine[keyName] = NR
			if (keyRaw[keyName] == "") keyRaw[keyName] = substr($0, colonAt + 2)
		}
	}
	if (index($0, "includes: ") == 1) {
		incRest = substr($0, 11)
		incColon = index(incRest, ": ")
		if (incColon > 0) {
			incName = substr(incRest, 1, incColon - 1)
			incTail = substr(incRest, incColon + 2)
			partCount = split(incTail, incParts, ",")
			for (partAt = 1 ; partAt <= partCount ; partAt++) {
				incPart = incParts[partAt]
				gsub(/^[ \t]+|[ \t]+$/, "", incPart)
				if (incPart != "") { incNameBuf[++incN] = incName ; incSectionBuf[incN] = incPart ; }
			}
		}
	}
	if (index($0, "wait-sources: ") == 1) {
		waitValue = substr($0, length("wait-sources: ") + 1)
		gsub(/^[ \t]+|[ \t]+$/, "", waitValue)
		if (waitValue != "") waitBuf[++waitN] = waitValue
	}
	if (index($0, "references: ") == 1) {
		refValue = substr($0, length("references: ") + 1)
		gsub(/^[ \t]+|[ \t]+$/, "", refValue)
		if (refValue != "") { refBuf[++refN] = refValue ; refLineBuf[refN] = NR ; }
	}
	if (index($0, "input-scan-def: ") == 1) {
		scanRaw = substr($0, length("input-scan-def: ") + 1)
		scanValue = scanRaw
		gsub(/^[ \t]+|[ \t]+$/, "", scanValue)
		if (scanValue != "") {
			scanValBuf[++scanN] = scanValue
			scanExactBuf[scanN] = ( scanRaw == scanValue ) ? NR : 0
		}
	}
	next
}

# Outside the frontmatter: the root headings, outside code fences.
$0 ~ /^```/ { inFence = !inFence ; next ; }
!inFence && substr($0, 1, 2) == "# " {
	headName = substr($0, 3)
	if (headName in headWant) {
		if (headCount[headName] == 0) headFirst[headName] = NR
		headCount[headName]++
	}
}

END {
	for (itemAt = 1 ; itemAt <= keyTotal ; itemAt++) {
		keyName = keyOrder[itemAt]
		keyTrimmed = keyRaw[keyName]
		gsub(/^[ \t]+|[ \t]+$/, "", keyTrimmed)
		printf "K\034%s\034%s\034%s\034%d\n", keyName, keyRaw[keyName], keyTrimmed, ( keyLine[keyName] == 0 ? 1 : keyLine[keyName] )
	}
	for (itemAt = 1 ; itemAt <= incN ; itemAt++) printf "I\034%s\034%s\n", incNameBuf[itemAt], incSectionBuf[itemAt]
	for (itemAt = 1 ; itemAt <= waitN ; itemAt++) printf "W\034%s\n", waitBuf[itemAt]
	for (itemAt = 1 ; itemAt <= refN ; itemAt++) printf "R\034%s\034%d\n", refBuf[itemAt], refLineBuf[itemAt]
	# The first line whose whole text equals `input-scan-def: <value>`, per value.
	for (itemAt = 1 ; itemAt <= scanN ; itemAt++) {
		scanValue = scanValBuf[itemAt]
		if (scanExactBuf[itemAt] != 0 && !(scanValue in firstExact)) firstExact[scanValue] = scanExactBuf[itemAt]
	}
	for (itemAt = 1 ; itemAt <= scanN ; itemAt++) {
		scanValue = scanValBuf[itemAt]
		printf "S\034%s\034%d\n", scanValue, ( scanValue in firstExact ? firstExact[scanValue] : 1 )
	}
	for (itemAt = 1 ; itemAt <= headTotal ; itemAt++) {
		headName = headOrder[itemAt]
		printf "H\034%d\034%d\034%s\n", headCount[headName], headFirst[headName], headName
	}
}
