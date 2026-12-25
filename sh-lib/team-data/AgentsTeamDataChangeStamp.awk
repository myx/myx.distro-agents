## Takes a document; gives the greatest value of its header's change-stamp keys, an empty line where it has none.
NR == 1 && $0 == "---" { inFront = 1 ; next ; }
inFront && $0 == "---" { exit ; }
inFront && /^(updated|updated-at|last-updated|last-change|changed-at|resolved-at):/ { stampValue = $0 ; sub( /^[^:]*:[ ]*/, "", stampValue ) ; if ( stampValue > bestStamp ) { bestStamp = stampValue ; } ; }
END { print bestStamp ; }
