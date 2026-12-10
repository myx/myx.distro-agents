## A message body with one bare account id said as words.
## Takes: wantId, and the words in the environment as bareSaid (never -v, which reads backslashes), then the body.
## Gives: the body, with every free-standing wantId replaced. One inside a mention or a longer word stays.
BEGIN { saidAs = ENVIRON["bareSaid"] ; }
{
	outLine = ""
	lineLeft = $0
	while ( ( hitAt = index(lineLeft, wantId) ) > 0 ) {
		beforeText = substr(lineLeft, 1, hitAt - 1)
		afterText = substr(lineLeft, hitAt + length(wantId))
		prevChar = ( hitAt > 1 ? substr(lineLeft, hitAt - 1, 1) : "" )
		nextChar = substr(afterText, 1, 1)
		if ( prevChar ~ /[@<A-Z0-9]/ || nextChar ~ /[A-Z0-9>]/ ) { outLine = outLine beforeText wantId ; lineLeft = afterText ; continue ; }
		outLine = outLine beforeText saidAs
		lineLeft = afterText
	}
	print outLine lineLeft
}
