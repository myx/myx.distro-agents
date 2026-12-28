## AgentsRigPortalPerson.awk -- five lines, the account, name, email, credential and keywords (`a, b`) of a person, then the rows of `--access-read` for them, as the one JSON object a sign-in program of the rig portal answers.
## `tier` is the one held for the team, `tiers` has every other scope with its tier, and `roles` each role by keyword, as `role:<id>`, with its title. No other row counts but `hides`:
## `hidden` has the features of everyone that are not open: under an empty name those of the whole rig, under `product` those of the role of any product, and under `role:<id>` those of that role. A name with none is left out.
## Use as `LC_ALL=C awk -f AgentsRigJsonEmit.awk -f AgentsRigPortalPerson.awk`.
BEGIN { FS = "\t" ; split( "account name email credential", personFields, " " ) ; personTier = "tier-moot" ; }
NR <= 4 { printf "%s\"%s\":\"", ( NR == 1 ? "{" : "," ), personFields[NR] ; emitText( $0 ) ; printf "\"" ; next ; }
NR == 5 {
	keywordCount = split( $0, keywordList, ", *" )
	printf ",\"keywords\":["
	for ( keywordAt = 1 ; keywordAt <= keywordCount ; keywordAt++ ) { printf "%s\"", ( keywordAt == 1 ? "" : "," ) ; emitText( keywordList[keywordAt] ) ; printf "\"" ; }
	printf "]" ; next
}
$1 == "tier" && $2 == "team" { if ( $3 != "-" ) { personTier = $3 ; } next ; }
$1 == "tier" { tierNames[++tierCount] = $2 ; tierValues[tierCount] = $3 ; }
$1 == "role" { roleNames[++roleCount] = $2 ; roleTitles[roleCount] = $3 ; }
## an id holds nothing that JSON escapes
$1 == "hides" { if ( ! ( $2 in hiddenLists ) ) { hidingRoles[++hidingCount] = $2 ; } hiddenLists[$2] = hiddenLists[$2] ( hiddenLists[$2] == "" ? "" : "," ) "\"" $3 "\"" ; }
END {
	printf ",\"tier\":\"%s\",\"tiers\":{", personTier
	for ( tierAt = 1 ; tierAt <= tierCount ; tierAt++ ) { printf "%s\"", ( tierAt == 1 ? "" : "," ) ; emitText( tierNames[tierAt] ) ; printf "\":\"%s\"", tierValues[tierAt] ; }
	printf "},\"roles\":{"
	for ( roleAt = 1 ; roleAt <= roleCount ; roleAt++ ) { printf "%s\"role:", ( roleAt == 1 ? "" : "," ) ; emitText( roleNames[roleAt] ) ; printf "\":\"" ; emitText( roleTitles[roleAt] ) ; printf "\"" ; }
	printf "},\"hidden\":{"
	for ( roleAt = 1 ; roleAt <= hidingCount ; roleAt++ ) { printf "%s\"", ( roleAt == 1 ? "" : "," ) ; emitText( hidingRoles[roleAt] == "-" ? "" : hidingRoles[roleAt] ) ; printf "\":[%s]", hiddenLists[hidingRoles[roleAt]] ; }
	print "}}"
}
