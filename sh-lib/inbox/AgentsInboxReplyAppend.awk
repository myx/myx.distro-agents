#!/usr/bin/env awk

# Takes -v addedAt, the earlier item, then the reply on `-`. Gives the earlier item whole, then a blank line, `## Added <addedAt>`, a blank line and the body of the reply, without its front matter and its title line.
NR == FNR { if ( heldSet ) { print heldLine ; } ; heldLine = $0 ; heldSet = 1 ; next ; }
!headingDone { headingDone = 1 ; if ( heldLine != "" ) { print heldLine ; } ; print "" ; print "## Added " addedAt ; print "" ; }
inFront { if ( $0 == "---" ) { inFront = 0 ; } ; next ; }
FNR == 1 && $0 == "---" { inFront = 1 ; next ; }
titleDone { if ( !replyStarted && $0 == "" ) { next ; } ; replyStarted = 1 ; print ; next ; }
/^# / { titleDone = 1 ; next ; }
{ if ( !replyStarted && $0 == "" ) { next ; } ; replyStarted = 1 ; print ; }
