## For AgentsEventTrackPostCheck: the member of each box over a starter's or a joiner's line.
/^BOX / { boxName = $3 ; next ; } /starter-/ { print "starter:" boxName ; } /joiner-/ { print "joiner:" boxName ; }
