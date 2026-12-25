#!/usr/bin/env awk
## Takes one ANSWER line of the roots index check, `root=resolution|` pairs for the read set, then " W:" and the write set.
## Prints `OPEN <positions> W <positions>`: the positions, counted from 0, of the pairs that have no resolution on each side.
{ sub(/^ANSWER /, "") ; split($0, partList, " W:") ; for ( sideIdx = 1 ; sideIdx <= 2 ; sideIdx++ ) { pairCount = split(partList[sideIdx], pairList, "|") ; openOut = "" ; pairAt = 0 ; for ( pairIdx = 1 ; pairIdx < pairCount ; pairIdx++ ) { if ( pairList[pairIdx] ~ /=$/ ) openOut = openOut ( openOut == "" ? "" : " " ) pairAt ; pairAt++ ; } ; openList[sideIdx] = openOut ; } ; printf "OPEN %s W %s\n", openList[1], openList[2] ; }
