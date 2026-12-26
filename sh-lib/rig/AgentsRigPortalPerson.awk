## AgentsRigPortalPerson.awk -- five lines, the account, name, email, tier and credential of a person, as the one JSON object a sign-in program of the rig portal answers.
## Use as `LC_ALL=C awk -f AgentsRigJsonEmit.awk -f AgentsRigPortalPerson.awk`.
BEGIN { split( "account name email tier credential", personFields, " " ) ; }
{ printf "%s\"%s\":\"", ( NR == 1 ? "{" : "," ), personFields[NR] ; emitText( $0 ) ; printf "\"" ; }
END { print "}" ; }
