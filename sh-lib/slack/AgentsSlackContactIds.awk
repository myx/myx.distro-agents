## The Slack account ids a contact record holds, for an addressee named by contact id.
## Takes: the record. Gives: each account id of its slack-id line once, one per line, no final newline.
/^slack-id: / {
	wordCount = split(substr($0, 11), idWords, /[, ]/)
	for ( wordAt = 1 ; wordAt <= wordCount ; wordAt++ ) {
		idWord = idWords[wordAt]
		if ( sub(/^[^:]*:/, "", idWord) && idWord ~ /^U[A-Z0-9]+$/ && length(idWord) >= 9 && ! ( idWord in idSeen ) ) {
			idSeen[idWord] = 1
			printf "%s%s", idGap, idWord
			idGap = "\n"
		}
	}
}
