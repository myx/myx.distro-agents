#!/usr/bin/env awk

# Takes -F TAB, the environment AGENTS_TESTBED_ELIGIBLE (test ids, a line each) and rows whose first column is a test id. Gives the rows whose test id is one of them.
BEGIN { lineCount = split( ENVIRON["AGENTS_TESTBED_ELIGIBLE"], eligibleLines, "\n" ) ; for ( lineNo = 1 ; lineNo <= lineCount ; lineNo++ ) { if ( eligibleLines[lineNo] != "" ) { eligibleSet[eligibleLines[lineNo]] = 1 ; } ; } ; }
$1 in eligibleSet
