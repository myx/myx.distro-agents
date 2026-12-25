## Takes a Confluence storage body on stdin; gives the body trimmed, and on the last line how its version line goes: `keep` where the last section is no change log (or there is no section),
## `replace` where the body already ends in a bare version line (that line is cut off), `append` where the change log has none yet.
{ bodyText = bodyText $0 "\n" ; }
END {
	endAt = length(bodyText)
	while (endAt > 0 && substr(bodyText, endAt, 1) ~ /[ \t\n]/) endAt--
	trimmedText = substr(bodyText, 1, endAt)
	restText = bodyText ; headingText = ""
	while (match(restText, /<h2[^>]*>/)) {
		restText = substr(restText, RSTART + RLENGTH)
		headingText = restText
		sub(/<\/h2>.*$/, "", headingText)
	}
	if (headingText == "") { print trimmedText ; print "keep" ; exit ; }
	gsub(/<[^>]*>/, "", headingText)
	gsub(/^[ \t]+|[ \t]+$/, "", headingText)
	sub(/^[0-9]+[.)][ \t]*/, "", headingText)
	headingText = tolower(headingText)
	logEnds = 0
	nameCount = split("change log\trevision log\t\320\266\321\203\321\200\320\275\320\260\320\273 \320\277\321\200\320\260\320\262\320\276\320\272", nameList, "\t")
	for (atName = 1 ; atName <= nameCount ; atName++) { if (nameList[atName] == headingText) logEnds = 1 ; }
	if (logEnds != 1) { print trimmedText ; print "keep" ; exit ; }
	if (trimmedText ~ /<p[^>]*>v[0-9]+(\.[0-9]+)*<\/p>$/) {
		sub(/[ \t\n]*<p[^>]*>[^<]*<\/p>$/, "", trimmedText)
		print trimmedText ; print "replace"
	} else {
		print trimmedText ; print "append"
	}
}
