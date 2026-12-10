## Takes a call's result; gives the line that follows its REFUSAL-ID line.
seenId { print ; exit ; }
/^REFUSAL-ID: / { seenId = 1 ; }
