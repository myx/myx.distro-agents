## Takes the query lines of AgentsToolsKnowledgeRun; gives its keyword terms joined by one space, as the index's text.
## Exits 1 where a line is not a keyword term, since the index answers a keyword query alone.
/^kw / { sub( /^kw /, "" ) ; printf "%s%s", ( doneCount++ ? " " : "" ), $0 ; next ; }
{ otherLine = 1 ; }
END { if ( otherLine ) { exit 1 ; } ; }
