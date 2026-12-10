## For AgentsMemberWorkspaceCheck: how many of the switch function's lines name the tooling origin.
index( $0, "AgentsToolsWorkspaceSwitch(){" ) == 1 { takeOn = 1 ; } takeOn && /MDLT_ORIGIN/ { lineCount++ ; } takeOn && /^}/ { exit ; } END { print lineCount + 0 ; }
