# Takes the rows AgentsToolsPendingPathsRecordRows gives for the pending-reply records (`record`, `holder` and `answer` rows, TAB-separated) and the assignments stateWanted (`closed`: the questions no longer open, else the open ones), scopeWanted,
# contactWanted and productWanted (a filter each, empty for none), and in the environment agentsListProductRows, the rows `--product-map` gives for products (what projects a product has, field 7), read only for productWanted.
# Gives each question that meets every filter as lines of `<asked at> <id> <order> <row>`, TAB-separated, for `sort -t TAB -k1,1r -k2,2 -k3,3n`, and at its end the store row under the key `~`, which sorts first. The rows of a question:
# `ask <id> <status> <kind> <scope> <of> <owner> <address-to> <asked at>`; `holder <id> <contact id>` for each holder; `answer <id> <who> <verdict> <at>` for each person who answered, then the answer
# that closed it (`answered-by`, `verdict`, `answered-at` or else `resolved-at`) unless the same one answered already; `quorum <id> <open|closed|withdrawn> <holders> <answers>`. An absent value reads `-`. A question is
# of a product where its scope is the product or one of its projects, and of a contact where that is what it is about (`request-of`), a holder, or one that answered.
function dashOf( textValue ) {
	return ( textValue == "" ? "-" : textValue ) ;
}
function flushAsk(   isOpen, stateWord, holderAt, answerAt, answerWho, hitContact, orderAt, askKey ) {
	if ( askId == "" ) { return ; } ;
	isOpen = ( askStatus == "reply-pending" ) ;
	if ( ( stateWanted == "closed" ) == isOpen ) { resetAsk() ; return ; } ;
	if ( scopeWanted != "" && askScope != scopeWanted ) { resetAsk() ; return ; } ;
	if ( productWanted != "" && askScope != productWanted && ( askScope == "" || index( projectList, " " askScope " " ) == 0 ) ) { resetAsk() ; return ; } ;
	for ( holderAt = 1 ; holderAt <= holderCount ; holderAt++ ) { if ( holderList[ holderAt ] == contactWanted ) { hitContact = 1 ; } ; } ;
	if ( askAnsweredBy != "" || askVerdict != "" ) {
		answerWho = dashOf( askAnsweredBy ) ;
		for ( answerAt = 1 ; answerAt <= answerCount ; answerAt++ ) { if ( whoList[ answerAt ] == answerWho ) { answerWho = "" ; } ; } ;
		if ( answerWho != "" ) { answerCount++ ; whoList[ answerCount ] = answerWho ; verdictList[ answerCount ] = dashOf( askVerdict ) ; atList[ answerCount ] = dashOf( askAnsweredAt != "" ? askAnsweredAt : askResolvedAt ) ; } ;
	} ;
	for ( answerAt = 1 ; answerAt <= answerCount ; answerAt++ ) { if ( whoList[ answerAt ] == contactWanted ) { hitContact = 1 ; } ; } ;
	if ( contactWanted != "" && askOf != contactWanted && ! hitContact ) { resetAsk() ; return ; } ;
	stateWord = "closed" ;
	if ( isOpen ) { stateWord = "open" ; }
	else if ( askStatus == "withdrawn" ) { stateWord = "withdrawn" ; } ;
	askKey = dashOf( askAt ) OFS askId OFS ;
	orderAt = 1 ;
	print askKey orderAt, "ask", askId, dashOf( askStatus ), dashOf( askKind ), dashOf( askScope ), dashOf( askOf ), dashOf( askOwner ), dashOf( askTo ), dashOf( askAt ) ;
	for ( holderAt = 1 ; holderAt <= holderCount ; holderAt++ ) { orderAt++ ; print askKey orderAt, "holder", askId, holderList[ holderAt ] ; } ;
	for ( answerAt = 1 ; answerAt <= answerCount ; answerAt++ ) { orderAt++ ; print askKey orderAt, "answer", askId, whoList[ answerAt ], verdictList[ answerAt ], atList[ answerAt ] ; } ;
	orderAt++ ;
	print askKey orderAt, "quorum", askId, dashOf( stateWord ), holderCount + 0, answerCount + 0 ;
	askTotal++ ;
	resetAsk() ;
}
function resetAsk() {
	askId = "" ; askStatus = "" ; askKind = "" ; askScope = "" ; askOf = "" ; askOwner = "" ; askTo = "" ; askAt = "" ; askVerdict = "" ; askAnsweredBy = "" ; askAnsweredAt = "" ; askResolvedAt = "" ;
	holderCount = 0 ; answerCount = 0 ;
}
BEGIN {
	OFS = "\t" ; FS = "\t" ;
	rowTotal = split( ENVIRON[ "agentsListProductRows" ], rowList, "\n" ) ;
	for ( rowAt = 1 ; rowAt <= rowTotal ; rowAt++ ) {
		split( rowList[ rowAt ], rowField, "\t" ) ;
		if ( rowField[ 1 ] == "product" && rowField[ 2 ] == productWanted ) { projectList = " " rowField[ 7 ] " " ; gsub( ",", " ", projectList ) ; } ;
	}
	resetAsk() ;
}
$1 == "record" { flushAsk() ; askId = $2 ; askStatus = $3 ; askKind = $4 ; askScope = $5 ; askOf = $6 ; askOwner = $7 ; askTo = $8 ; askAt = $9 ; askVerdict = $10 ; askAnsweredBy = $11 ; askAnsweredAt = $12 ; askResolvedAt = $13 ; next ; }
$1 == "holder" { holderList[ ++holderCount ] = $3 ; next ; }
$1 == "answer" { answerCount++ ; whoList[ answerCount ] = $3 ; verdictList[ answerCount ] = dashOf( $4 ) ; atList[ answerCount ] = dashOf( $5 ) ; next ; }
END {
	flushAsk() ;
	print "~", "", 0, "store", "pending", "present", askTotal + 0, ( stateWanted == "closed" ? "closed" : "open" ) ;
}
