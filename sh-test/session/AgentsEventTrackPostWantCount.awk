## For AgentsEventTrackPostCheck: how often the post holds each wanted line.
## Takes: the post's files, then the wanted lines on stdin (-), comment lines ignored. Gives: <count><tab><line>.
FILENAME != "-" { seenCount[$0]++ ; next ; }
$0 != "" && $0 !~ /^## / { print seenCount[$0] + 0 "\t" $0 ; }
