## Takes a prompt's body; gives how many lines stand inside its ``` fences.
$0 == "```" { inDiff = ! inDiff ; next ; }
inDiff { lineCount++ ; }
END { print lineCount + 0 ; }
