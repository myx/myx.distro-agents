#!/usr/bin/env awk

# Takes a work-duty scan, with headingText set by -v as heading patterns joined by `|`. Prints `in-order` where each pattern matches a line
# and the first matches stand in the order given, else `out-of-order-at:<pattern>` for the first pattern that is absent or stands ahead of the one before it.

BEGIN { headCount = split( headingText, headList, "|" ) ; }

{ for ( headAt = 1 ; headAt <= headCount ; headAt++ ) { if ( ! seenAt[headAt] && $0 ~ headList[headAt] ) { seenAt[headAt] = NR ; } ; } ; }

END { for ( headAt = 1 ; headAt <= headCount ; headAt++ ) { if ( ! seenAt[headAt] || ( headAt > 1 && seenAt[headAt] < seenAt[headAt - 1] ) ) { print "out-of-order-at:" headList[headAt] ; exit ; } ; } ; print "in-order" ; }
