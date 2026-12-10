## The words a message's text names with an at-sign, for the send's mention map.
## Takes: the message text. Gives: each such word once, one per line, in the order first named.
{
	lineRest = $0
	while ( ( atAt = index(lineRest, "@") ) > 0 ) {
		lineRest = substr(lineRest, atAt + 1)
		mentionWord = lineRest
		sub(/[[:space:]].*$/, "", mentionWord)
		if ( mentionWord ~ /^[A-Za-z0-9._-]+$/ && mentionWord !~ /^[-.]/ && !( mentionWord in mentionSeen ) ) {
			mentionSeen[mentionWord] = 1
			print mentionWord
		}
		lineRest = substr(lineRest, length(mentionWord) + 1)
	}
}
