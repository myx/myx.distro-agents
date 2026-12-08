#!/usr/bin/env awk
## A Slack ts as a float-free ordering key: zero-padded seconds, then exactly six fractional digits, compared as a
## string and never with + 0, because awk converts through strtod, whose decimal point is locale-dependent.
## Returns "" for anything unparseable, the empty value of an unparsed `ts:` line included: "cannot be dated", never 0.
function tskey(v,   d, sec, frac) {
	gsub(/^[ \t]+|[ \t\r]+$/, "", v)
	d = index(v, ".")
	if (d == 0) { sec = v ; frac = "" ; }
	else { sec = substr(v, 1, d - 1) ; frac = substr(v, d + 1) ; }
	if (sec !~ /^[0-9]+$/ || length(sec) > 16) return ""
	frac = substr(frac "000000", 1, 6)
	if (frac !~ /^[0-9]+$/) return ""
	while (length(sec) < 16) sec = "0" sec
	return sec frac
}
