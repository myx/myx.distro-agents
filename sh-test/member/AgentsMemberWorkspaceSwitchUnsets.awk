## For the member workspace checks: how many of the switch function's lines unset the distro index variables.
index( $0, "AgentsToolsMemberWorkspace(){" ) == 1 { takeOn = 1 ; } takeOn && ( index( $0, "unset MDSC_OPTION MDSC_INMODE MDSC_SOURCE MDSC_CACHED MDSC_OUTPUT MDSC_MEMORY" ) || index( $0, "${!MDSC_ID*}" ) ) { lineCount++ ; } takeOn && /^}/ { exit ; } END { print lineCount + 0 ; }
