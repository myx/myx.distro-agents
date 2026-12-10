## For AgentsEventTrackPostCheck: whether two members' names stand in order on a post.
## Gives: <lines naming magic-developer>:<naming magic-tester>:<in-order|out-of-order>.
{ developerAt = index( $0, "magic-developer" ) ; testerAt = index( $0, "magic-tester" ) ; if ( developerAt ) { developerLines++ ; } ; if ( testerAt ) { testerLines++ ; } ; orderWord = ( developerAt > 0 && testerAt > developerAt ? "in-order" : "out-of-order" ) ; } END { print developerLines + 0 ":" testerLines + 0 ":" orderWord ; }
