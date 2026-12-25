## Takes frontmatter text, with -v wantName; gives the first value of that header, trimmed, its inner whitespace each run made one `_` (a registry column carries no separator), or nothing.
{
	lineText = $0
	colonPos = index(lineText, ":")
	if (colonPos < 2) next
	keyName = substr(lineText, 1, colonPos - 1)
	if (keyName != wantName) next
	valueText = substr(lineText, colonPos + 1)
	gsub(/^[ \t]+|[ \t]+$/, "", valueText)
	gsub(/[ \t]+/, "_", valueText)
	if (valueText != "") { print valueText ; exit ; }
}
