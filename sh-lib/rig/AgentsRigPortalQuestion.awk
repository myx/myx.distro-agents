## AgentsRigPortalQuestion.awk -- the words a question in plain words is looked up by, one a line in the order asked, in lower case. Nothing for a text that is no question, or that holds only common words.
## A question ends with a question mark or starts with a question word, in English, Russian, German or Italian. Takes the text on stdin, one line. Use as `LC_ALL=C awk -f AgentsRigPortalQuestion.awk`.
BEGIN {
	## awk changes the case of ASCII alone, so a word that begins with another letter and may open a question stands in both cases
	askLists["any"] = "how what when where which who whom whose why как что где когда кто кого кому чей чья почему зачем какой какая какое какие сколько куда откуда Как Что Где Когда Кто Кого Кому Чей Чья Почему Зачем Какой Какая Какое Какие Сколько Куда Откуда was come"
	askLists["de"] = "wie wann wo wer wen wem wessen warum wieso weshalb welche welcher welches welchen welchem wohin woher"
	askLists["it"] = "cosa cos quando dove dov chi perché perche quale quali qual quanto quanta quanti quante che"
	commonLists["any"] = "a an the is are was were be been am do does did can could should would will shall may might must has have had i we you he she it they me us him them my our your his her its their this that these those there here of in on at to for from by with about into and or not no if as so than then и или а но не ни в во на по с со к ко у о об от до из за для при ли же бы это этот эта эти то мы я ты вы он она оно они мне нам вам его её их можно нужно надо есть быть"
	commonLists["de"] = "der das den dem des ein eine einen einem einer eines ist sind waren wird werden wurde wurden kann können könnte könnten soll sollen sollte muss müssen müsste darf dürfen haben hatte hatten ich er sie wir ihr mich mir dich dir uns euch ihm ihn ihnen mein meine dein deine sein seine unser unsere dieser diese dieses diesen diesem hier da dort im auf aus bei beim mit nach von vom zu zum zur über Über unter für durch um ohne und oder nicht kein keine wenn ob als dann auch nur noch"
	commonLists["it"] = "il lo la gli le un uno una è È ed sono era erano sia stato stata può possono deve devono hanno ho tu lui lei noi voi loro mi ti si mio mia tuo tua suo sua nostro nostra questo questa questi queste quello quella quelli quelle qui qua di da tra fra del dello della dei degli delle dell al allo alla agli alle dal dalla dalle dall nel nella nei nelle nell sul sulla sui sulle sull se ma più anche"
	## words that name something in another language: common only beside a surer word of their own
	doubtLists["de"] = "die war hat man bin du es"
	doubtLists["it"] = "ci ai all ha vi su per non solo io con quest quell"
	for ( langName in commonLists ) {
		wordCount = split( askLists[langName], listWords, " " )
		for ( wordIndex = 1 ; wordIndex <= wordCount ; wordIndex++ ) { openWords[listWords[wordIndex]] = 1 ; }
		wordCount = split( askLists[langName] " " commonLists[langName], listWords, " " )
		for ( wordIndex = 1 ; wordIndex <= wordCount ; wordIndex++ ) { seenWords[listWords[wordIndex]] = 1 ; sureWords[listWords[wordIndex]] = langName ; }
		wordCount = split( doubtLists[langName], listWords, " " )
		for ( wordIndex = 1 ; wordIndex <= wordCount ; wordIndex++ ) { doubtWords[listWords[wordIndex]] = langName ; }
	}
}
{
	isQuestion = /\?[[:space:]]*$/
	gsub( /’/, " " )
	gsub( /[[:punct:][:space:]]+/, " " )
	wordCount = split( tolower( $0 ), textWords, " " )
	if ( ! isQuestion && ! ( textWords[1] in openWords ) ) { next ; }
	for ( wordIndex = 1 ; wordIndex <= wordCount ; wordIndex++ ) { if ( textWords[wordIndex] in sureWords ) { textLangs[sureWords[textWords[wordIndex]]] = 1 ; } }
	for ( wordIndex = 1 ; wordIndex <= wordCount ; wordIndex++ ) {
		if ( ( textWords[wordIndex] in doubtWords ) && ( doubtWords[textWords[wordIndex]] in textLangs ) ) { continue ; }
		if ( length( textWords[wordIndex] ) > 1 && ! ( textWords[wordIndex] in seenWords ) ) { seenWords[textWords[wordIndex]] = 1 ; print textWords[wordIndex] ; }
	}
}
