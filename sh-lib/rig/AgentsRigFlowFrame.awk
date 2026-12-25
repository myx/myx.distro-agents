## AgentsRigFlowFrame.awk -- one entry of a flow lane on standard input, its kind on the first line and its body after it, as a `flowMessage` frame on one line. Needs -v flowNumber=<n>.
## Use as `LC_ALL=C awk -v flowNumber=<n> -f AgentsRigJsonEmit.awk -f AgentsRigFlowFrame.awk`.
NR == 1 { printf "{\"frameOp\":\"flowMessage\",\"sequenceNumber\":%s,\"messageKind\":\"", flowNumber ; emitText( $0 ) ; printf "\",\"messageBody\":\"" ; next ; }
NR > 2 { printf "\\n" ; }
{ emitText( $0 ) ; }
END { if ( NR > 0 ) printf "\"}\n" ; else exit 1 ; }
