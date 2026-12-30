## hub-console-parity.awk -- takes what the console can do against what the Hub does. Use as `awk -F '\t' -f hub-console-parity.awk hubLists=<rig-portal-lists.list> hubCommands=<rig-portal-commands.list> <list of pairs> <units of the console>`, the last two in this order.
## A pair is `<kind> <name> <hub|missing|terminal> <text>`: for `hub` the lists and commands of the Hub that do the same, for `terminal` the reason. The row `limit missing <number>` is the most that may be missing.
## Prints a line `FAULT <what>` for each thing wrong, `MISSING` and `TERMINAL` lines, and last `COUNT <units> <in the Hub> <missing> <terminal>`.
function readNames(filePath, isCommands,    rowText, rowFields, readState) {
	while ((readState = (getline rowText < filePath)) > 0) {
		if (rowText !~ /^#/ && split(rowText, rowFields, "\t") > 1 && !(isCommands && rowFields[2] == "later")) hubNames[rowFields[1]] = 1;
	}
	if (readState < 0) print "FAULT\tno file " filePath;
	close(filePath);
}
FNR == 1 { fileCount++; }
fileCount == 1 && FNR == 1 { readNames(hubLists, 0); readNames(hubCommands, 1); }
/^#/ || !NF { next; }
fileCount == 1 && $1 == "limit" { missingLimit = $3; next; }
fileCount == 1 {
	pairKey = $1 "\t" $2;
	if (pairKey in pairState) print "FAULT\tnamed twice: " $1 " " $2;
	pairState[pairKey] = $3; pairText[pairKey] = $4;
	if ($3 != "hub" && $3 != "missing" && $3 != "terminal") print "FAULT\tno such state: " $1 " " $2 " " $3;
	if ($3 != "missing" && $4 == "") print "FAULT\t" ($3 == "hub" ? "no name of the Hub: " : "no reason: ") $1 " " $2;
	hubCount = $3 == "hub" ? split($4, hubWords, " ") : 0;
	for (wordIndex = 1; wordIndex <= hubCount; wordIndex++) if (!(hubWords[wordIndex] in hubNames)) print "FAULT\tthe Hub does not do " hubWords[wordIndex] ": " $1 " " $2;
	next;
}
{
	unitKey = $1 "\t" $2; unitCount++; unitSeen[unitKey] = 1;
	if (!(unitKey in pairState)) { print "FAULT\tnot named: " $1 " " $2 " (" $3 ")"; next; }
	stateCount[pairState[unitKey]]++;
	if (pairState[unitKey] == "missing") print "MISSING\t" $1 " " $2;
	if (pairState[unitKey] == "terminal") print "TERMINAL\t" $1 " " $2 ": " pairText[unitKey];
}
END {
	if (!unitCount) print "FAULT\tthe console named nothing";
	for (pairKey in pairState) if (!(pairKey in unitSeen)) { sub(/\t/, " ", pairKey); print "FAULT\tthe console has it no more: " pairKey; }
	if (stateCount["missing"] + 0 > missingLimit + 0) print "FAULT\tmore is missing than before: " stateCount["missing"] + 0 " over " missingLimit + 0;
	if (stateCount["missing"] + 0 < missingLimit + 0) print "FAULT\tless is missing, so the limit goes down to " stateCount["missing"] + 0;
	print "COUNT\t" unitCount + 0 "\t" stateCount["hub"] + 0 "\t" stateCount["missing"] + 0 "\t" stateCount["terminal"] + 0;
}
