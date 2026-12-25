## Takes with awk -F TAB the token roll-up rows (`<item> TAB in TAB cache-read TAB cache-write TAB out TAB sub-sessions`), with -v keyListText (the `<state>/<item>` keys, spaced, in the order to show) and -v shownCap;
## gives a line for each key up to the cap, `<key> -- tokens: in=.. cache-read=.. cache-write=.. out=..` and ` (incl. n sub-session[s])` only above zero, then `(+n more)` or `(none)`.
BEGIN { keyTotal = split(keyListText, keyList, " ") ; }
NF >= 6 { rowOf[$1] = $0 ; }
END {
	shownCount = 0
	for (keyAt = 1 ; keyAt <= keyTotal ; keyAt++) {
		keyName = keyList[keyAt] ; bareName = keyName ; sub(/^.*\//, "", bareName) ; sub(/\.md$/, "", bareName)
		shownCount++
		if (shownCount > shownCap) continue
		rowLine = keyName
		if (bareName in rowOf) {
			split(rowOf[bareName], fieldList, "\t")
			rowLine = rowLine " -- tokens: in=" fieldList[2] " cache-read=" fieldList[3] " cache-write=" fieldList[4] " out=" fieldList[5]
			if (fieldList[6] + 0 > 0) rowLine = rowLine " (incl. " fieldList[6] " sub-session" (fieldList[6] + 0 == 1 ? "" : "s") ")"
		}
		print rowLine
	}
	if (shownCount > shownCap) print "(+" (shownCount - shownCap) " more)"
	if (shownCount == 0) print "(none)"
}
