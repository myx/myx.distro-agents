## Takes the machine-wide grant rows `<member>:<workspace>:<kind>:<rule>` (AgentsToolsTeamGrantRows) on standard input, with -F:, and gives a row for each, TAB-separated: `<member> <workspace> <kind> <tool> <target>`.
## A rule `Tool(target)` is a tool and a target, a rule with no bracket a tool with no target (the target `-`). A rule that holds colons of its own is joined again.
NF >= 4 {
	ruleText = $4 ;
	for ( partAt = 5 ; partAt <= NF ; partAt++ ) { ruleText = ruleText ":" $partAt ; } ;
	bracketAt = index( ruleText, "(" ) ;
	if ( bracketAt > 1 && substr( ruleText, length( ruleText ) ) == ")" ) { printf "%s\t%s\t%s\t%s\t%s\n", $1, $2, $3, substr( ruleText, 1, bracketAt - 1 ), substr( ruleText, bracketAt + 1, length( ruleText ) - bracketAt - 1 ) ; }
	else { printf "%s\t%s\t%s\t%s\t-\n", $1, $2, $3, ruleText ; } ;
}
