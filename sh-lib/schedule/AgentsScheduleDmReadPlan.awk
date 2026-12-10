#!/usr/bin/env awk

# Takes the read jobs, TAB-separated, with DM_WORK in the environment. Writes jobs.keyed, each job led by its read's
# number, and reads, one row a read: a bot conversation is read once for all members, from the lowest of their floors.

{ readKey = ( $3 == "bot" ? "bot\t" $2 : "user\t" $1 "\t" $2 ) ; }
!( readKey in readIndex ) { readIndex[readKey] = ++readCount ; convIds[readCount] = $2 ; convIdentity[readCount] = $3 ; convMember[readCount] = $1 ; lowFloor[readCount] = $5 ; }
( $5 "" ) < ( lowFloor[readIndex[readKey]] "" ) { lowFloor[readIndex[readKey]] = $5 ; }
{ print readIndex[readKey], $0 > ( ENVIRON["DM_WORK"] "/jobs.keyed" ) ; }
END { for ( readAt = 1 ; readAt <= readCount ; readAt++ ) print readAt, convIds[readAt], convIdentity[readAt], convMember[readAt], lowFloor[readAt] > ( ENVIRON["DM_WORK"] "/reads" ) ; }
