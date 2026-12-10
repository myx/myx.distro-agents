## Which texts one operation's entry of a help manual holds. Takes the manual, with `-v wantEntry=<operation>`, `-v wantFirst=<text>` and
## `-v wantSecond=<text>` (may be empty). Prints `1` or `0` for the first text, and the same for the second where one is given.
/^\t\t--/ { split( $0, headWords, " " ) ; inEntry = ( headWords[1] == wantEntry ) ; }
inEntry && index( $0, wantFirst ) { hasFirst = 1 ; }
inEntry && wantSecond != "" && index( $0, wantSecond ) { hasSecond = 1 ; }
END { print hasFirst + 0 ( wantSecond == "" ? "" : hasSecond + 0 ) ; }
