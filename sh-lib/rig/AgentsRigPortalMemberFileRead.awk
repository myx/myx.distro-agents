## AgentsRigPortalMemberFileRead.awk -- the text of one file of a team member as the frame `member-text` {name, file, text} of the rig portal.
## Use as `LC_ALL=C awk -f AgentsRigJsonEmit.awk -f AgentsRigPortalMemberFileRead.awk`, with MEMBER_NAME and FILE_NAME in the environment.
BEGIN { printf "{\"command\":\"member-text\",\"arguments\":{\"name\":\"" ; emitText( ENVIRON["MEMBER_NAME"] ) ; printf "\",\"file\":\"" ; emitText( ENVIRON["FILE_NAME"] ) ; printf "\",\"text\":\"" ; }
{ if ( NR > 1 ) { printf "\\n" ; } emitText( $0 ) ; }
END { print "\"}}" ; }
