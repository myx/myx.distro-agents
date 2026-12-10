#!/usr/bin/env awk
## Takes `<board state> <count>` lines; prints each with the state's words, capitalised and joined by `_`, as its label.
{
	stateWords = split($1, stateWord, "-") ; stateLabel = "" ;
	for (stateAt = 1 ; stateAt <= stateWords ; stateAt++) stateLabel = stateLabel ( stateAt > 1 ? "_" : "" ) toupper(substr(stateWord[stateAt], 1, 1)) substr(stateWord[stateAt], 2) ;
	print $1, $2, stateLabel ;
}
