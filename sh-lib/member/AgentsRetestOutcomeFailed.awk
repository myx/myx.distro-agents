#!/usr/bin/env awk

# Takes the outcome lines of a retest, `<test> passed`, `<test> before <when>` or any other. Gives `, FAILED OR NOT RUN: <test> ...` naming the tests of the other lines, or nothing where there are none.
$0 !~ / passed$/ && $0 !~ / before / { outText = outText ( outText != "" ? " " : "" ) $1 ; }
END { if ( outText != "" ) { printf ", FAILED OR NOT RUN: %s", outText ; } ; }
