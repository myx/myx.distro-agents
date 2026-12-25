#!/usr/bin/env awk
# Prints each distinct Help.DistroAgentsTools.exec.include line whose op name is on the allow-list.
BEGIN {
	nameCount = split(ENVIRON["MDAT_MEMBER_HELP_NAMES"], nameLines, "\n");
	for (lineIndex = 1; lineIndex <= nameCount; lineIndex++) { if (nameLines[lineIndex] != "") nameList[nameLines[lineIndex]] = 1; };
	## The coordinator's own operations are shown to the member by their names, never by a family prefix that happens to start them (--client-operation-run under --client-*).
	nameCount = split(ENVIRON["MDAT_MEMBER_HELP_EXCLUDE"], nameLines, "\n");
	for (lineIndex = 1; lineIndex <= nameCount; lineIndex++) { if (nameLines[lineIndex] != "") excludeList[nameLines[lineIndex]] = 1; };
}
{
	helpLine = $0;
	sub(/^echo "/, "", helpLine);
	sub(/" >&2$/, "", helpLine);
	for (opName in nameList) {
		matchedFlag = 0;
		if (substr(opName, length(opName), 1) == "*") {
			prefixText = substr(opName, 1, length(opName) - 1);
			if (index(helpLine, ".fn.sh " prefixText) > 0) {
				opWord = substr(helpLine, index(helpLine, ".fn.sh ") + 7); sub(/[ \t].*$/, "", opWord);
				if (!(opWord in excludeList) || (opWord in nameList)) { matchedFlag = 1; };
			};
		} else {
			needleText = ".fn.sh " opName;
			needlePos = index(helpLine, needleText);
			if (needlePos > 0) {
				afterChar = substr(helpLine, needlePos + length(needleText), 1);
				if (afterChar == " " || afterChar == "") { matchedFlag = 1; };
			};
		};
		if (matchedFlag) { break; };
	};
	if (matchedFlag && !(helpLine in seenLine)) { print helpLine; seenLine[helpLine] = 1; };
}
