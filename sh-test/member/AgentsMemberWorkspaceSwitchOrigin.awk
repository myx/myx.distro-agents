## For the member workspace checks: how many of the switch function's lines unset the tooling origin, or set it to anything but the saved value.
index( $0, "AgentsToolsMemberWorkspace(){" ) == 1 { takeOn = 1 ; } takeOn && /(unset[^;]*MDLT_ORIGIN|MDLT_ORIGIN=)/ && ! index( $0, "MDLT_ORIGIN=\"$switchOrigin\"" ) { lineCount++ ; } takeOn && /^}/ { exit ; } END { print lineCount + 0 ; }
