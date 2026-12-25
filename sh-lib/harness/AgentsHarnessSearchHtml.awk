# AgentsHarnessSearchHtml.awk -- the result page of html.duckduckgo.com/html/ in, one TAB-separated row a result out: url, title, snippet.
# The url is the link the result points to (the uddg parameter of DuckDuckGo's redirect, percent-decoded); the title and the snippet lose their markup
# and their entities. A page with no result__a link prints nothing. Run with LC_ALL=C.

function hexValue(hexChar) {
	return index("0123456789abcdef", tolower(hexChar)) - 1
}

function percentDecode(inputText,    outText, matchAt, hexPair) {
	outText = ""
	while ( ( matchAt = index(inputText, "%") ) > 0 ) {
		hexPair = substr(inputText, matchAt + 1, 2)
		if ( hexPair ~ /^[0-9A-Fa-f][0-9A-Fa-f]$/ ) {
			outText = outText substr(inputText, 1, matchAt - 1) sprintf("%c", hexValue(substr(hexPair, 1, 1)) * 16 + hexValue(substr(hexPair, 2, 1)))
			inputText = substr(inputText, matchAt + 3)
		} else {
			outText = outText substr(inputText, 1, matchAt)
			inputText = substr(inputText, matchAt + 1)
		}
	}
	return outText inputText
}

function entityDecode(inputText) {
	gsub(/&lt;/, "<", inputText)
	gsub(/&gt;/, ">", inputText)
	gsub(/&quot;/, "\"", inputText)
	gsub(/&#x27;|&#39;/, "'", inputText)
	gsub(/&nbsp;/, " ", inputText)
	gsub(/&amp;/, "\\&", inputText)
	return inputText
}

function cleanText(inputText) {
	gsub(/<[^>]*>/, "", inputText)
	inputText = entityDecode(inputText)
	gsub(/[ \t\r\n]+/, " ", inputText)
	sub(/^ /, "", inputText)
	sub(/ $/, "", inputText)
	return inputText
}

function attributeValue(tagText, attrName,    attrStart, restText, quoteChar) {
	attrStart = index(tagText, " " attrName "=")
	if ( attrStart == 0 ) return ""
	restText = substr(tagText, attrStart + length(attrName) + 2)
	quoteChar = substr(restText, 1, 1)
	if ( quoteChar != "\"" && quoteChar != "'" ) return ""
	restText = substr(restText, 2)
	return substr(restText, 1, index(restText, quoteChar) - 1)
}

function targetUrl(hrefText,    matchAt, cutAt) {
	hrefText = entityDecode(hrefText)
	matchAt = index(hrefText, "uddg=")
	if ( matchAt > 0 ) {
		hrefText = substr(hrefText, matchAt + 5)
		cutAt = index(hrefText, "&")
		if ( cutAt > 0 ) hrefText = substr(hrefText, 1, cutAt - 1)
		return percentDecode(hrefText)
	}
	if ( substr(hrefText, 1, 2) == "//" ) return "https:" hrefText
	return hrefText
}

{ pageBody = pageBody $0 "\n" ; }

END {
	restText = pageBody
	while ( ( matchAt = index(restText, "class=\"result__a\"") ) > 0 ) {
		tagStart = 0
		for ( charIndex = matchAt ; charIndex > 0 ; charIndex-- ) if ( substr(restText, charIndex, 2) == "<a" ) { tagStart = charIndex ; break ; }
		tagEnd = matchAt + index(substr(restText, matchAt), ">") - 1
		tagText = substr(restText, tagStart, tagEnd - tagStart + 1)
		closeAt = index(substr(restText, tagEnd + 1), "</a>")
		titleText = (closeAt > 0) ? substr(restText, tagEnd + 1, closeAt - 1) : ""
		restText = substr(restText, tagEnd + 1 + (closeAt > 0 ? closeAt : 0))
		nextAt = index(restText, "class=\"result__a\"")
		resultSegment = (nextAt > 0) ? substr(restText, 1, nextAt) : restText
		snippetText = ""
		snippetAt = index(resultSegment, "class=\"result__snippet\"")
		if ( snippetAt > 0 ) {
			snippetOpen = snippetAt + index(substr(resultSegment, snippetAt), ">")
			snippetClose = index(substr(resultSegment, snippetOpen), "</a>")
			if ( snippetClose > 0 ) snippetText = substr(resultSegment, snippetOpen, snippetClose - 1)
		}
		print targetUrl(attributeValue(tagText, "href")) "\t" cleanText(titleText) "\t" cleanText(snippetText)
	}
}
