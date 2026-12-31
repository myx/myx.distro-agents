## AgentsRigPortalPlanRead.awk -- one planning document of the team as the frame `plan-text` of the rig portal: {name, text}, without the fields at its head and the blank lines after them.
## Use as `LC_ALL=C awk -f AgentsRigJsonEmit.awk -f AgentsRigPortalPlanRead.awk`, with PLAN_NAME in the environment.
BEGIN { printf "{\"command\":\"plan-text\",\"arguments\":{\"name\":\"" ; emitText( ENVIRON["PLAN_NAME"] ) ; printf "\",\"text\":\"" ; }
NR == 1 && $0 == "---" { inHead = 1 ; next ; }
inHead { if ( $0 == "---" ) { inHead = 0 ; } next ; }
! lineCount && $0 == "" { next ; }
{ if ( lineCount++ ) { printf "\\n" ; } emitText( $0 ) ; }
END { print "\"}}" ; }
