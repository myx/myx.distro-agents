#!/usr/bin/env awk

# Takes -v wantLine (`# arrived on: <source>`) and a Wait result. Gives the lines of that source's block, the lines the Wait printed one space in put back as they were.
# Exits 3 where one of them reads `# ready: <N>` with N above 0, else 0.
$0 == wantLine { openBlock = 1 ; skipHead = 1 ; next ; }
openBlock && skipHead && $0 == "# --- what that source holds now follows ---" { skipHead = 0 ; next ; }
openBlock && $0 == "# --- end ---" { exit ; }
openBlock && ! skipHead { reportLine = ( $0 ~ /^ (WAIT-|# --- |# arrived on: )/ ? substr( $0, 2 ) : $0 ) ; print reportLine ; if ( reportLine ~ /^# ready: [1-9]/ ) { readySeen = 1 ; } ; }
END { exit ( readySeen ? 3 : 0 ) ; }
