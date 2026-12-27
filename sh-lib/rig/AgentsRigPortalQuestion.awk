## AgentsRigPortalQuestion.awk -- the words a question in plain words is looked up by, one a line in the order asked, in lower case. Nothing for a text that is no question, or that holds only common words.
## A question ends with a question mark or starts with a question word, in English or Russian. Takes the text on stdin, one line. Use as `LC_ALL=C awk -f AgentsRigPortalQuestion.awk`.
BEGIN {
	## awk changes the case of ASCII alone, so a Russian word that may open a question stands in both cases
	askList = "how what when where which who whom whose why как что где когда кто кого кому чей чья почему зачем какой какая какое какие сколько куда откуда Как Что Где Когда Кто Кого Кому Чей Чья Почему Зачем Какой Какая Какое Какие Сколько Куда Откуда"
	askCount = split( askList, askWords, " " )
	for ( wordIndex = 1 ; wordIndex <= askCount ; wordIndex++ ) { openWords[askWords[wordIndex]] = 1 ; seenWords[askWords[wordIndex]] = 1 ; }
	commonList = "a an the is are was were be been am do does did can could should would will shall may might must has have had i we you he she it they me us him them my our your his her its their this that these those there here of in on at to for from by with about into and or not no if as so than then и или а но не ни в во на по с со к ко у о об от до из за для при ли же бы это этот эта эти то мы я ты вы он она оно они мне нам вам его её их можно нужно надо есть быть"
	commonCount = split( commonList, commonWords, " " )
	for ( wordIndex = 1 ; wordIndex <= commonCount ; wordIndex++ ) { seenWords[commonWords[wordIndex]] = 1 ; }
}
{
	isQuestion = /\?[[:space:]]*$/
	gsub( /[[:punct:][:space:]]+/, " " )
	wordCount = split( tolower( $0 ), textWords, " " )
	if ( ! isQuestion && ! ( textWords[1] in openWords ) ) { next ; }
	for ( wordIndex = 1 ; wordIndex <= wordCount ; wordIndex++ ) {
		if ( length( textWords[wordIndex] ) > 1 && ! ( textWords[wordIndex] in seenWords ) ) { seenWords[textWords[wordIndex]] = 1 ; print textWords[wordIndex] ; }
	}
}
