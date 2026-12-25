#!/usr/bin/env awk
# Prints every backtick-quoted op name under a "## Tooling operations" heading.
/^## Tooling operations/ { inBlock=1; next; }
inBlock && /^## / { inBlock=0; }
inBlock && /^- `--/ {
	## Every backtick-quoted op on the bullet is read, not just the first.
	opText=$0;
	while (match(opText, /`--[^`]*`/)) {
		opToken = substr(opText, RSTART + 1, RLENGTH - 2);
		## Trim any argument spec inside the backticks (e.g. --member-help <team-member>) -- the op name is the first whitespace-delimited word.
		sub(/[ \t].*$/, "", opToken);
		if (opToken != "") { print opToken; };
		opText = substr(opText, RSTART + RLENGTH);
	}
}
