## Takes Help.DistroAgentsTools.help.md.
## Gives each line of its chapters but the options as `chapter TAB head|foot TAB <line>`, `head` up to the heading of the options and `foot` after them, the opening syntax lines left out.
/^## / { inOptions = ( $0 ~ /^##  Options:/ ) ; if ( inOptions ) { print "chapter\thead\t" $0 ; pastFlag = 1 ; next ; } ; }
inOptions || ( ! pastFlag && /^📘 syntax:/ ) { next ; }
{ print "chapter\t" ( pastFlag ? "foot" : "head" ) "\t" $0 ; }
