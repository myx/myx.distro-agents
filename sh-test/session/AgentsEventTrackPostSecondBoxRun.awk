## For AgentsEventTrackPostCheck: the second box of a post, its context lines left out.
/^BOX / { boxNo++ ; } boxNo == 2 && ! /^~ / { print ; }
