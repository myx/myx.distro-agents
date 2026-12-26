## AgentsRigPortalPerson.awk -- six lines, the account, name, email, tier, credential and keywords (`a, b`) of a person, as the one JSON object a sign-in program of the rig portal answers.
## Use as `LC_ALL=C awk -f AgentsRigJsonEmit.awk -f AgentsRigPortalPerson.awk`.
BEGIN { split( "account name email tier credential", personFields, " " ) ; }
NR <= 5 { printf "%s\"%s\":\"", ( NR == 1 ? "{" : "," ), personFields[NR] ; emitText( $0 ) ; printf "\"" ; }
NR == 6 {
	keywordCount = split( $0, keywordList, ", *" )
	printf ",\"keywords\":["
	for ( keywordAt = 1 ; keywordAt <= keywordCount ; keywordAt++ ) { printf "%s\"", ( keywordAt == 1 ? "" : "," ) ; emitText( keywordList[keywordAt] ) ; printf "\"" ; }
	printf "]"
}
END { print "}" ; }
