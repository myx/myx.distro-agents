## Takes a thread verdict output, TAB-separated. Gives the verdict's text, what follows ` -- ` on the first line, then the text of
## each CLARIFY line, joined by ` / `; nothing where there is none.
NR == 1 { restAt = index( $1, " -- " ) ; if ( restAt > 0 ) { textAll = substr( $1, restAt + 4 ) ; } next ; }
$1 == "CLARIFY" { textOne = $0 ; sub( /^CLARIFY\t[^\t]*\t[^\t]*\t/, "", textOne ) ; textAll = textAll ( textAll == "" ? "" : " / " ) textOne ; }
END { if ( textAll != "" ) { print textAll ; } ; }
