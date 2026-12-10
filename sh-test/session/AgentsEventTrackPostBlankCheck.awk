## For AgentsEventTrackPostCheck: empty lines and misplaced lines of a plain-text post.
## Gives: <empty lines>:<headers not after an empty line, or other lines after one>.
{ headerLine = ( $0 ~ /^(👤 |🧵 session |⚙️ system)/ ) ; } NR == 1 && ! headerLine { badCount++ ; } NR > 1 && headerLine != ( previousLine == "" ) { badCount++ ; } $0 == "" { blankCount++ ; } { previousLine = $0 ; } END { print blankCount + 0 ":" badCount + 0 ; }
