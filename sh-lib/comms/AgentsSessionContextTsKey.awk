#!/usr/bin/env awk
## A Slack ts as a float-free ordering key: zero-padded seconds, then exactly six fractional digits, compared as a
## string and never with + 0, because awk converts through strtod, whose decimal point is locale-dependent.
## Returns "" for anything unparseable, the empty value of an unparsed `ts:` line included: "cannot be dated", never 0.
function tsKey(tsText,   dotAt, secText, fracText) {
	gsub(/^[ \t]+|[ \t\r]+$/, "", tsText)
	dotAt = index(tsText, ".")
	if (dotAt == 0) { secText = tsText ; fracText = "" ; }
	else { secText = substr(tsText, 1, dotAt - 1) ; fracText = substr(tsText, dotAt + 1) ; }
	if (secText !~ /^[0-9]+$/ || length(secText) > 16) return ""
	fracText = substr(fracText "000000", 1, 6)
	if (fracText !~ /^[0-9]+$/) return ""
	while (length(secText) < 16) secText = "0" secText
	return secText fracText
}
