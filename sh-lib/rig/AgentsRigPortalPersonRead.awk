## AgentsRigPortalPersonRead.awk -- eight lines, the id, name, organisation, role, language, email, tier and scopes of a contact, as the frame `person-read` of the rig portal. PERSON_MAY and PERSON_ASKS in the environment are `true` or `false`.
## Use as `LC_ALL=C awk -f AgentsRigJsonEmit.awk -f AgentsRigPortalPersonRead.awk`.
BEGIN { split( "id name organisation position language email tier scopes", personFields, " " ) ; printf "{\"command\":\"person-read\",\"arguments\":{" ; }
{ printf "\"%s\":\"", personFields[NR] ; emitText( $0 ) ; printf "\"," ; }
END { printf "\"mayChange\":%s,\"asksOthers\":%s}}\n", ENVIRON["PERSON_MAY"], ENVIRON["PERSON_ASKS"] ; }
