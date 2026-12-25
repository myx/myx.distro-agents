#!/usr/bin/env awk

# Takes -F TAB, the environment AGENTS_TESTBED_PASSED (`<test id> <when or ->` a line each) and rows `<test id><TAB><registered-at>`. Gives `<registered-at><TAB><test id>` for each row whose test has no pass.
BEGIN { lineCount = split( ENVIRON["AGENTS_TESTBED_PASSED"], passedLines, "\n" ) ; for ( lineNo = 1 ; lineNo <= lineCount ; lineNo++ ) { split( passedLines[lineNo], wordList, " " ) ; if ( wordList[1] != "" && wordList[2] != "" && wordList[2] != "-" ) { passedOn[wordList[1]] = 1 ; } ; } ; }
$1 != "" && ! ( $1 in passedOn ) { print $2 "\t" $1 ; }
