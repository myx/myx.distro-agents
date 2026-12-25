#!/usr/bin/env awk
# Prints each full help entry (syntax lines plus body) whose op name is on the allow-list.
BEGIN {
	helpCount = split(ENVIRON["MDAT_MEMBER_HELP_NAMES"], helpArr, "\n");
	for (helpAt = 1; helpAt <= helpCount; helpAt++) { if (helpArr[helpAt] != "") nameList[helpArr[helpAt]] = 1; };
	helpCount = split(ENVIRON["MDAT_MEMBER_HELP_EXCLUDE"], helpArr, "\n");
	for (helpAt = 1; helpAt <= helpCount; helpAt++) { if (helpArr[helpAt] != "") excludeList[helpArr[helpAt]] = 1; };
}
## An entry is a run of syntax lines plus the text under them -- its text shows when any of those syntax lines shows.
/^## / { inBlock = 0; inHeaders = 0; inOptions = ($0 ~ /^##  Options:/); }
/^\t\t--/ && inOptions {
	helpTmp = $0;
	sub(/^\t\t/, "", helpTmp);
	split(helpTmp, helpParts, " ");
	opName = helpParts[1];
	if (!inHeaders) { entryCount++; inBlock = 0; };
	inHeaders = 1;
	lineShown = 0;
	for (helpName in nameList) {
		if (substr(helpName, length(helpName), 1) == "*") {
			helpPrefix = substr(helpName, 1, length(helpName) - 1);
			if (index(opName, helpPrefix) == 1 && (!(opName in excludeList) || (opName in nameList))) { lineShown = 1; break; };
		} else if (opName == helpName) { lineShown = 1; break; };
	};
	if (lineShown && (opName in printedNames) && printedNames[opName] != entryCount) { lineShown = 0; };
	if (lineShown) { printedNames[opName] = entryCount; inBlock = 1; print; };
	next;
}
{ inHeaders = 0; }
inBlock { print; }
