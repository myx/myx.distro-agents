## For AgentsHarnessWaitCheck: the first tool result of a request body.
## Takes: the request body without its reply date part. Gives: that result's content, still JSON-escaped,
## or "no-tool-result-in-this-request".
foundResult == 0 {
	roleAt = index($0, "\"role\":\"tool\"")
	if ( roleAt > 0 ) {
		bodyText = substr($0, roleAt)
		contentAt = index(bodyText, "\"content\":\"")
		if ( contentAt > 0 ) {
			bodyText = substr(bodyText, contentAt + 11)
			endAt = index(bodyText, "\"}")
			if ( endAt > 0 ) { bodyText = substr(bodyText, 1, endAt - 1) ; }
			resultText = bodyText
			foundResult = 1
		}
	}
}
END {
	if ( foundResult == 0 ) { resultText = "no-tool-result-in-this-request" ; }
	print resultText
}
