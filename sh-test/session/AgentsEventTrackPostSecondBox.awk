## For AgentsEventTrackPostCheck: lines 2 to 4 of the second box, `|` after each.
/^BOX / { boxNo++ ; } boxNo == 2 && ++lineNo >= 2 && lineNo <= 4 { printf "%s|", $0 ; }
