## Takes the ids of the open asks, a blank line, then the ids of the asks that name one question ts, one id a line.
## Gives the first id of the second list that is also in the first.
NF == 0 { readTsIds = 1 ; next ; }
readTsIds == 0 { openAskIds[$0] = 1 ; next ; }
foundAsk == "" && ( $0 in openAskIds ) { foundAsk = $0 ; print ; }
