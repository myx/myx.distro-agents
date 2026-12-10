#!/usr/bin/env awk
# Prints one "channel:ts" pair per matched board file that names a Slack thread.
function stripKey(headerText) {
	sub(/^[^:]*:[ \t]*/, "", headerText)
	gsub(/^[ \t]+|[ \t]+$/, "", headerText)
	gsub(/^"|"$/, "", headerText)
	return headerText
}
function flushValue(   partCount, valueParts) {
	partCount = split(threadValue, valueParts, ":")
	if (partCount == 3 && valueParts[1] == "slack" && valueParts[2] != "" && valueParts[3] != "") { print valueParts[2] ":" valueParts[3]; }
	threadValue = ""
}
FNR == 1 { flushValue(); }
/^communication-channel-id:/ { threadValue = stripKey($0); next; }
END { flushValue(); }
